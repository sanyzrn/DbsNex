part of '../reminders.dart';

// Parse the full historical database beside the library open. Isolate.run
// transfers ownership of the result, so the UI only installs the locations.
Future<void>? _zones;

List<tz.Location> _readZones() {
  tz_data.initializeTimeZones();
  return tz.timeZoneDatabase.locations.values.toList();
}

Future<void> prepareReminderTimeZones() => _zones ??= _loadZones();

Future<void> _loadZones() async {
  try {
    final locations = await Isolate.run(_readZones, debugName: 'nex-timezones');
    tz.timeZoneDatabase.clear();
    locations.forEach(tz.timeZoneDatabase.add);
  } catch (_) {
    // An isolate may be unavailable under memory pressure. Keep the
    // original synchronous path and allow a later initialisation to retry.
    _zones = null;
  }
}

Future<void> _ensureTimeZones() async {
  final pending = _zones;
  if (pending != null) await pending;
  if (_zones == null) tz_data.initializeTimeZones();
  tz.setLocalLocation(tz.UTC);
}
