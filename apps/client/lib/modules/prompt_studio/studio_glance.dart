import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';
import 'studio_strings.dart';

/// The pinned tile and quick view of Prompt Studio.
Future<ModuleGlance?> studioGlance(
  NexModuleStore store,
  AppLocalizations l10n,
  DateTime now,
) async {
  String t(String key, [Map<String, Object?> args = const {}]) =>
      studioStrings.text(l10n, key, args);
  final entries = (await store.list('entry'))
      .map(PromptEntry.fromRecord)
      .where((e) => e.valid)
      .toList();
  final prompts = entries.where((e) => !e.block).toList();
  if (prompts.isEmpty) return ModuleGlance(headline: t('glanceEmpty'));
  final favorites = prompts.where((e) => e.favorite).toList();
  final mostUsed = prompts.where((entry) => entry.uses > 0).toList()
    ..sort((a, b) {
      final byUses = b.uses.compareTo(a.uses);
      if (byUses != 0) return byUses;
      final byRecency = (b.lastUsedAt?.millisecondsSinceEpoch ?? 0).compareTo(
        a.lastUsedAt?.millisecondsSinceEpoch ?? 0,
      );
      return byRecency == 0 ? a.id.compareTo(b.id) : byRecency;
    });
  final quickPrompts = mostUsed.isNotEmpty
      ? mostUsed
      : (favorites.isEmpty ? prompts : favorites);
  return ModuleGlance(
    headline: t('glancePrompts', {'n': prompts.length}),
    detail: favorites.isEmpty
        ? null
        : t('glanceFavorites', {'n': favorites.length}),
    facts: [
      for (final e in quickPrompts.take(6))
        ModuleGlanceFact(
          e.title,
          e.category.isEmpty ? '' : e.category,
          strong: e.favorite,
        ),
    ],
  );
}
