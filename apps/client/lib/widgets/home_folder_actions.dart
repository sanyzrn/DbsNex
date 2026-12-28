import 'package:flutter/material.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_services.dart';
import 'feature_label.dart';
import 'nex_banner.dart';
import 'nex_dialog.dart';

String folderRemoveLabel(BuildContext context) =>
    nexLabel(context, 'Remove from folder', 'خروج از پوشه');

Future<String?> askHomeFolderName(BuildContext context, {String? initial}) =>
    nexShowDialog<String>(
      context: context,
      builder: (ctx) => NexNamePrompt(
        fieldKey: const ValueKey('folder-name'),
        saveKey: const ValueKey('folder-save'),
        initial: initial ?? '',
        maxLength: 60,
        title: initial == null
            ? nexLabel(ctx, 'Create new folder', 'ساخت پوشهٔ جدید')
            : AppLocalizations.of(ctx).rename,
        label: nexLabel(ctx, 'Folder name', 'نام پوشه'),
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
    if (result != null) return result;
  } catch (_) {
    // A failed transaction leaves both the previous layout and selection intact.
  }
  if (context.mounted) {
    nexShowBanner(
      context,
      message: nexLabel(
        context,
        'Could not update the folder. Check the selection and try again.',
        'پوشه تغییر نکرد. انتخاب را بررسی و دوباره تلاش کنید.',
      ),
      kind: NexBannerKind.failed,
    );
  }
  return null;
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
                title: Text(
                  nexLabel(ctx, 'Create new folder', 'ساخت پوشهٔ جدید'),
                ),
                onTap: () => Navigator.pop(ctx, false),
              ),
              ListTile(
                leading: const Icon(Icons.folder_open_outlined),
                title: Text(
                  nexLabel(
                    ctx,
                    'Add to existing folder',
                    'افزودن به پوشهٔ موجود',
                  ),
                ),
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
      builder: (ctx) {
        final counts = <String, int>{};
        for (final f in selection.values.whereType<String>()) {
          counts[f] = (counts[f] ?? 0) + 1;
        }
        return ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.all(NexSpacing.md),
          itemCount: folders.length + (multiple ? 0 : 1),
          itemBuilder: (_, i) {
            if (!multiple && i == 0) {
              return ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: Text(
                  nexLabel(ctx, 'Create new folder', 'ساخت پوشهٔ جدید'),
                ),
                onTap: () => Navigator.pop(ctx, ''),
              );
            }
            final folder = folders[multiple ? i : i - 1];
            final n = counts[folder.id] ?? 0;
            return ListTile(
              key: ValueKey('pick-folder-${folder.id}'),
              enabled: n != selection.length,
              leading: const Icon(Icons.folder_outlined),
              title: Text(
                folder.name,
                textDirection: nexDirectionOf(folder.name),
              ),
              trailing: n == 0
                  ? null
                  : Icon(
                      n == selection.length
                          ? Icons.check_circle
                          : Icons.remove_circle_outline,
                    ),
              onTap: () => Navigator.pop(ctx, folder.id),
            );
          },
        );
      },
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
