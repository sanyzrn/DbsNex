part of '../nex_preferences.dart';

/// Launcher work is not app startup. Read exactly the current settings and
/// selected provider's key, without migrations, sync credentials or writes.
abstract final class NexWidgetRecapPreferences {
  static Future<NexPreferences> load() async {
    final store = await SharedPreferences.getInstance();
    await store.reload();
    final prefs = NexPreferences._(
      store,
      const FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: false)),
    );
    final selected = prefs.aiProvider.provider;
    if (prefs.aiEnabled &&
        prefs.showDaySummary &&
        prefs.briefStyle.usesModel &&
        !(prefs.appLockEnabled && prefs.appLockClosed) &&
        selected != AiProvider.none) {
      final key = await prefs._secureStorage.read(
        key: 'ai.key.${selected.wireName}',
      );
      if (key != null) prefs._secureApiKeys[selected.wireName] = key;
    }
    return prefs;
  }
}
