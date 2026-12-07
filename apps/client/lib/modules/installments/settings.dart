import 'package:nex_client/modules/module_api.dart';

import 'irr_unit.dart';

/// One provider a person has added themselves: a stable [id] and the [name]
/// they gave it. The id never changes; a record that used this provider
/// keeps its own copy of the name, so renaming or removing the entry here
/// never rewrites a saved record.
class InstalmentCustomProvider {
  const InstalmentCustomProvider({required this.id, required this.name});

  final String id, name;

  @override
  bool operator ==(Object other) =>
      other is InstalmentCustomProvider && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  Map<String, Object?> toJson() => {'id': id, 'name': name};

  /// Reads one entry defensively: anything that is not a non-empty id and a
  /// non-empty name of at most 40 characters is dropped, never an error on a
  /// screen.
  static InstalmentCustomProvider? fromBody(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || name is! String) return null;
    final trimmed = name.trim();
    if (id.isEmpty || trimmed.isEmpty || trimmed.length > 40) return null;
    return InstalmentCustomProvider(id: id, name: trimmed);
  }
}

/// The module's own small preferences, kept as one record so they travel in
/// backups with everything else and need no platform preference the module
/// kit keeps out.
///
/// Today it holds two choices: how a new entry says its money (toman or
/// rial — saved amounts always stay in whole rials), and the providers a
/// person has added for quick entry. It is read defensively: a missing or
/// malformed record means the default, never an error on a screen.
class InstalmentSettings {
  const InstalmentSettings({
    this.irrUnit = IrrUnit.toman,
    this.providers = const [],
  });

  static const kind = 'settings';
  static const id = 'settings';

  final IrrUnit irrUnit;
  final List<InstalmentCustomProvider> providers;

  @override
  bool operator ==(Object other) =>
      other is InstalmentSettings &&
      other.irrUnit == irrUnit &&
      _sameProviders(other.providers);

  @override
  int get hashCode => Object.hashAll([irrUnit, ...providers]);

  bool _sameProviders(List<InstalmentCustomProvider> other) {
    if (other.length != providers.length) return false;
    for (final (index, provider) in providers.indexed) {
      if (other[index] != provider) return false;
    }
    return true;
  }

  InstalmentSettings withUnit(IrrUnit unit) =>
      InstalmentSettings(irrUnit: unit, providers: providers);

  InstalmentSettings withProviders(List<InstalmentCustomProvider> next) =>
      InstalmentSettings(irrUnit: irrUnit, providers: next);

  Map<String, Object?> toJson() => {
    'v': 1,
    'irrUnit': irrUnit.key,
    'providers': [for (final provider in providers) provider.toJson()],
  };
}

/// Reads the saved choices; toman and no extra providers until the person
/// says otherwise, because that is what a fresh installation gives.
Future<InstalmentSettings> readInstalmentSettings(NexModuleStore store) async {
  try {
    final body = await store.get(
      InstalmentSettings.kind,
      InstalmentSettings.id,
    );
    if (body == null) return const InstalmentSettings();
    return InstalmentSettings(
      irrUnit: IrrUnit.fromKey(body['irrUnit']),
      providers: [
        // A null-aware element drops a malformed entry without stopping the
        // rest of the list.
        for (final raw in body['providers'] as List<Object?>? ?? const [])
          ?InstalmentCustomProvider.fromBody(raw),
      ],
    );
  } catch (_) {
    // A settings record that cannot be read must not stop the list from
    // opening; the default is the same one a new installation has.
    return const InstalmentSettings();
  }
}

/// Saves the choices, keeping any field a later version added.
Future<void> saveInstalmentSettings(
  NexModuleStore store,
  InstalmentSettings settings,
) async {
  final old =
      await store.get(InstalmentSettings.kind, InstalmentSettings.id) ??
      const <String, Object?>{};
  await store.put(InstalmentSettings.kind, InstalmentSettings.id, {
    ...old,
    ...settings.toJson(),
  });
}

/// Whether any purchase or statement was saved with the managed provider
/// [providerId]. A provider with history is disabled in Settings instead of
/// removed, so what its records say about themselves never changes.
Future<bool> instalmentProviderInUse(
  NexModuleStore store,
  String providerId,
) async {
  for (final kind in const ['purchase', 'statement']) {
    for (final record in await store.list(kind)) {
      if (record.body['providerId'] == providerId) return true;
    }
  }
  return false;
}
