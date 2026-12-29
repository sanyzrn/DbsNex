import 'package:nex_core/nex_core.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/display_date.dart' show nexCalendarMonthName;

/// The same date partition for visible rows and for revealing a single note.
/// Month keys are independent of language and never shared by two calendars.
class NexTimelineDateGroups {
  NexTimelineDateGroups(DateTime now, this._l10n, {required this.solar})
    : _today = _civil(now.toLocal()),
      _persian = _l10n.localeName.startsWith('fa');

  final AppLocalizations _l10n;
  final bool solar;
  final bool _persian;
  final DateTime _today;
  final _olderDays = <DateTime, (String, String)>{};
  final _monthLabels = <String, String>{};
  late final _currentYear = _monthOf(_today).year;

  // Use UTC for civil date arithmetic so days separated by a DST transition
  // are still exactly one day apart. Conversion from a timestamp is local.
  static DateTime _civil(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  static int civilDayAge(DateTime at, DateTime now) =>
      _civil(now.toLocal()).difference(_civil(at.toLocal())).inDays;

  (String, String) bucketFor(Note note) =>
      bucketAt(note.updatedAt, pinned: note.pinnedAt != null);

  (String, String) bucketAt(DateTime at, {required bool pinned}) {
    if (pinned) return ('pinned', _l10n.timelineGroupPinned);

    // Use the timestamp that the timeline is already ordered by.
    final day = _civil(at.toLocal());
    final age = _today.difference(day).inDays;
    if (age <= 0) return ('today', _l10n.timelineGroupToday);
    if (age == 1) return ('yesterday', _l10n.timelineGroupYesterday);
    if (age < 7) return ('week', _l10n.timelineGroupRecentDays);
    return _olderDays.putIfAbsent(day, () {
      final date = _monthOf(day);
      final calendar = date.solar ? 'jalali' : 'gregorian';
      final key = 'date:$calendar:${date.year}:${date.month}';
      final label = _monthLabels.putIfAbsent(key, () {
        final month = nexCalendarMonthName(
          date.month,
          solar: date.solar,
          persian: _persian,
        );
        if (date.solar == solar && date.year == _currentYear) return month;
        return '$month ${nexDigits('${date.year}', persian: _persian)}';
      });
      return (key, label);
    });
  }

  ({bool solar, int year, int month}) _monthOf(DateTime day) {
    if (solar) {
      try {
        final p = nexPersianDate(day);
        return (solar: true, year: p.year, month: p.month);
      } on RangeError {
        // Imported dates outside the supported Jalali range stay reachable.
      }
    }
    return (solar: false, year: day.year, month: day.month);
  }
}
