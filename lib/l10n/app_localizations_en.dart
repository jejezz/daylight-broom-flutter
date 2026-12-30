// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navTidy => 'Auto tidy';

  @override
  String get aboutTooltip => 'About';

  @override
  String aboutVersion(String version, String build) {
    return 'Version $version (build $build)';
  }

  @override
  String get aboutOpenSourceLicenses => 'Open Source Licenses';

  @override
  String get aboutRepository => 'GitHub';

  @override
  String get commonClose => 'Close';

  @override
  String aboutMenuItem(String appName) {
    return 'About $appName';
  }

  @override
  String get themeMenuTooltip => 'Theme';

  @override
  String get themeSystem => 'Follow System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageMenuTooltip => 'Language';

  @override
  String get languageSystem => 'System / 시스템 설정 따르기';

  @override
  String get languageSystemShort => 'System';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsMode => 'Mode';

  @override
  String get settingsModeSystem => 'System';

  @override
  String get settingsPalette => 'Color scheme';

  @override
  String get settingsPaletteSaturn => 'Saturn';

  @override
  String get settingsPaletteTeal => 'Teal';

  @override
  String get settingsPaletteAmber => 'Amber';

  @override
  String get settingsPaletteRose => 'Rose';

  @override
  String get settingsPaletteSlate => 'Slate';

  @override
  String get settingsPaletteHighContrast => 'High contrast';

  @override
  String get aboutTagline =>
      'Clears junk, removes apps cleanly, and sorts your folders by your rules';

  @override
  String get aboutDescription =>
      'Daylight Broom finds caches, temporary files and developer leftovers to win back disk space, removes apps together with their leftover files, and sorts files that land in folders like Downloads by extension, name, size and age. It lives in the tray: let it run in the background, or run things on demand.';

  @override
  String get homeEmptyTitle =>
      'No rules yet. Add a rule to start tidying your Downloads folder';

  @override
  String get homeEmptyAction => 'Add rule';

  @override
  String get trayOpen => 'Open Daylight Broom';

  @override
  String get trayTidyNow => 'Tidy now';

  @override
  String get trayQuit => 'Quit';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonCopy => 'Copy';

  @override
  String get tidyNow => 'Tidy now';

  @override
  String homeRulesSummary(int count) {
    return '$count rules · watching';
  }

  @override
  String get previewTitle => 'Tidy preview';

  @override
  String get previewNoRules =>
      'No rules are turned on. Add a rule to preview what it would do.';

  @override
  String get previewNothing => 'Nothing to tidy right now.';

  @override
  String previewWaiting(int count) {
    return '$count files are still downloading or just changed, so they are skipped this time.';
  }

  @override
  String previewSummary(int count) {
    return '$count files will be tidied';
  }

  @override
  String previewRun(int count) {
    return 'Tidy ($count)';
  }

  @override
  String previewRunning(int done, int total) {
    return 'Tidying… ($done/$total)';
  }

  @override
  String actionMoveTo(String folder) {
    return '→ $folder';
  }

  @override
  String get actionTrash => '→ Trash';

  @override
  String get historyTitle => 'Recent activity';

  @override
  String get historyClear => 'Clear history';

  @override
  String get historyClearTitle => 'Clear recent activity?';

  @override
  String get historyClearBody =>
      'This only clears the list. Tidied files stay where they are, and cleared entries can no longer be undone.';

  @override
  String get activityHistoryTitle => 'Recent cleanups';

  @override
  String get activityHistoryClearBody =>
      'This only clears the list. Apps moved to the Trash stay in the Trash.';

  @override
  String get dupHistoryTitle => 'Recently cleaned duplicates';

  @override
  String get dupHistoryClearBody =>
      'This only clears the list. Files moved to the Trash stay in the Trash.';

  @override
  String get dupDropTitle => 'Drop a folder here';

  @override
  String get dupDropHint => 'Finding duplicates starts as soon as you drop it.';

  @override
  String get dupDropRelease => 'Release to start scanning';

  @override
  String get dupDropNotFolder => 'Only folders can be dropped.';

  @override
  String get dupDropBusy => 'Drop it again once the current task finishes.';

  @override
  String get historyEmpty => 'No files tidied yet.';

  @override
  String get historyUndo => 'Undo';

  @override
  String get historyUndone => 'Undone';

  @override
  String get historyFailed => 'Failed';

  @override
  String get historyUndoUnavailable =>
      'Can\'t tell where the file is in the Trash, so it can\'t be undone here. Restore it from the Trash yourself.';

  @override
  String tidyDone(int count) {
    return 'Tidied $count files';
  }

  @override
  String tidyDonePartial(int done, int failed) {
    return '$done tidied, $failed failed';
  }

  @override
  String get undoDone => 'Put back where it was';

  @override
  String undoFailed(String error) {
    return 'Couldn\'t undo: $error';
  }

  @override
  String get watchErrorTitle => 'Couldn\'t read a folder';

  @override
  String get watchErrorHint =>
      'Check that the folder exists and that Daylight Broom is allowed to access files and folders in System Settings › Privacy & Security.';

  @override
  String get rulesTitle => 'Rules';

  @override
  String get rulesAdd => 'Add rule';

  @override
  String get rulesEmpty => 'No rules yet. Add one to start tidying.';

  @override
  String get rulesOrderHint => 'Rules higher up are applied first.';

  @override
  String rulesGroupCount(int enabled, int total) {
    return '$enabled of $total on';
  }

  @override
  String get ruleEdit => 'Edit';

  @override
  String get ruleDelete => 'Delete';

  @override
  String get ruleDeleteTitle => 'Delete this rule?';

  @override
  String ruleDeleteBody(String name) {
    return 'The rule “$name” will be deleted. Your activity history is kept.';
  }

  @override
  String get ruleEditorNewTitle => 'New rule';

  @override
  String get ruleEditorEditTitle => 'Edit rule';

  @override
  String get ruleFieldName => 'Rule name';

  @override
  String get ruleFieldFolder => 'Watched folder';

  @override
  String get ruleChooseFolder => 'Choose folder';

  @override
  String get ruleSectionCondition => 'Conditions (all must match)';

  @override
  String get ruleFieldExtensions => 'Extensions';

  @override
  String get ruleFieldExtensionsHint => 'pdf, docx, zip';

  @override
  String get ruleFieldNameContains => 'Name contains';

  @override
  String get ruleFieldMinSize => 'Min size';

  @override
  String get ruleFieldMaxSize => 'Max size';

  @override
  String get ruleFieldOlderThan => 'Age';

  @override
  String get ruleOlderThanSuffix => 'days or older';

  @override
  String get ruleSectionAction => 'Action';

  @override
  String get ruleActionMove => 'Move to folder';

  @override
  String get ruleActionTrash => 'Move to Trash';

  @override
  String get ruleFieldDestination => 'Destination folder';

  @override
  String get ruleTrashNote =>
      'Files go to the Trash. Nothing is deleted permanently.';

  @override
  String get ruleSave => 'Save';

  @override
  String get rulePreview => 'Preview';

  @override
  String get ruleErrName => 'Enter a rule name';

  @override
  String get ruleErrFolder => 'Enter a folder to watch';

  @override
  String get ruleErrCondition => 'Set at least one condition';

  @override
  String get ruleErrDestination => 'Enter a destination folder';

  @override
  String get ruleErrSameFolder =>
      'The destination is the same as the watched folder';

  @override
  String get ruleErrNumber => 'Enter a number, 0 or more';

  @override
  String get ruleErrSizeRange => 'Min size is larger than max size';

  @override
  String get rulePreviewTitle => 'Files matching this rule';

  @override
  String rulePreviewCount(int count) {
    return '$count files match right now';
  }

  @override
  String get rulePreviewNone => 'No files match right now.';

  @override
  String condNameContains(String text) {
    return 'name contains “$text”';
  }

  @override
  String condMinSize(String size) {
    return '$size or larger';
  }

  @override
  String condMaxSize(String size) {
    return '$size or smaller';
  }

  @override
  String condOlderThan(int days) {
    return '$days days or older';
  }

  @override
  String get loginItemLabel => 'Launch at login';

  @override
  String loginItemFailed(String error) {
    return 'Couldn\'t change the launch-at-login setting: $error';
  }

  @override
  String get presetsStart => 'Start with suggested rules';

  @override
  String get presetsTitle => 'Suggested rules';

  @override
  String get presetsIntro =>
      'The rules you pick apply to your Downloads folder. Files already there are tidied right away, and you can undo from Recent activity.';

  @override
  String presetsAdd(int count) {
    return 'Add ($count)';
  }

  @override
  String get presetsAlready => 'Already added';

  @override
  String presetCount(int count) {
    return '$count now';
  }

  @override
  String get presetDocuments => 'Documents';

  @override
  String get presetImages => 'Images';

  @override
  String get presetVideos => 'Videos';

  @override
  String get presetAudio => 'Audio';

  @override
  String get presetInstallers => 'Installers';

  @override
  String get presetArchives => 'Archives';

  @override
  String get presetOldInstallers => 'Installers older than 30 days';

  @override
  String get trayLoginItem => 'Stay in the tray (launch at login)';

  @override
  String get ruleIncludeSubfolders => 'Include files in subfolders';

  @override
  String get ruleSubfoldersSuffix => ' (incl. subfolders)';

  @override
  String get optionRemoveEmptyFolders =>
      'Remove folders left empty after moving files';

  @override
  String get updateCheckMenuItem => 'Check for Updates';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateAvailableTitle => 'A new version is available';

  @override
  String updateAvailableBody(String appName, String current, String latest) {
    return '$appName $latest is available. You have $current.';
  }

  @override
  String get updateReleaseNotes => 'What\'s new';

  @override
  String updateMoreChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more',
      one: 'and 1 more',
    );
    return '$_temp0';
  }

  @override
  String get updateViewReleaseNotes => 'Release notes';

  @override
  String get updateNow => 'Update now';

  @override
  String get updateLater => 'Later';

  @override
  String get updateSkipVersion => 'Skip this version';

  @override
  String get updateDownloading => 'Downloading…';

  @override
  String get updateVerifying => 'Verifying the file…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '$received / $total';
  }

  @override
  String get updateCancel => 'Cancel';

  @override
  String get updateFailedTitle => 'Couldn\'t update';

  @override
  String get updateCheckFailedTitle => 'Couldn\'t check for updates';

  @override
  String get updateErrorNetwork =>
      'Couldn\'t reach the update server. Check your internet connection and try again.';

  @override
  String get updateErrorChecksum =>
      'The downloaded file didn\'t pass verification, so it was not installed. Please try again later.';

  @override
  String get updateErrorInstall => 'Couldn\'t start the installation.';

  @override
  String get updateErrorGeneric =>
      'The update server sent an unexpected response. Please try again later.';

  @override
  String get updateUpToDateTitle => 'You\'re up to date';

  @override
  String updateUpToDateBody(String version) {
    return 'You\'re using version $version.';
  }

  @override
  String get updateUnavailableTitle => 'Install it manually';

  @override
  String updateUnavailableBody(String latest) {
    return 'Version $latest is available, but the app can\'t install it automatically. Please download it from the release page.';
  }

  @override
  String get updateOpenReleasePage => 'Open release page';

  @override
  String get updateMacosOpenedTitle => 'The installer window is open';

  @override
  String updateMacosOpenedBody(String appName) {
    return 'In the window that opened, drag $appName to the Applications folder. If it\'s running, quit it first and replace the old copy.';
  }

  @override
  String get updateWindowsInstallTitle => 'The installer is open';

  @override
  String updateWindowsInstallBody(String appName) {
    return '$appName must quit before it can be updated. Follow the installer\'s instructions.';
  }

  @override
  String updateQuitApp(String appName) {
    return 'Quit $appName';
  }

  @override
  String get updateLinuxInstallTitle => 'Ready to install';

  @override
  String updateLinuxInstallBody(String appName) {
    return '$appName will quit and install the update, then start again automatically.';
  }

  @override
  String get updateQuitAndInstall => 'Quit and install';

  @override
  String get targetUserCachesTitle => 'User Caches';

  @override
  String get targetUserCachesDesc =>
      'App caches in ~/Library/Caches. Apps rebuild these on demand.';

  @override
  String get targetUserLogsTitle => 'User Logs';

  @override
  String get targetUserLogsDesc => 'Diagnostic logs in ~/Library/Logs.';

  @override
  String get targetTrashTitle => 'Trash';

  @override
  String get targetTrashDesc =>
      'Items already in the Trash (including iCloud Drive). Cleaning empties the Trash.';

  @override
  String get targetSavedStateTitle => 'Saved Application State';

  @override
  String get targetSavedStateDesc => 'Window positions restored on relaunch.';

  @override
  String get targetWinTempTitle => 'Temporary Files';

  @override
  String get targetWinTempDesc =>
      'Files in your %TEMP% folder. Files in use are skipped.';

  @override
  String get targetWinInetCacheTitle => 'Internet Cache';

  @override
  String get targetWinInetCacheDesc => 'Windows internet cache (INetCache).';

  @override
  String get targetWinCrashDumpsTitle => 'Crash Dumps';

  @override
  String get targetWinCrashDumpsDesc => 'Dump files left by crashed programs.';

  @override
  String get targetWinWerTitle => 'Error Reports';

  @override
  String get targetWinWerDesc => 'Files collected by Windows Error Reporting.';

  @override
  String get targetBrowserChromeTitle => 'Chrome Cache';

  @override
  String get targetBrowserChromeDesc =>
      'Cache of the default Chrome profile. Bookmarks and sign-ins are untouched.';

  @override
  String get targetBrowserEdgeTitle => 'Edge Cache';

  @override
  String get targetBrowserEdgeDesc =>
      'Cache of the default Edge profile. Bookmarks and sign-ins are untouched.';

  @override
  String get targetXcodeDerivedTitle => 'Xcode DerivedData';

  @override
  String get targetXcodeDerivedDesc =>
      'Intermediate build products. Next build is a clean build.';

  @override
  String get targetXcodeArchivesTitle => 'Xcode Archives';

  @override
  String get targetXcodeArchivesDesc =>
      'Archived builds (.xcarchive) used for App Store uploads.';

  @override
  String get targetIosDeviceSupportTitle => 'iOS Device Support';

  @override
  String get targetIosDeviceSupportDesc =>
      'Debug symbols per iOS version. Re-downloaded when you plug the device in.';

  @override
  String get targetSimulatorsTitle => 'iOS Simulator Devices';

  @override
  String get targetSimulatorsDesc =>
      'Simulator disk images. Delete unused ones via \"xcrun simctl delete unavailable\".';

  @override
  String get targetGradleTitle => 'Gradle Caches';

  @override
  String get targetGradleDesc =>
      'Android dependency and build caches in ~/.gradle/caches.';

  @override
  String get targetPubCacheTitle => 'Dart Pub Cache';

  @override
  String get targetPubCacheDesc =>
      'Downloaded Dart/Flutter packages. Re-fetched by \"flutter pub get\".';

  @override
  String get targetCocoapodsTitle => 'CocoaPods Cache';

  @override
  String get targetCocoapodsDesc => 'Downloaded pods.';

  @override
  String get targetNpmTitle => 'npm / Yarn / pnpm Cache';

  @override
  String get targetNpmDesc => 'Package manager download caches.';

  @override
  String get targetHomebrewTitle => 'Homebrew Cache';

  @override
  String get targetHomebrewDesc =>
      'Downloaded bottles/formulae. Same as \"brew cleanup --prune=all\".';

  @override
  String get targetPipTitle => 'pip Cache';

  @override
  String get targetPipDesc => 'Python package downloads.';

  @override
  String get targetNugetTitle => 'NuGet Cache';

  @override
  String get targetNugetDesc =>
      'NuGet v3 download cache. Re-fetched on the next restore.';

  @override
  String get groupSystem => 'System';

  @override
  String get groupDeveloper => 'Developer';

  @override
  String get groupBrowser => 'Browsers';

  @override
  String get safetySafe => 'SAFE';

  @override
  String get safetyRebuild => 'REBUILDS';

  @override
  String get safetyReview => 'REVIEW';

  @override
  String get navJunk => 'Junk';

  @override
  String get junkTitle => 'Junk cleanup';

  @override
  String get junkScan => 'Scan';

  @override
  String get junkRescan => 'Scan again';

  @override
  String get junkScanning => 'Scanning…';

  @override
  String get junkIntro =>
      'Finds caches, temporary files and developer leftovers to win back space. Cleaned items are deleted right away, not sent to the Trash.';

  @override
  String get junkEmptyScanned => 'No junk to clean.';

  @override
  String junkSelectedSummary(int count, String size) {
    return '$count selected · $size';
  }

  @override
  String junkTotalFound(String size) {
    return 'Found $size in total';
  }

  @override
  String get junkClean => 'Delete selected permanently';

  @override
  String junkCleaning(int done, int total) {
    return 'Cleaning… $done / $total';
  }

  @override
  String get junkConfirmTitle => 'Delete permanently?';

  @override
  String junkConfirmBody(int count, String size) {
    return 'The $count selected items ($size) are deleted right away, without going to the Trash. They can\'t be restored from the Trash.';
  }

  @override
  String junkConfirmReview(String names) {
    return 'Includes items that need a closer look: $names';
  }

  @override
  String get junkConfirmAction => 'Delete permanently';

  @override
  String junkFreed(String size) {
    return 'Permanently deleted $size';
  }

  @override
  String junkFailed(int count, String reason) {
    return 'Could not remove $count items: $reason';
  }

  @override
  String junkUnreadable(String paths) {
    return 'Some folders could not be read: $paths';
  }

  @override
  String get junkRestricted =>
      'Some folders could not be fully measured because of permissions. Allowing Full Disk Access in System Settings › Privacy & Security gives a more accurate result.';

  @override
  String junkScanFailed(String error) {
    return 'Scan failed: $error';
  }

  @override
  String get junkUnsupported =>
      'Junk cleanup is not supported on this operating system.';

  @override
  String get junkSelectGroup => 'Select whole group';

  @override
  String get navOverview => 'Overview';

  @override
  String get overviewTitle => 'Disk';

  @override
  String get overviewRefresh => 'Refresh';

  @override
  String get overviewUsedPercent => 'used';

  @override
  String get overviewFree => 'Free';

  @override
  String get overviewUsed => 'Used';

  @override
  String get overviewTotal => 'Total';

  @override
  String get overviewJunkFound => 'Junk found';

  @override
  String get overviewJunkNotScanned => 'Not scanned yet';

  @override
  String get overviewJunkScanning => 'Scanning…';

  @override
  String overviewFreeable(String size) {
    return 'Cleaning the current selection frees about $size';
  }

  @override
  String get overviewCardJunkTitle => 'Junk cleanup';

  @override
  String get overviewCardJunkSubtitle =>
      'Caches, temp files, developer leftovers · permanent delete';

  @override
  String get overviewCardTidyTitle => 'Auto tidy';

  @override
  String overviewCardTidySubtitle(int count) {
    return '$count rules are watching your folders';
  }

  @override
  String get overviewUnavailable => 'Could not read the disk capacity.';

  @override
  String get fdaBannerText =>
      'Full Disk Access is off — some caches (Safari, Mail…) stay hidden.';

  @override
  String get fdaShowMe => 'Show me how';

  @override
  String get fdaOpenSettings => 'Open Settings';

  @override
  String get fdaGranted => 'GRANTED';

  @override
  String get fdaWaiting => 'WAITING FOR PERMISSION…';

  @override
  String get fdaStep1Title => 'Open Full Disk Access settings';

  @override
  String get fdaStep1Body =>
      'macOS keeps some folders (Safari, Mail, Messages…) private unless you allow an app explicitly. Press the button below to jump straight to System Settings › Privacy & Security › Full Disk Access.';

  @override
  String get fdaStep2Title => 'Click \"+\" and unlock';

  @override
  String get fdaStep2Body =>
      'Click the \"+\" button under the list. macOS asks for Touch ID or your password before it lets you change this setting.';

  @override
  String fdaStep3Title(String appName) {
    return 'Pick $appName';
  }

  @override
  String fdaStep3Body(String appName) {
    return 'In the file picker, search for \"$appName\" (or browse to Applications), select it and click Open. You can also drag it from a Finder window straight into the list.';
  }

  @override
  String get fdaStep4Title => 'Quit & Reopen';

  @override
  String fdaStep4Body(String appName) {
    return 'macOS explains that $appName only gets the permission after a restart. Click \"Quit & Reopen\" — it comes right back and the warning banner is gone.';
  }

  @override
  String get fdaStep5Title => 'All set';

  @override
  String fdaStep5Body(String appName) {
    return '$appName now shows a switch turned on in the list. Scanning again will include caches that were hidden before.';
  }

  @override
  String fdaShowInFinder(String appName) {
    return 'Show $appName in Finder';
  }

  @override
  String get fdaBack => 'Back';

  @override
  String get fdaNext => 'Next';

  @override
  String get fdaDone => 'Done';

  @override
  String get fdaClose => 'Close';

  @override
  String get navApps => 'Uninstall';

  @override
  String get appsTitle => 'Apps';

  @override
  String get appsSearchHint => 'Search apps';

  @override
  String get appsRefresh => 'Reload';

  @override
  String get appsEmpty => 'No installed apps found.';

  @override
  String get appsSelectHint => 'Select an app to see its leftover files';

  @override
  String get appsNoBundleId => 'no bundle id';

  @override
  String appsVersion(String version) {
    return 'v$version';
  }

  @override
  String get appsFinding => 'Looking for leftover files…';

  @override
  String appsLeftoversTitle(int count) {
    return 'Leftovers in ~/Library · $count';
  }

  @override
  String get appsLeftoversNone => 'Nothing found.';

  @override
  String get appsLeftoversNameHint =>
      'Items found only by a similar name may belong to another app, so they are not selected by default. Check them yourself.';

  @override
  String get appsMatchName => 'NAME MATCH';

  @override
  String appsToRemove(String size) {
    return '$size to remove';
  }

  @override
  String get appsUninstall => 'Uninstall';

  @override
  String get appsUninstalling => 'Removing…';

  @override
  String appsConfirmTitle(String name) {
    return 'Uninstall $name?';
  }

  @override
  String appsConfirmBody(int count, String size) {
    return 'Moves $count items ($size) to the Trash. You can restore them from the Trash.';
  }

  @override
  String get appsConfirmAction => 'Move to Trash';

  @override
  String appsMoved(String size) {
    return 'Moved $size to the Trash';
  }

  @override
  String appsFailed(int count, String reason) {
    return 'Could not move $count items: $reason';
  }

  @override
  String get appsReveal => 'Show in Finder';

  @override
  String historyJunkTitle(int count) {
    return 'Cleaned $count junk items';
  }

  @override
  String historyJunkWhere(String size) {
    return 'Deleted permanently · $size';
  }

  @override
  String get historyJunkIrreversible =>
      'Junk cleanup deletes right away without using the Trash, so it cannot be undone.';

  @override
  String historyUninstallTitle(String name) {
    return 'Uninstalled $name';
  }

  @override
  String historyUninstallWhere(int count, String size) {
    return 'Moved to Trash · $count items · $size';
  }

  @override
  String get historyUninstallUndoHint =>
      'The app was moved to the Trash. To undo, restore it from the Trash yourself.';

  @override
  String get navStorage => 'Storage';

  @override
  String get storageTitle => 'Storage breakdown';

  @override
  String get storageIntro =>
      'Scans the disk once and shows how much is used by applications, documents, music, video and everything else, and which folders hold it. This can take a few minutes depending on the disk.';

  @override
  String get storageAnalyze => 'Analyze';

  @override
  String get storageReanalyze => 'Analyze again';

  @override
  String get storageCancel => 'Cancel';

  @override
  String storageScanning(String files, String size) {
    return 'Analyzing… $files files · $size';
  }

  @override
  String get storageCancelled => 'Analysis was cancelled.';

  @override
  String get storageFailed => 'Could not analyze the disk.';

  @override
  String storageScannedAt(String time) {
    return 'Analyzed $time';
  }

  @override
  String storageUnreadable(int count) {
    return '$count items could not be read, so sizes may be smaller than the real ones.';
  }

  @override
  String get storageNoDisk => 'No readable disk was found.';

  @override
  String get storageCatApplications => 'Applications';

  @override
  String get storageCatDocuments => 'Documents';

  @override
  String get storageCatMusic => 'Music';

  @override
  String get storageCatVideo => 'Video';

  @override
  String get storageCatOther => 'Other';

  @override
  String storageFileCount(int count) {
    return '$count files';
  }

  @override
  String get storageEmptyCategory => 'No files of this kind.';

  @override
  String get storageDirectFiles => 'Files directly in this folder';

  @override
  String get storageLargestFiles => 'Largest files';

  @override
  String get storageReveal => 'Show in folder';

  @override
  String get storageTrash => 'Move to Trash';

  @override
  String get storageTrashTitle => 'Move to the Trash?';

  @override
  String storageTrashFolderBody(String path, String size) {
    return '$path\n\nEverything in this folder (of every kind), about $size, will be moved to the Trash. You can restore it from there.';
  }

  @override
  String storageTrashFileBody(String path, String size) {
    return '$path\n\n$size will be moved to the Trash. You can restore it from there.';
  }

  @override
  String get storageTrashAction => 'Move to Trash';

  @override
  String storageTrashFailed(String error) {
    return 'Could not move it to the Trash: $error';
  }

  @override
  String get navDuplicates => 'Duplicates';

  @override
  String get dupTitle => 'Find duplicates';

  @override
  String get dupIntro =>
      'Choose a folder and the files inside are compared by content, grouping identical ones together. Files are found even when their names differ.';

  @override
  String get dupSkipNote =>
      'Hidden folders and packages such as apps and photo libraries are not looked into.';

  @override
  String get dupPickFolder => 'Choose folder';

  @override
  String get dupChangeFolder => 'Other folder';

  @override
  String get dupRescan => 'Scan again';

  @override
  String dupListing(int files) {
    return 'Listing files… $files';
  }

  @override
  String dupHashing(String done, String total) {
    return 'Comparing contents… $done / $total';
  }

  @override
  String get dupCancelled =>
      'Scan stopped. These are the results found before stopping.';

  @override
  String dupFailed(String error) {
    return 'Could not scan: $error';
  }

  @override
  String dupNone(int count) {
    return 'No files with identical content. ($count files compared)';
  }

  @override
  String dupSummary(int groups, int files, String size) {
    return '$groups groups · $files files · keep one of each to free $size';
  }

  @override
  String dupGroupTitle(int count, String size) {
    return '$count identical files · $size each';
  }

  @override
  String get dupOldest => 'Oldest';

  @override
  String get dupKeepOne => 'Keep at least one file in each group';

  @override
  String get dupSelectExtras => 'Select all but the oldest';

  @override
  String get dupClearSelection => 'Clear selection';

  @override
  String dupSelectedSummary(int count, String size) {
    return '$count selected · $size';
  }

  @override
  String get dupTrash => 'Move to Trash';

  @override
  String get dupConfirmTitle => 'Move duplicates to the Trash?';

  @override
  String dupConfirmBody(int count, String size) {
    return '$count files ($size) will be moved to the Trash. At least one file in each group is kept. You can restore them from the Trash.';
  }

  @override
  String get dupConfirmAction => 'Move to Trash';

  @override
  String dupMoved(String size) {
    return 'Moved $size to the Trash';
  }

  @override
  String dupTrashFailed(int count, String reason) {
    return 'Could not move $count files: $reason';
  }

  @override
  String dupUnreadable(int count) {
    return '$count unreadable items were left out of the comparison.';
  }

  @override
  String historyDuplicatesTitle(int count) {
    return 'Cleaned $count duplicate files';
  }

  @override
  String historyDuplicatesWhere(String folder, String size) {
    return 'Moved to Trash · $folder · $size';
  }

  @override
  String get historyDuplicatesUndoHint =>
      'Duplicates were moved to the Trash. To undo, restore them from the Trash yourself.';

  @override
  String get dupStop => 'Stop';

  @override
  String dupFoundSoFar(int groups, int files) {
    return '$groups groups · $files files found so far';
  }

  @override
  String dupElapsed(String time) {
    return 'Elapsed $time';
  }

  @override
  String dupTook(String time) {
    return 'took $time';
  }

  @override
  String get dupStepListing => 'Step 1 · Listing files';

  @override
  String get dupStepListingBody =>
      'The whole folder is listed first to find files of the same size. This can take a few minutes when there are many files.';

  @override
  String get dupStepComparing => 'Step 2 · Comparing contents';

  @override
  String get dupStepComparingBody =>
      'Files of the same size are compared by content. Identical files are listed here as soon as they are found.';

  @override
  String get dupListingStopNote =>
      'Duplicates start to appear in step 2. If you stop during step 1, there are no results to show.';

  @override
  String get dupCancelledEmpty =>
      'Stopped before any duplicates were found, so there are no results to show.';

  @override
  String get dupRevealFinder => 'Show in Finder';

  @override
  String get dupRevealExplorer => 'Show in Explorer';

  @override
  String get dupTrashOne => 'Move to Trash';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsTextScale => 'Text size';

  @override
  String get settingsTextScaleReset => 'Default';

  @override
  String get settingsSectionCleanup => 'Cleanup';

  @override
  String get settingsCleanupTidy => 'Auto tidy';

  @override
  String get optionRemoveEmptyFoldersHint =>
      'When a rule that includes subfolders moves files out and a folder is left empty, that folder is removed. The watched folder itself and move destinations are never removed.';

  @override
  String get settingsLoginItem => 'Stay in the tray (launch at login)';

  @override
  String get settingsLoginItemHint =>
      'When on, the app keeps an icon in the tray, keeps running after you close the window, and starts without a window when you log in to run your auto-tidy rules. When off, there\'s no tray icon, closing the window quits the app, and auto-tidy only runs while the app is open.';

  @override
  String dupTrashingProgress(int done, int total) {
    return 'Moving to the Trash… $done / $total';
  }

  @override
  String dupTrashStopped(int count) {
    return 'Stopped moving to the Trash. The remaining $count files are still selected.';
  }

  @override
  String get junkPermanentBadge => 'Permanent delete';

  @override
  String get junkPermanentNote =>
      'Skips the Trash, so it can\'t be restored, and the space is freed right away.';

  @override
  String get dupBackup => 'Move to backup folder & delete';

  @override
  String get dupBackupPick => 'Choose backup folder';

  @override
  String get dupBackupInside =>
      'The scanned folder cannot be used as the backup folder. Choose another.';

  @override
  String get dupBackupConfirmTitle => 'Move to the backup folder and delete?';

  @override
  String dupBackupConfirmBody(int count, String size, String dest) {
    return '$count files ($size) will be moved to the folder below, keeping the scanned folder name and subfolders so you can tell where each file came from.\n\nThey are permanently removed from their original location and cannot be restored from the Trash; only the backup copy remains. At least one file in each group is kept.\n\n$dest';
  }

  @override
  String get dupBackupConfirmAction => 'Move and delete';

  @override
  String dupMovedBackup(String size, String dest) {
    return 'Moved $size to the backup folder: $dest';
  }

  @override
  String dupBackingUpProgress(int done, int total) {
    return 'Moving to backup folder… $done / $total';
  }

  @override
  String historyDuplicatesBackupWhere(String folder, String size, String dest) {
    return 'Moved to backup · $folder · $size · $dest';
  }

  @override
  String get historyDuplicatesBackupHint =>
      'Duplicates were moved to the backup folder and removed from their original place. To undo, copy them back yourself.';
}
