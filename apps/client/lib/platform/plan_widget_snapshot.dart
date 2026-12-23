import 'dart:convert';
import 'dart:io';

import 'package:nex_core/nex_core.dart';

import '../widgets/plan_calendar_model.dart';
import 'display_date.dart' show nexReadableDate;
import 'nex_services.dart';

/// A rolling projection from Plan for the Android launcher. The provider
/// selects today and its next three rows without starting Flutter or opening
/// the database, including when Android wakes it after midnight.
abstract final class PlanWidgetSnapshot {
  static const fileName = 'nex_plan_widget.json';
  static const version = 1;
  static const days = 32;

  static DateTime day(DateTime date, [int offset = 0]) =>
      DateTime(date.year, date.month, date.day + offset);

  static Future<PlanCalendarData> load(
    NexServices services, {
    required DateTime from,
    required DateTime until,
  }) async {
    // The same core reads as Plan, excluding vault and module records.
    final (commitments, scheduled, notes) = await (
      services.commitments(),
      services.scheduledNotes(),
      services.planNotes(from, until),
    ).wait;
    final preferences = services.preferences;
    return PlanCalendarData(
      commitments: commitments,
      scheduledNotes: scheduled,
      reminderNotes: notes,
      archiveReturns: notes,
      dailyNudgeEnabled: preferences.dailyNudge,
      dailyNudgeMinutes: preferences.dailyNudgeMinutes,
    );
  }

  static Map<String, Object?> build(
    PlanCalendarData data, {
    required DateTime now,
    required bool showTitles,
    required bool solar,
  }) {
    final from = day(now);
    final to = day(from, days - 1);
    final entries = buildPlanCalendarEntries(
      data,
      from: from,
      to: to,
      now: now,
    );
    return {
      'version': version,
      'days': {
        for (var offset = 0; offset < days; offset++)
          nexDayKey(day(from, offset)): _day(
            day(from, offset),
            entries[day(from, offset)] ?? const [],
            showTitles: showTitles,
            solar: solar,
          ),
      },
    };
  }

  static Map<String, Object?> _day(
    DateTime date,
    List<PlanAgendaEntry> entries, {
    required bool showTitles,
    required bool solar,
  }) => {
    'start': date.millisecondsSinceEpoch,
    'end': day(date, 1).millisecondsSinceEpoch,
    'en': nexReadableDate(date, solar: solar, persian: false),
    'fa': nexReadableDate(date, solar: solar, persian: true),
    'rows': [
      for (final entry in entries)
        if (!entry.isDone && entry.loanDue == null)
          {
            'id': entry.id,
            'at': entry.at.millisecondsSinceEpoch,
            'type': entry.isAdvanceAlert ? 'advance' : entry.kind.name,
            if (showTitles && entry.title.isNotEmpty)
              'title': String.fromCharCodes(entry.title.runes.take(96)),
          },
    ],
  };

  static Future<void> publish(
    File file,
    Map<String, Object?> snapshot, {
    bool Function()? cancelled,
  }) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(snapshot), flush: true);
    if (cancelled?.call() == true) {
      if (temp.existsSync()) temp.deleteSync();
      return;
    }
    temp.renameSync(file.path);
  }

  static Map<String, Object?> unavailable({required bool locked}) => {
    'version': version,
    'locked': locked,
  };
}
