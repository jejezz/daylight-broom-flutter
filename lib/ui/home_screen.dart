import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_identity.dart';
import '../engine/history.dart';
import '../engine/tidy_service.dart';
import '../l10n/app_localizations.dart';
import '../settings/app_settings.dart';
import 'broom/buttons.dart';
import 'broom/glass.dart';
import '../theme/app_theme.dart';
import 'history_list.dart';
import 'preview_dialog.dart';
import 'presets_dialog.dart';
import 'rule_editor.dart';
import '../rules/rule.dart';
import 'rules_list.dart';

/// 메인 화면: 규칙 요약 + "지금 정리" + 최근 기록. 규칙도 기록도 없으면 빈 상태 (ui-ux.md §6).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.service});

  final TidyService service;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  /// 트레이 메뉴의 "지금 정리"도 이 경로로 들어온다.
  Future<void> tidyNow() async {
    final results = await showTidyPreview(context, widget.service);
    if (!mounted || results == null || results.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final failed = results.where((r) => !r.succeeded).length;
    _toast(failed == 0 ? l10n.tidyDone(results.length) : l10n.tidyDonePartial(results.length - failed, failed));
  }

  Future<void> _editRule([Rule? rule]) async {
    final saved = await showRuleEditor(context, widget.service, rule: rule);
    if (saved != null) await widget.service.saveRule(saved);
  }

  Future<void> _deleteRule(Rule rule) async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.ruleDeleteTitle),
        content: Text(l10n.ruleDeleteBody(rule.name)),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error, foregroundColor: theme.colorScheme.onError),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.ruleDelete),
          ),
        ],
      ),
    );
    if (ok == true) await widget.service.deleteRule(rule.id);
  }

  Future<void> _undo(HistoryEntry entry) async {
    final l10n = AppLocalizations.of(context);
    try {
      await widget.service.undo(entry);
      if (mounted) _toast(l10n.undoDone);
    } on Object catch (e) {
      if (mounted) _toast(l10n.undoFailed('$e'), copyable: '$e');
    }
  }

  Future<void> _clearHistory() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.historyClearTitle),
        content: Text(l10n.historyClearBody),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.historyClear)),
        ],
      ),
    );
    if (ok == true) await widget.service.clearHistory();
  }

  void _toast(String message, {String? copyable}) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
        action: copyable == null
            ? null
            : SnackBarAction(label: l10n.commonCopy, onPressed: () => Clipboard.setData(ClipboardData(text: copyable))),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.service,
      builder: (context, _) {
        final service = widget.service;
        final empty = service.rules.isEmpty && service.history.isEmpty;
        return empty ? _emptyState(context) : _content(context);
      },
    );
  }

  Widget _emptyState(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(AppIdentity.iconAsset, width: 48, height: 48),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.homeEmptyTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(onPressed: _editRule, child: Text(l10n.homeEmptyAction)),
          const SizedBox(height: AppSpacing.sm),
          TextButton(onPressed: () => showPresetsDialog(context, widget.service), child: Text(l10n.presetsStart)),
        ],
      ),
    );
  }

  Widget _section(String title, Widget body, {Widget? action}) => GlassCard(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 32,
              child: Row(
                children: [
                  Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
                  ?action,
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(child: body),
          ],
        ),
      );

  Widget _content(BuildContext context) {
    final settings = AppSettingsScope.of(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final service = widget.service;
    final error = service.watchError;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (error != null) ...[
            MaterialBanner(
              leading: Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
              content: Text('${l10n.watchErrorTitle}\n${l10n.watchErrorHint}\n$error',
                  style: AppFonts.userContent),
              actions: [TextButton(onPressed: service.dismissWatchError, child: Text(l10n.commonClose))],
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          Row(
            children: [
              Expanded(
                child: Text(l10n.homeRulesSummary(service.rules.where((r) => r.enabled).length),
                    style: theme.textTheme.titleMedium),
              ),
              TextButton(onPressed: () => showPresetsDialog(context, widget.service), child: Text(l10n.presetsTitle)),
              const SizedBox(width: AppSpacing.sm),
              GhostButton(onPressed: _editRule, icon: Icons.add_rounded, label: l10n.rulesAdd),
              const SizedBox(width: AppSpacing.sm),
              GradientButton(onPressed: tidyNow, icon: Icons.cleaning_services_rounded, label: l10n.tidyNow),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: _section(
                    l10n.rulesTitle,
                    RulesList(
                      rules: service.rules,
                      onToggle: (r, v) => service.setRuleEnabled(r.id, v),
                      onEdit: _editRule,
                      onDelete: _deleteRule,
                      onReorder: service.reorderRules,
                      collapsedFolders: settings.collapsedRuleFolders,
                      onToggleFolder: settings.setRuleFolderCollapsed,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xl),
                Expanded(
                  flex: 6,
                  child: _section(
                    l10n.historyTitle,
                    HistoryList(entries: service.history, onUndo: _undo),
                    action: service.history.isEmpty
                        ? null
                        : TextButton.icon(
                            onPressed: _clearHistory,
                            icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                            label: Text(l10n.historyClear),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
