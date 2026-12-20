import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../engine/history.dart';
import '../cleaner/format.dart';
import '../engine/paths.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

/// 기록을 지우기 전에 묻는다. [body]는 어느 기록을 지우는지에 맞춘 설명.
Future<bool> confirmClearHistory(BuildContext context, String body) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.historyClearTitle),
      content: Text(body),
      actions: [
        TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.historyClear)),
      ],
    ),
  );
  return ok == true;
}

/// 기록 카드 제목 오른쪽의 "기록 지우기".
class ClearHistoryButton extends StatelessWidget {
  const ClearHistoryButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
        label: Text(AppLocalizations.of(context).historyClear),
      );
}

class HistoryList extends StatelessWidget {
  const HistoryList({super.key, required this.entries, required this.onUndo});

  final List<HistoryEntry> entries;
  final void Function(HistoryEntry entry) onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (entries.isEmpty) {
      return Center(child: Text(l10n.historyEmpty, style: theme.textTheme.bodySmall));
    }
    final timeFormat = DateFormat.Md(Localizations.localeOf(context).toString()).add_Hm();
    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final e = entries[i];
        final failed = !e.succeeded;
        final bytes = formatBytes(e.bytes ?? 0);
        final (title, where) = switch (e.kind) {
          HistoryKind.junk => (l10n.historyJunkTitle(e.count ?? 0), l10n.historyJunkWhere(bytes)),
          HistoryKind.uninstall => (l10n.historyUninstallTitle(e.fileName), l10n.historyUninstallWhere(e.count ?? 0, bytes)),
          HistoryKind.duplicates => (
            l10n.historyDuplicatesTitle(e.count ?? 0),
            e.resultPath == null
                ? l10n.historyDuplicatesWhere(abbreviateHome(e.sourcePath), bytes)
                : l10n.historyDuplicatesBackupWhere(abbreviateHome(e.sourcePath), bytes, abbreviateHome(e.resultPath!))
          ),
          _ => (
              e.fileName,
              failed
                  ? '${l10n.historyFailed}: ${e.error}'
                  : e.kind == HistoryKind.trash
                      ? l10n.actionTrash
                      : l10n.actionMoveTo(abbreviateHome(_parentOf(e.resultPath ?? ''))),
            ),
        };
        final activity = e.kind == HistoryKind.junk || e.kind == HistoryKind.uninstall || e.kind == HistoryKind.duplicates;
        return ListTile(
          dense: true,
          leading: Icon(
            failed
                ? Icons.error_outline_rounded
                : switch (e.kind) {
                    HistoryKind.junk => Icons.cleaning_services_rounded,
                    HistoryKind.uninstall => Icons.apps_rounded,
                    HistoryKind.duplicates => Icons.copy_all_rounded,
                    HistoryKind.trash => Icons.delete_outline_rounded,
                    HistoryKind.move => Icons.drive_file_move_rounded,
                  },
            size: 22,
            color: failed ? theme.colorScheme.error : null,
          ),
          title: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.userContent.copyWith(
                decoration: e.undone ? TextDecoration.lineThrough : null,
              )),
          subtitle: Text(
            activity ? '${timeFormat.format(e.time)} · $where' : '${timeFormat.format(e.time)} · ${e.ruleName} · $where',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.userContent,
          ),
          trailing: _trailing(context, e, l10n),
        );
      },
    );
  }

  Widget? _trailing(BuildContext context, HistoryEntry e, AppLocalizations l10n) {
    if (!e.succeeded) return null;
    if (e.kind == HistoryKind.junk) {
      return Tooltip(message: l10n.historyJunkIrreversible, child: const Icon(Icons.info_outline_rounded, size: 18));
    }
    if (e.kind == HistoryKind.uninstall) {
      return Tooltip(message: l10n.historyUninstallUndoHint, child: const Icon(Icons.info_outline_rounded, size: 18));
    }
    if (e.kind == HistoryKind.duplicates) {
      return Tooltip(message: e.resultPath == null ? l10n.historyDuplicatesUndoHint : l10n.historyDuplicatesBackupHint, child: const Icon(Icons.info_outline_rounded, size: 18));
    }
    if (e.undone) return Text(l10n.historyUndone, style: Theme.of(context).textTheme.bodySmall);
    if (e.canUndo) return TextButton(onPressed: () => onUndo(e), child: Text(l10n.historyUndo));
    return Tooltip(
      message: l10n.historyUndoUnavailable,
      child: const Icon(Icons.info_outline_rounded, size: 18),
    );
  }

  static String _parentOf(String path) {
    final i = path.lastIndexOf(RegExp(r'[/\\]'));
    return i > 0 ? path.substring(0, i) : path;
  }
}
