import 'dart:io';

import 'package:nex_core/nex_core.dart';

import '../platform/link_art.dart';
import '../platform/tile_previews.dart';

import 'package:flutter/material.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_services.dart';
import 'nex_banner.dart';
import 'nex_dialog.dart';

String folderRemoveLabel(BuildContext context) =>
    AppLocalizations.of(context).homeFolderRemove;

Future<String?> askHomeFolderName(BuildContext context, {String? initial}) =>
    nexShowDialog<String>(
      context: context,
      builder: (ctx) => NexNamePrompt(
        fieldKey: const ValueKey('folder-name'),
        saveKey: const ValueKey('folder-save'),
        initial: initial ?? '',
        // A legacy name must remain editable without truncating its suffix.
        maxLength: (initial?.characters.length ?? 0) > 32 ? null : 32,
        validate: (name) => name != initial && name.characters.length > 32
            ? nexDigits(
                '${name.characters.length} / 32',
                persian: Localizations.localeOf(ctx).languageCode == 'fa',
              )
            : null,
        title: initial == null
            ? AppLocalizations.of(ctx).homeFolderCreate
            : AppLocalizations.of(ctx).rename,
        label: AppLocalizations.of(ctx).homeFolderName,
        action: AppLocalizations.of(ctx).save,
      ),
    );

Future<FolderChange?> saveHomeFolder(
  BuildContext context,
  NexServices services,
  FolderChange change,
) async {
  try {
    final result = await services.changeFolder(change);
    if (result != null) {
      if (context.mounted &&
          result.action == FolderAction.revert &&
          result.selection.isNotEmpty) {
        final host = NexBannerHost.of(context);
        final l = AppLocalizations.of(context);
        final fa = l.localeName.startsWith('fa');
        final count = nexDigits('${result.selection.length}', persian: fa);
        final name = '\u2068${change.folder.name}\u2069';
        final remove = change.action == FolderAction.remove;
        host?.show(
          message: remove
              ? l.homeFolderRemoved(count, name)
              : l.homeFolderMoved(count, name),
          actionLabel: l.undo,
          onAction: () async {
            var skipped = result.selection.length;
            try {
              final undone = await services.changeFolder(result);
              if (undone != null) skipped = undone.skipped;
            } catch (_) {
              /* Keep the original result visible on failure. */
            }
            if (skipped > 0) {
              host.show(
                kind: NexBannerKind.failed,
                message: l.homeFolderSkipped(
                  nexDigits('$skipped', persian: fa),
                ),
              );
            }
          },
        );
      }
      return result;
    }
  } catch (_) {
    // A failed transaction leaves both the previous layout and selection intact.
  }
  if (context.mounted) {
    nexShowBanner(
      context,
      message: AppLocalizations.of(context).homeFolderFailed,
      kind: NexBannerKind.failed,
    );
  }
  return null;
}

// Capture the original memberships once, even if the overlay rebuilds
// while the keyboard opens or the timeline refreshes behind the menu.
Widget Function(ValueChanged<VoidCallback>) homeFolderSubmenu(
  BuildContext context,
  NexServices services,
  String id,
) {
  final index = services.homeFolders;
  final selection = index.selection([id]);
  return (dismiss) => _FolderPicker(
    index.folders,
    selection,
    false,
    onPick: (target) => dismiss(() async {
      if (!context.mounted) return;
      if (target.isEmpty) {
        await _create(context, services, selection);
      } else {
        await saveHomeFolder(
          context,
          services,
          FolderChange(
            FolderAction.assign,
            index.find(target)!,
            selection: selection,
          ),
        );
      }
    }),
  );
}

Future<bool> chooseHomeFolder(
  BuildContext context,
  NexServices services,
  List<String> ids, {
  bool multiple = false,
}) async {
  if (ids.isEmpty) return false;
  final index = services.homeFolders;
  final selection = index.selection(ids);
  final folders = index.folders;
  if (folders.isNotEmpty) {
    if (multiple) {
      final existing = await nexShowSheet<bool>(
        context: context,
        builder: (ctx) => SingleChildScrollView(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: Text(AppLocalizations.of(ctx).homeFolderCreate),
                onTap: () => Navigator.pop(ctx, false),
              ),
              ListTile(
                leading: const Icon(Icons.folder_open_outlined),
                title: Text(AppLocalizations.of(ctx).homeFolderExisting),
                onTap: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ),
      );
      if (existing == null || !context.mounted) return false;
      if (!existing) return _create(context, services, selection);
    }
    final target = await nexShowSheet<String>(
      context: context,
      builder: (_) => _FolderPicker(folders, selection, multiple),
    );
    if (!context.mounted || target == null) return false;
    if (target.isNotEmpty) {
      final folder = index.find(target)!;
      return await saveHomeFolder(
            context,
            services,
            FolderChange(FolderAction.assign, folder, selection: selection),
          ) !=
          null;
    }
  }
  return _create(context, services, selection);
}

Future<bool> _create(
  BuildContext context,
  NexServices services,
  Map<String, String?> selection,
) async {
  final name = await askHomeFolderName(context);
  if (!context.mounted || name == null) return false;
  return await saveHomeFolder(
        context,
        services,
        FolderChange(
          FolderAction.create,
          HomeFolder(newUuidV7(), name),
          selection: selection,
        ),
      ) !=
      null;
}

Future<bool> removeFromHomeFolder(
  BuildContext context,
  NexServices services,
  String id,
  Iterable<String> keys,
) async {
  final folder = services.homeFolders.find(id);
  if (folder == null || keys.isEmpty) return false;
  return await saveHomeFolder(
        context,
        services,
        FolderChange(
          FolderAction.remove,
          folder,
          selection: {for (final key in keys) key: id},
        ),
      ) !=
      null;
}

class _FolderPicker extends StatefulWidget {
  const _FolderPicker(
    this.folders,
    this.selection,
    this.multiple, {
    this.onPick,
  });
  final ValueChanged<String>? onPick;
  final List<HomeFolder> folders;
  final Map<String, String?> selection;
  final bool multiple;
  @override
  State<_FolderPicker> createState() => _FolderPickerState();
}

class _FolderPickerState extends State<_FolderPicker> {
  final query = TextEditingController();
  final counts = <String, int>{};
  final duplicate = <String, int>{};
  @override
  void initState() {
    super.initState();
    for (final id in widget.selection.values.whereType<String>()) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final names = <String, List<String>>{};
    for (final f in widget.folders) {
      (names[f.name.toLowerCase()] ??= []).add(f.id);
    }
    for (final ids in names.values.where((v) => v.length > 1)) {
      ids.sort();
      for (var i = 0; i < ids.length; i++) {
        duplicate[ids[i]] = i + 1;
      }
    }
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inline = widget.onPick != null;
    final pick = widget.onPick ?? (String id) => Navigator.pop(context, id);
    final filter = query.text.trim().toLowerCase();
    final matches = widget.folders
        .where((f) => f.name.toLowerCase().contains(filter))
        .toList();
    final create = !widget.multiple && filter.isEmpty;
    final fa = AppLocalizations.of(context).localeName.startsWith('fa');
    final picker = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!inline)
          Text(
            counts.isEmpty
                ? AppLocalizations.of(context).homeFolderAdd
                : AppLocalizations.of(context).homeFolderMove,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (widget.folders.length > 6)
          Padding(
            padding: EdgeInsets.all(inline ? NexSpacing.sm : NexSpacing.md),
            child: NexSearchField(
              dense: inline,
              controller: query,
              hintText: AppLocalizations.of(context).homeFolderFind,
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (matches.isEmpty && !create)
          Flexible(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(NexSpacing.md),
                child: Text(AppLocalizations.of(context).homeFolderNoMatch),
              ),
            ),
          )
        else
          Flexible(
            child: ListView.builder(
              primary: false,
              shrinkWrap: true,
              padding: const EdgeInsets.all(NexSpacing.sm),
              itemCount: matches.length + (create ? 1 : 0),
              itemBuilder: (_, i) {
                if (create && i == 0) {
                  return ListTile(
                    leading: const Icon(Icons.create_new_folder_outlined),
                    title: Text(AppLocalizations.of(context).homeFolderCreate),
                    onTap: () => pick(''),
                    shape: inline && matches.isNotEmpty
                        ? Border(
                            bottom: BorderSide(
                              color: Theme.of(context).dividerColor,
                            ),
                          )
                        : null,
                  );
                }
                final f = matches[create ? i - 1 : i], n = counts[f.id] ?? 0;
                final number = duplicate[f.id];
                final count = f.visible.length;
                final l = AppLocalizations.of(context);
                final label = count == 1
                    ? l.homeFolderItem
                    : l.homeFolderItems(nexDigits('$count', persian: fa));
                return ListTile(
                  key: ValueKey('pick-folder-${f.id}'),
                  enabled: n != widget.selection.length,
                  leading: inline
                      ? const Icon(Icons.folder_outlined)
                      : SizedBox.square(
                          dimension: 40,
                          child: f.cover == null
                              ? FolderMiniatures(f.preview)
                              : NexCardCoverFace(
                                  cover: f.cover!,
                                  radius: NexRadius.md,
                                ),
                        ),
                  title: Text(
                    f.name,
                    textDirection: nexDirectionOf(f.name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: inline
                      ? (number == null
                            ? null
                            : Text(nexDigits('#$number', persian: fa)))
                      : Text(
                          nexDigits(
                            number == null ? label : '#$number · $label',
                            persian: fa,
                          ),
                        ),
                  trailing: inline || n == 0
                      ? null
                      : Icon(
                          n == widget.selection.length
                              ? Icons.check_circle
                              : Icons.remove_circle_outline,
                        ),
                  onTap: () => pick(f.id),
                );
              },
            ),
          ),
      ],
    );
    if (!inline) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: picker,
      );
    }
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey('hold-folder-menu'),
      color: theme.colorScheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      borderRadius: nexDropdownRadius,
      elevation: context.nexVisualStyle.minimal ? 0 : nexMenuElevation,
      shadowColor: nexMenuShadow,
      clipBehavior: Clip.antiAlias,
      child: ListTileTheme.merge(
        contentPadding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
        minLeadingWidth: 20,
        horizontalTitleGap: NexSpacing.sm,
        minTileHeight: nexMinTapTarget,
        titleTextStyle: theme.textTheme.bodyMedium,
        child: picker,
      ),
    );
  }
}

class FolderMiniatures extends StatelessWidget {
  const FolderMiniatures(this.samples, {super.key});
  final List<FolderPreview> samples;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final columns = samples.length == 1 ? 1 : 2;
    Widget tile(int i) {
      final item = i < samples.length ? samples[i] : null;
      final icon = switch (item?.type) {
        NoteType.photo => Icons.photo_outlined,
        NoteType.file => Icons.description_outlined,
        NoteType.link => Icons.link,
        NoteType.video => Icons.play_arrow_rounded,
        NoteType.checklist => Icons.checklist,
        NoteType.voice => Icons.graphic_eq,
        _ => Icons.notes_rounded,
      };
      final frame = item?.type == NoteType.video && item?.media != null
          ? NexTilePreviews.knownFrame(item!.media!)?.bytes
          : null;
      final image = item?.type == NoteType.link
          ? NexLinkArt.instance.of(item!.id)?.icon
          : item?.type == NoteType.photo && item?.media != null
          ? File(item!.media!)
          : null;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.xs / 2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NexRadius.sm),
              color: scheme.surface.withValues(alpha: item == null ? .32 : 1),
            ),
            child: item == null
                ? null
                : item.emoji == null &&
                      image == null &&
                      frame == null &&
                      (item.type == NoteType.text ||
                          item.type == NoteType.link) &&
                      item.label.isNotEmpty
                ? LayoutBuilder(
                    builder: (context, bounds) {
                      final style = theme.textTheme.labelSmall;
                      final em = MediaQuery.textScalerOf(context)
                          .scale(style?.fontSize ?? 11);
                      if (bounds.maxWidth < em * 2.5 ||
                          bounds.maxHeight < em * 1.4) {
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Icon(icon, color: scheme.primary),
                        );
                      }
                      return Center(
                        child: Text(
                          item.label,
                          maxLines: bounds.maxHeight >= em * 2.8 ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                          textAlign: TextAlign.center,
                          textDirection: nexDirectionOf(item.label),
                        ),
                      );
                    },
                  )
                : Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: item.emoji != null
                          ? Text(item.emoji!)
                          : frame != null || image != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(NexRadius.sm),
                              child: Image(
                                image: ResizeImage.resizeIfNeeded(
                                  96,
                                  null,
                                  frame != null
                                      ? MemoryImage(frame)
                                      : FileImage(image!) as ImageProvider,
                                ),
                                fit: BoxFit.cover,
                                width: 64,
                                height: 64,
                                errorBuilder: (_, _, _) =>
                                    Icon(icon, color: scheme.primary),
                              ),
                            )
                          : Icon(icon, color: scheme.primary),
                    ),
                  ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: .62),
        borderRadius: BorderRadius.circular(NexRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.xs),
        child: samples.isEmpty
            ? Icon(Icons.folder_open_rounded, color: scheme.primary)
            : Column(
                children: [
                  for (final i in [0, if (samples.length > 2) 2])
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [tile(i), if (columns > 1) tile(i + 1)],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
