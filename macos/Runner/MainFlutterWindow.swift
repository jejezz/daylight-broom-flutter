import Cocoa
import FlutterMacOS
import window_manager

class MainFlutterWindow: NSWindow {
  private var titleBarStyle: TitleBarStyle?

  override func awakeFromNib() {
    // macOS는 실행 인자를 Dart로 넘겨주지 않는다. --background 같은 인자를 쓰려면 직접 전달한다.
    let project = FlutterDartProject()
    project.dartEntrypointArguments = Array(CommandLine.arguments.dropFirst())
    let flutterViewController = FlutterViewController(project: project)
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    titleBarStyle = TitleBarStyle(window: self, controller: flutterViewController)

    // 휴지통 보내기: Finder의 "되돌려 놓기"가 되도록 FileManager.trashItem을 쓴다.
    let trashChannel = FlutterMethodChannel(
      name: "art.zoomon.daylightbroom/trash",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    trashChannel.setMethodCallHandler { call, result in
      guard call.method == "trash", let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        var trashed: NSURL?
        try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: &trashed)
        result(trashed?.path)
      } catch {
        result(FlutterError(code: "trash_failed", message: error.localizedDescription, details: path))
      }
    }

    // 디스크 용량과 전체 디스크 접근 권한: Dart만으로는 알 수 없는 것들 (lib/cleaner/disk_info.dart).
    let systemChannel = FlutterMethodChannel(
      name: "art.zoomon.daylightbroom/system",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    systemChannel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      // 내장 디스크만: 이동식·네트워크·디스크 이미지는 뺀다. 용량은 Finder와 같은 기준(비울 수 있는 공간을 여유로 센다).
      case "volumes":
        let keys: [URLResourceKey] = [
          .volumeNameKey, .volumeIsLocalKey, .volumeIsInternalKey, .volumeIsRemovableKey,
          .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
        ]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        var list: [[String: Any]] = []
        for url in urls {
          guard let v = try? url.resourceValues(forKeys: Set(keys)),
                v.volumeIsLocal == true, v.volumeIsInternal == true, v.volumeIsRemovable != true else { continue }
          list.append([
            "name": v.volumeName ?? url.lastPathComponent,
            "path": url.path,
            "total": v.volumeTotalCapacity ?? 0,
            "free": v.volumeAvailableCapacityForImportantUsage ?? 0,
          ])
        }
        result(list)
      // TCC에는 공개 API가 없다. TCC가 지키는 파일을 실제로 열어 보는 것이 표준 방법이다
      // (isReadableFile/access(2)는 POSIX 권한만 보고 TCC를 무시한다).
      case "hasFullDiskAccess":
        let home = FileManager.default.homeDirectoryForCurrentUser
        let probes = ["Library/Application Support/com.apple.TCC/TCC.db", "Library/Safari/Bookmarks.plist"]
        result(probes.contains { FileHandle(forReadingAtPath: home.appendingPathComponent($0).path) != nil })
      case "openFullDiskAccessSettings":
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
        result(nil)
      case "revealInFinder":
        if let path = args["path"] as? String {
          NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }

  // 창은 항상 숨긴 채 시작하고, Dart가 준비된 뒤 보일지 정한다 (--background면 트레이에서만 시작).
  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }
}

// From jejezz/application-release-templates common/ (conventions/title-bar.md)
// MainFlutterWindow.swift 맨 아래에 붙여 넣는다 (파일을 따로 더하면 Xcode 프로젝트도 고쳐야 한다).

/// 제목 표시줄을 바로 아래 앱 바와 같은 색으로 잇는다. 투명하게 하면 그 자리에 창 배경색이 보인다.
/// 내용 영역은 Flutter가 덮으므로 배경색은 제목 표시줄에만 보인다. 글자·신호등 단추는 OS가
/// 창의 밝기(`windowManager.setBrightness`)에 맞춰 그리고 창 테두리도 OS가 그린다. 색은 lib/window/title_bar_style.dart가 보낸다.
final class TitleBarStyle {
  private weak var window: NSWindow?
  private var background: NSColor?
  private var hideTitle = false
  private var observers: [NSObjectProtocol] = []

  init(window: NSWindow, controller: FlutterViewController) {
    self.window = window
    let channel = FlutterMethodChannel(
      name: "app/title_bar", binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setStyle" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [Any], args.count == 5,
        let argb = (args[0] as? NSNumber)?.int64Value, let hide = args[4] as? Bool
      else {
        result(FlutterError(
          code: "bad-args",
          message: "setStyle expects [caption, activeText, inactiveText, border, hideTitle]",
          details: nil))
        return
      }
      self?.background = NSColor(
        srgbRed: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
        blue: CGFloat(argb & 0xFF) / 255, alpha: 1)
      self?.hideTitle = hide
      self?.apply(fullScreen: self?.window?.styleMask.contains(.fullScreen) ?? false)
      result(nil)
    }
    // 전체 화면에서는 메뉴 막대와 함께 내려오는 제목 표시줄이 내용 위에 겹치므로 투명을 끈다.
    let center = NotificationCenter.default
    observers = [
      center.addObserver(
        forName: NSWindow.willEnterFullScreenNotification, object: window, queue: .main
      ) { [weak self] _ in self?.apply(fullScreen: true) },
      center.addObserver(
        forName: NSWindow.didExitFullScreenNotification, object: window, queue: .main
      ) { [weak self] _ in self?.apply(fullScreen: false) },
    ]
  }

  deinit { observers.forEach(NotificationCenter.default.removeObserver) }

  private func apply(fullScreen: Bool) {
    guard let window, let background else { return }
    window.backgroundColor = background
    window.titlebarAppearsTransparent = !fullScreen
    window.titleVisibility = hideTitle && !fullScreen ? .hidden : .visible
  }
}
