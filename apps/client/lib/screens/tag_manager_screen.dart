import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:nex_data/nex_data.dart';

import 'package:nex_ui/nex_ui.dart';

import '../widgets/collection_page.dart';
import '../widgets/nex_shelf.dart';
import '../l10n/app_localizations.dart';
import '../widgets/tag_label.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../widgets/tag_color_picker.dart';

class TagManagerScreen extends StatefulWidget {
  const TagManagerScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  // Takes the service facade, not LibraryMaintenance: maintenance runs inside
  // the database isolate and the UI cannot hold an instance of it.
  final NexServices services;

  /// Only for the colour picker's recently-used row, which is stored per
  /// device rather than with the tag.
  final NexPreferences preferences;

  @override
  State<TagManagerScreen> createState() => _TagManagerScreenState();
}

class _TagManagerScreenState extends State<TagManagerScreen> {
  /// Null until the first read comes back, which is not the same as empty.
  ///
  /// It used to start as `const []`, so a screen whose read had not finished
  /// yet said "no tags yet" and offered to create the first one — to someone
  /// who already had tags. A slow read became a claim that their data was
  /// gone, and an invitation to act on that premise.
  List<TagUsage>? tags;

  @override
  void initState() {
    super.initState();
    unawaited(reload());
  }

  Future<void> reload() async {
    final loaded = await widget.services.tagUsage();
    if (!mounted) return;
    setState(() => tags = loaded);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loaded = tags;
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.tags)),
      // The screen could rename, merge and delete tags but had no way to create
      // one, so a tag could only ever come into existence by tagging a note.
      floatingActionButton: FloatingActionButton(
        // No hero: a page's button never flies into another's (2.8.2).
        heroTag: null,
        onPressed: () => unawaited(_createTag()),
        tooltip: l10n.createTag,
        child: const Icon(Icons.add),
      ),
      body: loaded == null
          ? const NexLoadingList()
          : loaded.isEmpty
          ? NexEmptyState(
              icon: Icons.label_outline,
              message: l10n.noTagsYet,
              action: TextButton.icon(
                onPressed: () => unawaited(_createTag()),
                icon: const Icon(Icons.add),
                label: Text(l10n.createTag),
              ),
            )
          : NexScrollFrame(
              child: ListView(
                // Clear of the add button at the bottom, as well as the
                // system's own strip.
                padding: EdgeInsets.only(bottom: 88 + nexBottomInset(context)),
                children: [
                  NexCollectionHero(
                    icon: Icons.sell_outlined,
                    color: NexHue.violet.on(context),
                    count: loaded.length,
                    title: l10n.tags,
                    hint: l10n.tagsHint,
                  ),
                  for (final value in loaded) _card(value, loaded, l10n),
                ],
              ),
            ),
    );
  }

  /// A tag as its own card: its colour down the edge and as a dot, how many
  /// notes carry it, and a bar for its share of the busiest tag's count.
  Widget _card(TagUsage value, List<TagUsage> all, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    final colour = nexParseTagColor(value.tag.color);
    final most = all.fold<int>(1, (m, t) => t.count > m ? t.count : m);
    return NexCollectionTile(
      key: ValueKey('tag-${value.tag.id}'),
      accent: colour ?? scheme.outline,
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: (colour ?? scheme.outline).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(NexRadius.md),
        ),
        child: Icon(Icons.sell_outlined, color: colour ?? scheme.outline),
      ),
      title: Text(nexTagLabel(value.tag, l10n)),
      progress: value.count / most,
      meta: [
        NexMetaChip(
          icon: Icons.notes_outlined,
          color: colour,
          label: l10n.noteCount(value.count),
        ),
      ],
      onTap: () => unawaited(act('rename', value)),
      trailing: NexPopupMenuButton<String>(
        tooltip: l10n.tagActions,
        onSelected: (action) => act(action, value),
        itemBuilder: (_) => [
          nexMenuItem(
            value: 'color',
            icon: Icons.palette_outlined,
            label: l10n.color,
          ),
          nexMenuItem(
            value: 'rename',
            icon: Icons.drive_file_rename_outline,
            label: l10n.rename,
          ),
          // Only when there is another tag to merge into. With one tag it
          // opened a sheet listing every tag but this one — that is,
          // nothing — and the way out was to dismiss it.
          if (all.length > 1)
            nexMenuItem(
              value: 'merge',
              icon: Icons.merge_outlined,
              label: l10n.merge,
            ),
          nexMenuItem(
            value: 'delete',
            icon: Icons.delete_outline,
            label: l10n.delete,
            destructive: true,
          ),
        ],
      ),
    );
  }

  Future<void> _createTag() async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await nexShowDialog<String>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(l10n.createTag),
        content: NexDialogBody(
          child: NexAutoDirection(
            controller: controller,
            builder: (context, direction) => TextField(
              controller: controller,
              selectionWidthStyle: BoxWidthStyle.tight,
              contextMenuBuilder: nexReadingMenu,
              autofocus: true,
              // A tag is named in whichever language its notes are in, which
              // is not necessarily the interface's.
              textDirection: direction,
              textAlign: TextAlign.start,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(hintText: l10n.tagName),
              onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.addAction),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    // upsertTag is idempotent on name, so re-adding an existing tag is a no-op
    // rather than a duplicate.
    await widget.services.createTag(name);
    await reload();
  }

  Future<void> act(String action, TagUsage value) async {
    final l10n = AppLocalizations.of(context);
    if (action == 'color') {
      final chosen = await TagColorPicker.show(
        context,
        initial: value.tag.color,
        preferences: widget.preferences,
      );
      // A dismissal is not a choice; only an explicit Save clears a colour.
      if (chosen != null) {
        await widget.services.setTagColor(
          tagId: value.tag.id,
          color: chosen.color,
        );
      }
    } else if (action == 'rename') {
      final name = await nexShowDialog<String>(
        context: context,
        builder: (_) => _RenameTagDialog(
          current: value.tag.name,
          otherNames: {
            for (final item in tags ?? const <TagUsage>[])
              if (item.tag.id != value.tag.id) item.tag.name,
          },
        ),
      );
      if (name != null && mounted) {
        try {
          await widget.services.renameTag(value.tag.id, name);
        } catch (_) {
          if (!mounted) return;
          nexShowBanner(
            context,
            message: l10n.operationFailed,
            kind: NexBannerKind.failed,
          );
        }
      }
    } else if (action == 'merge') {
      final target = await nexShowSheet<TagUsage>(
        context: context,
        builder: (context) => ListView(
          shrinkWrap: true,
          children: [
            for (final item in (tags ?? const <TagUsage>[]).where(
              (item) => item.tag.id != value.tag.id,
            ))
              ListTile(
                title: Text(nexTagLabel(item.tag, l10n)),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      );
      if (target != null && mounted) {
        // Destructive and used to be instant: the tap on the target row
        // moved every note carrying the source tag without a word. Delete
        // in this screen has always confirmed; merge now does too, naming
        // both tags and how many notes follow them.
        final ok = await nexShowDialog<bool>(
          context: context,
          builder: (context) => NexAlertDialog(
            title: Text(l10n.mergeTagTitle),
            content: NexDialogBody(
              child: Text(
                l10n.mergeTagBody(
                  value.count,
                  nexTagLabel(value.tag, l10n),
                  nexTagLabel(target.tag, l10n),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.merge),
              ),
            ],
          ),
        );
        if (ok == true) {
          await widget.services.mergeTag(
            sourceId: value.tag.id,
            targetId: target.tag.id,
          );
          if (mounted) {
            // No undo on purpose: a merge is not reversible without
            // remembering which of the target's notes arrived from the
            // source, and no such record exists. The confirmation names the
            // cost; the banner — the target keeps the notes, said with its
            // own name — is the receipt.
            nexShowBanner(
              context,
              message: l10n.mergeTagDone(nexTagLabel(target.tag, l10n)),
              haptics: false,
            );
          }
        }
      }
    } else if (action == 'delete') {
      final ok = await nexShowDialog<bool>(
        context: context,
        builder: (context) => NexAlertDialog(
          title: Text(l10n.deleteTag),
          content: NexDialogBody(child: Text(l10n.deleteTagBody)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.delete),
            ),
          ],
        ),
      );
      if (ok == true) await widget.services.deleteTag(value.tag.id);
    }
    await reload();
  }
}

class _RenameTagDialog extends StatefulWidget {
  const _RenameTagDialog({required this.current, required this.otherNames});

  final String current;
  final Set<String> otherNames;

  @override
  State<_RenameTagDialog> createState() => _RenameTagDialogState();
}

class _RenameTagDialogState extends State<_RenameTagDialog> {
  late final _controller = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = _controller.text.trim();
    final problem = name.isEmpty
        ? l10n.tagRenameNameRequired
        : widget.otherNames.contains(name)
        ? l10n.tagRenameNameTaken
        : null;
    final canRename = problem == null && name != widget.current;
    void submit() {
      if (canRename) Navigator.pop(context, name);
    }

    return NexAlertDialog(
      title: Text(l10n.renameTag),
      content: NexDialogBody(
        child: NexAutoDirection(
          controller: _controller,
          builder: (context, direction) => TextField(
            controller: _controller,
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: nexReadingMenu,
            autofocus: true,
            textDirection: direction,
            textAlign: TextAlign.start,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(errorText: problem),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: canRename ? submit : null,
          child: Text(l10n.rename),
        ),
      ],
    );
  }
}
