import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/note_search.dart';
import '../platform/timeline_shelves.dart';
import 'nex_banner.dart';
import 'nex_dialog.dart';
import 'tag_label.dart';

enum _SavedViewAction { rename, delete }

/// Concise, localized description of a saved view's criteria.
String nexSavedViewSummary(
  BuildContext context,
  SavedFilterView view,
  List<Tag> allTags,
) {
  final l10n = AppLocalizations.of(context);
  final byId = {for (final tag in allTags) tag.id: tag};
  final parts = <String>[
    if (view.query.isNotEmpty) '“${view.query}”',
    for (final type in view.types) nexNoteTypeFilterLabel(l10n, type.wireName),
    for (final id in view.tagIds)
      if (byId[id] case final tag?)
        nexTagLabel(tag, l10n)
      else
        l10n.searchFilterMissingTag,
    if (view.datePreset != NoteDatePreset.any)
      _datePresetLabel(l10n, view.datePreset),
  ];
  return parts.join(' · ');
}

String _datePresetLabel(AppLocalizations l10n, NoteDatePreset preset) =>
    switch (preset) {
      NoteDatePreset.any => l10n.searchFilterAnyTime,
      NoteDatePreset.today => l10n.searchFilterToday,
      NoteDatePreset.last7Days => l10n.searchFilterLast7Days,
      NoteDatePreset.last30Days => l10n.searchFilterLast30Days,
    };

String _suggestedViewName(BuildContext context, NoteSearchController search) {
  final l10n = AppLocalizations.of(context);
  final byId = {for (final tag in search.allTags) tag.id: tag};
  final parts = <String>[
    if (search.query.text.trim().isNotEmpty) search.query.text.trim(),
    for (final id in search.tags)
      if (byId[id] case final tag?) nexTagLabel(tag, l10n),
    for (final type in search.types)
      nexNoteTypeFilterLabel(l10n, type.wireName),
    if (search.datePreset != NoteDatePreset.any)
      _datePresetLabel(l10n, search.datePreset),
  ];
  return parts.join(' · ');
}

/// Asks for a name and saves the active search query and filters as a view.
Future<SavedFilterView?> nexShowSaveFilterViewDialog(
  BuildContext context, {
  required NoteSearchController search,
  required NexPreferences preferences,
}) async {
  if (!search.narrowed) return null;
  final l10n = AppLocalizations.of(context);
  void showLimitReached() {
    final limit = nexDigits(
      '${NexPreferences.maxSavedViews}',
      persian: l10n.localeName.startsWith('fa'),
    );
    nexShowBanner(
      context,
      message: l10n.savedViewsLimitReached(limit),
      kind: NexBannerKind.failed,
      haptics: preferences.haptics,
    );
  }

  if (preferences.savedFilterViewsAtLimit) {
    showLimitReached();
    return null;
  }
  final initial = _suggestedViewName(context, search);
  final preview = SavedFilterView(
    id: 'preview',
    name: initial.isEmpty ? l10n.saveView : initial,
    query: search.query.text,
    tagIds: search.tags,
    types: search.types,
    datePreset: search.datePreset,
  );
  final summary = nexSavedViewSummary(context, preview, search.allTags);
  final name = await _askViewName(
    context,
    title: l10n.saveView,
    initial: initial,
    confirmLabel: l10n.save,
    summary: summary.isEmpty ? null : summary,
  );
  if (name == null || name.isEmpty) return null;
  final saved = await preferences.saveFilterView(
    name: name,
    query: search.query.text,
    tagIds: search.tags,
    types: search.types,
    datePreset: search.datePreset,
  );
  if (saved == null) {
    if (context.mounted && preferences.savedFilterViewsAtLimit) {
      showLimitReached();
    }
    return null;
  }
  if (context.mounted) {
    nexShowBanner(
      context,
      message: l10n.viewSaved(saved.name),
      kind: NexBannerKind.done,
      haptics: preferences.haptics,
    );
  }
  return saved;
}

/// Prompts for a new name and renames [view] without touching any notes.
Future<bool> nexShowRenameFilterViewDialog(
  BuildContext context, {
  required SavedFilterView view,
  required NexPreferences preferences,
}) async {
  final l10n = AppLocalizations.of(context);
  final next = await _askViewName(
    context,
    title: l10n.renameViewTitle,
    initial: view.name,
    confirmLabel: l10n.save,
  );
  if (next == null || next.isEmpty || next == view.name) return false;
  return preferences.renameFilterView(view.id, next);
}

/// Removes [view] from preferences (never touching any notes) with Undo.
Future<void> nexDeleteFilterView(
  BuildContext context, {
  required SavedFilterView view,
  required NexPreferences preferences,
}) async {
  final l10n = AppLocalizations.of(context);
  final index = preferences.savedFilterViews.indexWhere((v) => v.id == view.id);
  final removed = await preferences.deleteFilterView(view.id);
  if (!removed || !context.mounted) return;
  nexShowBanner(
    context,
    message: l10n.viewDeleted(view.name),
    haptics: false,
    actionLabel: l10n.undo,
    onAction: () => unawaited(
      preferences.restoreFilterView(view, index: index < 0 ? 0 : index),
    ),
  );
}

Future<String?> _askViewName(
  BuildContext context, {
  required String title,
  required String initial,
  required String confirmLabel,
  String? summary,
}) => nexShowDialog<String>(
  context: context,
  builder: (_) => _ViewNameDialog(
    title: title,
    initial: initial,
    confirmLabel: confirmLabel,
    summary: summary,
  ),
);

class _ViewNameDialog extends StatefulWidget {
  const _ViewNameDialog({
    required this.title,
    required this.initial,
    required this.confirmLabel,
    this.summary,
  });

  final String title;
  final String initial;
  final String confirmLabel;
  final String? summary;

  @override
  State<_ViewNameDialog> createState() => _ViewNameDialogState();
}

class _ViewNameDialogState extends State<_ViewNameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (ctx, value, _) {
        final canSave = value.text.trim().isNotEmpty;
        return NexAlertDialog(
          title: Text(widget.title),
          content: NexDialogBody(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexAutoDirection(
                  controller: _controller,
                  builder: (context, direction) => TextField(
                    key: const ValueKey('saved-view-name-field'),
                    controller: _controller,
                    selectionWidthStyle: BoxWidthStyle.tight,
                    contextMenuBuilder: nexReadingMenu,
                    autofocus: true,
                    textDirection: direction,
                    textAlign: TextAlign.start,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: l10n.saveViewNameHint,
                    ),
                    onSubmitted: (raw) {
                      final trimmed = raw.trim();
                      if (trimmed.isNotEmpty) Navigator.pop(ctx, trimmed);
                    },
                  ),
                ),
                if (widget.summary case final summary?) ...[
                  const SizedBox(height: NexSpacing.sm),
                  Text(
                    summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: canSave
                  ? () => Navigator.pop(ctx, _controller.text.trim())
                  : null,
              child: Text(widget.confirmLabel),
            ),
          ],
        );
      },
    );
  }
}

/// The saved-views list shown on the empty search screen.
class SavedViewsEmptySection extends StatelessWidget {
  const SavedViewsEmptySection({
    super.key,
    required this.views,
    required this.allTags,
    required this.preferences,
    required this.onSelect,
  });

  final List<SavedFilterView> views;
  final List<Tag> allTags;
  final NexPreferences preferences;
  final ValueChanged<SavedFilterView> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.savedViews, style: theme.textTheme.titleSmall),
        const SizedBox(height: NexSpacing.sm),
        NexSurface(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, view) in views.indexed) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    indent: NexSpacing.md,
                    endIndent: NexSpacing.md,
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                _SavedViewTile(
                  view: view,
                  summary: nexSavedViewSummary(context, view, allTags),
                  preferences: preferences,
                  onSelect: () => onSelect(view),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SavedViewTile extends StatelessWidget {
  const _SavedViewTile({
    required this.view,
    required this.summary,
    required this.preferences,
    required this.onSelect,
  });

  final SavedFilterView view;
  final String summary;
  final NexPreferences preferences;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showSubtitle =
        summary.isNotEmpty &&
        summary != view.name &&
        summary != '“${view.name}”';
    return ListTile(
      key: ValueKey('saved-view-row-${view.id}'),
      leading: Icon(
        view.filterCount > 0
            ? Icons.bookmarks_outlined
            : Icons.bookmark_outline,
        size: 20,
        color: scheme.primary,
      ),
      title: Text(
        view.name,
        textDirection: nexDirectionOf(view.name),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: showSubtitle
          ? Text(
              summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            )
          : null,
      trailing: _SavedViewMenu(view: view, preferences: preferences),
      onTap: onSelect,
    );
  }
}

class _SavedViewMenu extends StatelessWidget {
  const _SavedViewMenu({required this.view, required this.preferences});

  final SavedFilterView view;
  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NexPopupMenuButton<_SavedViewAction>(
      key: ValueKey('saved-view-menu-${view.id}'),
      tooltip: l10n.viewOptions,
      icon: const Icon(Icons.more_vert, size: 20),
      onSelected: (action) => switch (action) {
        _SavedViewAction.rename => unawaited(
          nexShowRenameFilterViewDialog(
            context,
            view: view,
            preferences: preferences,
          ),
        ),
        _SavedViewAction.delete => unawaited(
          nexDeleteFilterView(context, view: view, preferences: preferences),
        ),
      },
      itemBuilder: (context) => [
        nexMenuItem(
          value: _SavedViewAction.rename,
          icon: Icons.drive_file_rename_outline,
          label: l10n.rename,
        ),
        nexMenuItem(
          value: _SavedViewAction.delete,
          icon: Icons.delete_outline,
          label: l10n.delete,
          destructive: true,
        ),
      ],
    );
  }
}

/// Compact horizontal bar shown above search results for one-tap view
/// switching, saving the current criteria, and managing the active view.
class SavedViewsStrip extends StatelessWidget {
  const SavedViewsStrip({
    super.key,
    required this.search,
    required this.preferences,
    required this.onSelect,
  });

  final NoteSearchController search;
  final NexPreferences preferences;
  final ValueChanged<SavedFilterView> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final views = preferences.savedFilterViews;
    final active = search.matchingSavedView(views);
    final canSave = search.narrowed && active == null;
    if (!canSave && views.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: NexSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsetsDirectional.only(
                start: NexSpacing.md,
                end: active == null ? NexSpacing.md : NexSpacing.xs,
              ),
              child: Row(
                children: [
                  if (canSave)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: NexSpacing.sm,
                      ),
                      child: ActionChip(
                        key: const ValueKey('save-filter-view-button'),
                        avatar: const Icon(
                          Icons.bookmark_add_outlined,
                          size: 18,
                        ),
                        label: Text(l10n.saveView),
                        onPressed: () => unawaited(
                          nexShowSaveFilterViewDialog(
                            context,
                            search: search,
                            preferences: preferences,
                          ),
                        ),
                      ),
                    ),
                  for (final view in views)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: NexSpacing.sm,
                      ),
                      child: ChoiceChip(
                        key: ValueKey('saved-view-chip-${view.id}'),
                        selected: active?.id == view.id,
                        label: Text(
                          view.name,
                          textDirection: nexDirectionOf(view.name),
                        ),
                        onSelected: (_) => onSelect(view),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (active != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
              child: _SavedViewMenu(view: active, preferences: preferences),
            ),
        ],
      ),
    );
  }
}
