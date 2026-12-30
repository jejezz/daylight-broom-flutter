import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../cleaner/disk_info.dart';
import '../cleaner/format.dart';
import '../duplicates/duplicate_controller.dart';
import '../duplicates/duplicate_scanner.dart';
import '../engine/history.dart';
import '../engine/paths.dart';
import '../engine/tidy_service.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/broom_style.dart';
import 'broom/buttons.dart';
import 'broom/glass.dart';
import 'history_list.dart';

/// 끌어다 놓은 경로 중 첫 폴더. 폴더가 없으면 null (파일만 놓은 경우).
String? firstDroppedFolder(Iterable<String> paths) {
  for (final path in paths) {
    if (FileSystemEntity.isDirectorySync(path)) return path;
  }
  return null;
}

/// 중복 파일: 폴더 고르기(또는 끌어다 놓기) → 내용으로 비교 → 똑같은 파일 묶음 보기 → (고른 것을) 휴지통으로.
/// 결과가 없을 때는 큰 놓기 영역과 그 아래 중복 파일 정리 기록을 보여 준다. 놓기는 페이지 어디에 해도 된다.
class DuplicatesPage extends StatefulWidget {
  const DuplicatesPage({super.key, required this.controller, required this.disk, this.service, this.pickFolder, this.pickBackupFolder});

  final DuplicateController controller;
  final DiskInfo disk;

  /// 중복 파일 정리 기록을 읽고 지우는 곳. null 이면 기록을 보이지 않는다.
  final TidyService? service;

  /// 폴더 고르기 창. 테스트에서 바꿔 끼운다.
  final Future<String?> Function(String? initial)? pickFolder;

  /// 백업 폴더 고르기 창. 테스트에서 바꿔 끼운다.
  final Future<String?> Function(String? initial)? pickBackupFolder;

  @override
  State<DuplicatesPage> createState() => DuplicatesPageState();
}

class DuplicatesPageState extends State<DuplicatesPage> {
  bool _dragging = false;

  DuplicateController get controller => widget.controller;
  DiskInfo get disk => widget.disk;

  /// 만들어 둔 묶음 카드. 같은 위젯을 돌려주면 Flutter 가 그 아래를 다시 만들지 않는다: 찾는 동안 목록은 계속
  /// 늘지만 이미 있는 묶음은 바뀌지 않는다. 카드에 보이는 것(선택·휴지통 보내는 중 등)이 바뀌면 통째로 버린다.
  Expando<Widget> _cards = Expando();
  Object? _cardsKey;

  Widget _card(DuplicateGroup group) => _cards[group] ??= Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: _GroupCard(key: ValueKey(group.hash), controller: controller, group: group, root: controller.folder ?? '', disk: disk),
      );

  Future<void> _pick() async {
    final initial = controller.folder == null ? null : expandPath(controller.folder!);
    final path = await (widget.pickFolder ?? ((i) => getDirectoryPath(initialDirectory: i)))(initial);
    if (path != null) await controller.scan(path);
  }

  /// 놓은 것 중 첫 폴더로 바로 찾기를 시작한다. 테스트도 이 경로로 들어온다.
  void handleDrop(List<String> paths) {
    setState(() => _dragging = false);
    final l10n = AppLocalizations.of(context);
    if (controller.scanning || controller.trashing) {
      _toast(l10n.dupDropBusy);
      return;
    }
    final folder = firstDroppedFolder(paths);
    if (folder == null) {
      _toast(l10n.dupDropNotFolder);
      return;
    }
    controller.scan(folder);
  }

  void _toast(String message) => ScaffoldMessenger.maybeOf(context)
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    return DropTarget(
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (d) => handleDrop([for (final f in d.files) f.path]),
      child: ListenableBuilder(
        listenable: Listenable.merge([controller, ?service]),
        builder: (context, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Header(controller: controller, onPick: _pick),
            const SizedBox(height: AppSpacing.lg),
            ..._notices(context),
            Expanded(child: _body(context)),
            if (controller.groups.isNotEmpty) ...[const SizedBox(height: AppSpacing.lg), _Footer(controller: controller, pickBackupFolder: widget.pickBackupFolder)],
          ]),
        ),
      ),
    );
  }

  List<Widget> _notices(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = controller;
    final error = Theme.of(context).colorScheme.error;
    Widget notice(IconData icon, String text, {Color? color}) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(text, style: AppFonts.userContent.copyWith(fontSize: 12))),
            ]),
          ),
        );
    return [
      if (c.status == DuplicateStatus.failed) notice(Icons.error_outline_rounded, l10n.dupFailed('${c.error}'), color: error),
      if (c.status == DuplicateStatus.cancelled && c.groups.isNotEmpty) notice(Icons.pause_circle_outline_rounded, l10n.dupCancelled),
      if (c.failedCount > 0) notice(Icons.error_outline_rounded, l10n.dupTrashFailed(c.failedCount, c.failedReason ?? ''), color: error),
      if (c.lastMoved != null)
        notice(Icons.check_circle_rounded,
            c.lastBackupDir == null ? l10n.dupMoved(formatBytes(c.lastMoved!)) : l10n.dupMovedBackup(formatBytes(c.lastMoved!), abbreviateHome(c.lastBackupDir!)),
            color: BroomAccent.mint),
      if (c.trashStopped) notice(Icons.pause_circle_outline_rounded, l10n.dupTrashStopped(c.selected.length)),
      if (c.unreadable > 0 && c.status == DuplicateStatus.done) notice(Icons.lock_outline_rounded, l10n.dupUnreadable(c.unreadable)),
    ];
  }

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = controller;
    if (c.groups.isEmpty && !c.scanning) {
      final text = switch (c.status) {
        DuplicateStatus.done => l10n.dupNone(c.scannedFiles),
        DuplicateStatus.cancelled => l10n.dupCancelledEmpty,
        _ => l10n.dupIntro,
      };
      final zone = _DropZone(
        active: _dragging,
        status: text,
        done: c.status == DuplicateStatus.done,
        note: c.status == DuplicateStatus.idle ? l10n.dupSkipNote : null,
      );
      final service = widget.service;
      if (service == null || service.duplicateHistory.isEmpty) return zone;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 기록이 많아도 놓기 영역은 넉넉한 크기를 지킨다.
        SizedBox(height: _DropZone.height, child: zone),
        const SizedBox(height: AppSpacing.lg),
        Expanded(child: _DuplicateHistory(service: service)),
      ]);
    }
    final groups = c.groups;
    final cardsKey = (c, disk, c.folder, c.selectionRevision, c.trashing);
    if (cardsKey != _cardsKey) {
      _cardsKey = cardsKey;
      _cards = Expando();
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (c.scanning) ...[_ScanProgress(controller: c), const SizedBox(height: AppSpacing.md)],
      if (groups.isNotEmpty) ...[
        Row(children: [
          Expanded(
            child: Text(
              c.scanning
                  ? l10n.dupFoundSoFar(groups.length, c.duplicateFiles)
                  : '${l10n.dupSummary(groups.length, c.duplicateFiles, formatBytes(c.wastedBytes))} · ${l10n.dupTook(formatElapsed(c.elapsed))}',
              style: theme.textTheme.bodySmall,
            ),
          ),
          GhostButton(small: true, onPressed: c.trashing ? null : c.selectAllButOldest, label: l10n.dupSelectExtras),
          const SizedBox(width: AppSpacing.sm),
          GhostButton(
              small: true, onPressed: c.trashing || c.selected.isEmpty ? null : c.clearSelection, label: l10n.dupClearSelection),
        ]),
        const SizedBox(height: AppSpacing.md),
      ],
      Expanded(
        child: groups.isEmpty
            ? _ScanSteps(comparing: c.progress?.phase == DuplicatePhase.hashing)
            : ListView.builder(
                itemCount: groups.length,
                itemBuilder: (_, i) => _card(groups[i]),
              ),
      ),
    ]);
  }
}

/// 폴더를 끌어다 놓는 큰 영역. 누름에는 반응하지 않는다 (폴더 고르기는 머리의 단추로).
/// 끌고 들어오면 테두리와 빛이 강해진다.
class _DropZone extends StatelessWidget {
  const _DropZone({required this.active, required this.status, required this.done, this.note});

  /// 기록과 함께 보일 때의 높이. 놓기 편하도록 이보다 작게 줄이지 않는다.
  static const height = 220.0;

  final bool active;
  final String status;
  final bool done;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final b = context.broom;
    const accent = BroomAccent.violet;
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: l10n.dupDropTitle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: height),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? accent : b.borderStrong, width: active ? 2 : 1.5),
          gradient: LinearGradient(
            colors: active
                ? [accent.withValues(alpha: 0.16), accent.withValues(alpha: 0.08)]
                : [b.glassTop, b.glassBottom],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          boxShadow: active ? b.glow(accent, blur: 40, alpha: 0.35) : null,
        ),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(active ? Icons.file_download_rounded : Icons.drive_folder_upload_rounded,
                    size: 44, color: active ? accent : muted),
                const SizedBox(height: AppSpacing.md),
                Text(active ? l10n.dupDropRelease : l10n.dupDropTitle,
                    textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.dupDropHint, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                if (!active) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (done) ...[
                      Icon(Icons.check_circle_outline_rounded, size: 16, color: muted),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Flexible(child: Text(status, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium)),
                  ]),
                  if (note != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(note!, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                  ],
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// 중복 파일 정리 기록과 "기록 지우기".
class _DuplicateHistory extends StatelessWidget {
  const _DuplicateHistory({required this.service});

  final TidyService service;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 32,
          child: Row(children: [
            Expanded(child: Text(l10n.dupHistoryTitle, style: Theme.of(context).textTheme.titleSmall)),
            ClearHistoryButton(onPressed: () async {
              if (await confirmClearHistory(context, l10n.dupHistoryClearBody)) {
                await service.clearHistory(HistoryKind.duplicate);
              }
            }),
          ]),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(child: HistoryList(entries: service.duplicateHistory, onUndo: (_) {})),
      ]),
    );
  }
}

/// 아직 찾은 묶음이 없을 때 목록 자리에 보이는 안내: 지금 어느 단계이고 목록이 언제 나오는지.
class _ScanSteps extends StatelessWidget {
  const _ScanSteps({required this.comparing});

  /// 2단계(내용 비교)에 들어갔는지.
  final bool comparing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    Widget step(String title, String body, {required bool active, required bool done}) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              done ? Icons.check_circle_rounded : (active ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
              size: 18,
              color: done ? BroomAccent.mint : (active ? BroomAccent.violet : muted),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(color: active ? null : muted)),
                const SizedBox(height: AppSpacing.xs),
                Text(body, style: theme.textTheme.bodySmall),
              ]),
            ),
          ],
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            step(l10n.dupStepListing, l10n.dupStepListingBody, active: !comparing, done: comparing),
            const SizedBox(height: AppSpacing.lg),
            step(l10n.dupStepComparing, l10n.dupStepComparingBody, active: comparing, done: false),
            if (!comparing) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.dupListingStopNote, style: theme.textTheme.bodyMedium),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 찾는 중: 진행 막대(비교 단계는 읽은 바이트 비율), 경과 시간, 지금 보는 폴더·파일, 정지 단추.
class _ScanProgress extends StatefulWidget {
  const _ScanProgress({required this.controller});

  final DuplicateController controller;

  @override
  State<_ScanProgress> createState() => _ScanProgressState();
}

class _ScanProgressState extends State<_ScanProgress> {
  /// 큰 폴더 하나를 읽느라 진행 소식이 뜸해도 경과 시간은 1초마다 흐르게 한다.
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = widget.controller;
    final pr = c.progress;
    final hashing = pr != null && pr.phase == DuplicatePhase.hashing && pr.total > 0;
    final current = pr == null || pr.current.isEmpty ? '' : abbreviateHome(pr.current);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Text(
                  hashing ? l10n.dupHashing(formatBytes(pr.done), formatBytes(pr.total)) : l10n.dupListing(pr?.files ?? 0),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(l10n.dupElapsed(formatElapsed(c.elapsed)), style: theme.textTheme.bodySmall),
            ]),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(value: hashing ? (pr.done / pr.total).clamp(0.0, 1.0) : null, minHeight: 6),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              current,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.userContent.copyWith(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
            ),
          ]),
        ),
        const SizedBox(width: AppSpacing.lg),
        GradientButton(onPressed: c.cancel, icon: Icons.stop_rounded, label: l10n.dupStop, gradient: BroomAccent.danger),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller, required this.onPick});

  final DuplicateController controller;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = controller;
    final busy = c.scanning || c.trashing;
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.dupTitle, style: theme.textTheme.titleMedium),
          if (c.folder != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(abbreviateHome(c.folder!),
                style: AppFonts.userContent.copyWith(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                overflow: TextOverflow.ellipsis),
          ],
        ]),
      ),
      if (c.folder == null)
        GradientButton(onPressed: busy ? null : onPick, icon: Icons.folder_open_rounded, label: l10n.dupPickFolder)
      else ...[
        GhostButton(onPressed: busy ? null : onPick, icon: Icons.folder_open_rounded, label: l10n.dupChangeFolder),
        const SizedBox(width: AppSpacing.sm),
        GhostButton(onPressed: busy ? null : () => c.scan(), icon: Icons.refresh_rounded, label: l10n.dupRescan),
      ],
    ]);
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({super.key, required this.controller, required this.group, required this.root, required this.disk});

  final DuplicateController controller;
  final DuplicateGroup group;
  final String root;
  final DiskInfo disk;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final b = context.broom;
    final timeFormat = DateFormat.yMd(Localizations.localeOf(context).toString()).add_Hm();
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      radius: 12,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xs),
          child: Row(children: [
            Expanded(
              child: Text(
                p.basename(group.files.first.path),
                style: AppFonts.userContent.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(l10n.dupGroupTitle(group.files.length, formatBytes(group.bytes)), style: theme.textTheme.bodySmall),
          ]),
        ),
        for (var i = 0; i < group.files.length; i++) ...[
          if (i > 0) Divider(color: b.border, height: 1),
          _FileRow(
            file: group.files[i],
            checked: controller.selected.contains(group.files[i].path),
            enabled: !controller.trashing && controller.canSelect(group, group.files[i].path),
            onChanged: (on) => controller.toggle(group, group.files[i].path, on),
            location: _relativeDir(group.files[i].path),
            modified: timeFormat.format(group.files[i].modified),
            oldest: i == 0,
            busy: controller.trashing,
            onReveal: () => disk.reveal(group.files[i].path),
            onTrash: () => controller.trashOne(group.files[i].path),
          ),
        ],
      ]),
    );
  }

  /// 고른 폴더 기준의 상대 위치. 바로 그 폴더면 폴더 이름.
  String _relativeDir(String path) {
    final dir = p.dirname(path);
    if (p.equals(dir, root)) return p.basename(root);
    return p.isWithin(root, dir) ? p.join(p.basename(root), p.relative(dir, from: root)) : abbreviateHome(dir);
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.file,
    required this.checked,
    required this.enabled,
    required this.onChanged,
    required this.location,
    required this.modified,
    required this.oldest,
    required this.busy,
    required this.onReveal,
    required this.onTrash,
  });

  final DuplicateFile file;
  final bool checked;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final String location;
  final String modified;
  final bool oldest;
  final bool busy;
  final VoidCallback onReveal;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget box = Opacity(
      opacity: enabled ? 1 : 0.35,
      // 같은 이름이 여럿이므로 위치까지 읽어 준다. 꺼진 상자는 키보드로도 고를 수 없다.
      child: BroomCheckbox(
        label: '${p.basename(file.path)}, $location',
        value: checked,
        onChanged: enabled ? onChanged : null,
      ),
    );
    if (!enabled) box = Tooltip(message: l10n.dupKeepOne, child: box);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
      child: Row(children: [
        box,
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(p.basename(file.path),
                    style: AppFonts.userContent.copyWith(fontSize: 12.5), overflow: TextOverflow.ellipsis),
              ),
              if (oldest) ...[
                const SizedBox(width: AppSpacing.sm),
                Pill(l10n.dupOldest, color: theme.brightness == Brightness.light ? AppColors.successTextLight : BroomAccent.mint),
              ],
            ]),
            Text('$location  ·  $modified',
                style: AppFonts.userContent.copyWith(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                overflow: TextOverflow.ellipsis),
          ]),
        ),
        IconButton(
          tooltip: Platform.isWindows ? l10n.dupRevealExplorer : l10n.dupRevealFinder,
          icon: const Icon(Icons.folder_open_rounded, size: 16),
          onPressed: onReveal,
        ),
        IconButton(
          tooltip: l10n.dupTrashOne,
          icon: Icon(Icons.delete_outline_rounded, size: 16, color: theme.colorScheme.error),
          onPressed: busy ? null : onTrash,
        ),
      ]),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.controller, this.pickBackupFolder});

  final DuplicateController controller;
  final Future<String?> Function(String? initial)? pickBackupFolder;

  Future<void> _confirm(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = controller;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dupConfirmTitle),
        content: Text(l10n.dupConfirmBody(c.selected.length, formatBytes(c.selectedBytes))),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error, foregroundColor: theme.colorScheme.onError),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.dupConfirmAction),
          ),
        ],
      ),
    );
    if (ok == true) await c.trashSelected();
  }

  /// 백업 폴더를 고르고, 확인을 받은 뒤 고른 파일을 거기로 옮긴다 (원래 자리에서는 영구 삭제).
  Future<void> _backup(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = controller;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final dest = await (pickBackupFolder ?? ((i) => getDirectoryPath(initialDirectory: i, confirmButtonText: l10n.dupBackupPick)))(
        c.folder == null ? null : expandPath(c.folder!));
    if (dest == null || !context.mounted) return;
    if (!c.canBackupTo(dest)) {
      messenger
        ?..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(l10n.dupBackupInside), duration: const Duration(seconds: 4)));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dupBackupConfirmTitle),
        content: Text(l10n.dupBackupConfirmBody(c.selected.length, formatBytes(c.selectedBytes), abbreviateHome(dest))),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error, foregroundColor: theme.colorScheme.onError),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.dupBackupConfirmAction),
          ),
        ],
      ),
    );
    if (ok == true) await c.backupSelected(dest);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = controller;
    if (c.trashing) {
      // 휴지통으로 보내는 중: 진행 막대, 끝낸 수 / 전체, 방금 옮긴 파일, 정지.
      final current = c.trashCurrent;
      return GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(c.backingUp ? l10n.dupBackingUpProgress(c.trashDone, c.trashTotal) : l10n.dupTrashingProgress(c.trashDone, c.trashTotal), style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  // 첫 결과가 오기 전(PowerShell 시작 중)에는 움직이는 막대.
                  value: c.trashDone == 0 || c.trashTotal == 0 ? null : c.trashDone / c.trashTotal,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                current == null ? '' : abbreviateHome(current),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.userContent.copyWith(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
          const SizedBox(width: AppSpacing.lg),
          GhostButton(onPressed: c.stopTrash, icon: Icons.stop_rounded, label: l10n.dupStop),
        ]),
      );
    }
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(children: [
        Expanded(
          child: Text(
            l10n.dupSelectedSummary(c.selected.length, formatBytes(c.selectedBytes)),
            style: theme.textTheme.titleSmall,
          ),
        ),
        GhostButton(
          onPressed: c.trashing || c.selected.isEmpty ? null : () => _backup(context),
          icon: Icons.drive_file_move_outline,
          label: l10n.dupBackup,
        ),
        const SizedBox(width: AppSpacing.sm),
        GradientButton(
          onPressed: c.trashing || c.selected.isEmpty ? null : () => _confirm(context),
          icon: Icons.delete_outline_rounded,
          label: l10n.dupTrash,
          gradient: BroomAccent.danger,
          large: true,
        ),
      ]),
    );
  }
}
