import 'dart:convert';
import 'dart:math';

import '../../app_version.dart';
import 'nex_tips.dart';

/// What the home screen remembers about its tips: which were shown and when,
/// which is up now, and how the last few were received.
class NexTipState {
  const NexTipState({
    this.firstSeenAt,
    this.shown = const {},
    this.current,
    this.currentSince,
    this.closedAt,
    this.ignored = 0,
  });

  /// When the home screen first looked for a tip on this install.
  final DateTime? firstSeenAt;

  /// Every tip that has been up, with when it last was.
  final Map<String, DateTime> shown;

  /// The tip on screen now, and since when.
  final String? current;
  final DateTime? currentSince;

  /// When the last tip was closed or expired.
  final DateTime? closedAt;

  /// Tips closed in a row without their button being used. Each one makes
  /// the next wait longer: the schedule listens to someone who keeps
  /// closing them.
  final int ignored;

  NexTipState copyWith({
    DateTime? firstSeenAt,
    Map<String, DateTime>? shown,
    String? current,
    DateTime? currentSince,
    bool clearCurrent = false,
    DateTime? closedAt,
    int? ignored,
  }) => NexTipState(
    firstSeenAt: firstSeenAt ?? this.firstSeenAt,
    shown: shown ?? this.shown,
    current: clearCurrent ? null : (current ?? this.current),
    currentSince: clearCurrent ? null : (currentSince ?? this.currentSince),
    closedAt: closedAt ?? this.closedAt,
    ignored: ignored ?? this.ignored,
  );

  String toJson() => jsonEncode({
    if (firstSeenAt case final at?) 'first': at.toUtc().toIso8601String(),
    'shown': {
      for (final MapEntry(:key, :value) in shown.entries)
        key: value.toUtc().toIso8601String(),
    },
    'current': ?current,
    if (currentSince case final at?) 'since': at.toUtc().toIso8601String(),
    if (closedAt case final at?) 'closed': at.toUtc().toIso8601String(),
    'ignored': ignored,
  });

  /// Anything unreadable starts the tips over rather than failing the home
  /// screen.
  static NexTipState parse(String? json) {
    if (json == null) return const NexTipState();
    try {
      final raw = jsonDecode(json);
      if (raw is! Map) return const NexTipState();
      DateTime? at(Object? value) =>
          value is String ? DateTime.tryParse(value)?.toLocal() : null;
      final shown = <String, DateTime>{};
      if (raw['shown'] case final Map<Object?, Object?> map) {
        for (final MapEntry(:key, :value) in map.entries) {
          if (key is String) {
            if (at(value) case final last?) shown[key] = last;
          }
        }
      }
      return NexTipState(
        firstSeenAt: at(raw['first']),
        shown: shown,
        current: raw['current'] is String ? raw['current'] as String : null,
        currentSince: at(raw['since']),
        closedAt: at(raw['closed']),
        ignored: raw['ignored'] is int ? raw['ignored'] as int : 0,
      );
    } catch (_) {
      return const NexTipState();
    }
  }
}

/// When a tip appears, and which (2.8.4). Pure: the same state, notes and
/// moment give the same answer, so every rule below is tested as written.
///
/// - **A quiet start.** Nothing in the first day, or before there are three
///   notes: first the app, then the tips.
/// - **One at a time, and not for long.** A tip stays until it is closed or
///   its button used, or for a day and a half, whichever comes first.
/// - **A rest between tips** of [rest]; each tip closed in a row without its
///   button being used adds a day, up to four extra days.
/// - **Writing brings one sooner.** When there is no dismissal streak,
///   [notesForEarly] notes created since the last tip can shorten the rest
///   to [earliest].
/// - **Not at night.** No new tip between 22:00 and 07:00; one already up
///   stays.
/// - **Which one** is picked among those that fit, with tips introduced
///   in this version three times as likely.
/// - **Each once.** A tip is shown once; [again] after it was last up, it
///   may come back.
abstract final class NexTipSchedule {
  static const rest = Duration(hours: 20);
  static const earliest = Duration(hours: 3);
  static const notesForEarly = 5;
  static const stayUp = Duration(hours: 36);
  static const again = Duration(days: 120);
  static const quietStart = Duration(hours: 24);
  static const notesToStart = 3;

  /// The tip to show now, its state, and the next time to recheck.
  static (NexTip?, NexTipState, DateTime?) pick({
    required List<NexTip> tips,
    required NexTipState state,
    required NexTipContext context,
    required DateTime now,
  }) {
    var next = state.firstSeenAt == null
        ? state.copyWith(firstSeenAt: now)
        : state;
    final first = next.firstSeenAt!;

    if (next.current case final id?) {
      final tip = tips.where((t) => t.id == id).firstOrNull;
      final since = next.currentSince ?? next.shown[id] ?? first;
      final expiresAt = since.add(stayUp);
      if (tip != null && tip.fits(context) && now.isBefore(expiresAt)) {
        return (tip, next, expiresAt);
      }
      // Count time spent away toward the rest if the tip expired there.
      next = next.copyWith(
        clearCurrent: true,
        closedAt: expiresAt.isBefore(now) ? expiresAt : now,
      );
    }

    if (context.notes.length < notesToStart) return (null, next, null);
    var readyAt = first.add(quietStart);
    if (next.closedAt case final closed?) {
      var restEnds = closed.add(rest + Duration(days: min(next.ignored, 4)));
      if (next.ignored == 0 && now.isBefore(restEnds)) {
        final newNotes = context.notes.where(
          (note) =>
              note.createdAt.isAfter(closed) && !note.createdAt.isAfter(now),
        );
        if (newNotes.take(notesForEarly).length == notesForEarly) {
          restEnds = closed.add(earliest);
        }
      }
      if (restEnds.isAfter(readyAt)) readyAt = restEnds;
    }
    final nextDaytime = _daytimeAt(readyAt.isAfter(now) ? readyAt : now);
    if (nextDaytime.isAfter(now)) return (null, next, nextDaytime);

    final candidates = <NexTip>[];
    DateTime? nextRepeat;
    for (final tip in tips) {
      if (!tip.fits(context)) continue;
      final repeatAt = next.shown[tip.id]?.add(again);
      if (repeatAt == null || !now.isBefore(repeatAt)) {
        candidates.add(tip);
      } else if (nextRepeat == null || repeatAt.isBefore(nextRepeat)) {
        nextRepeat = repeatAt;
      }
    }
    if (candidates.isEmpty) {
      return (null, next, nextRepeat == null ? null : _daytimeAt(nextRepeat));
    }

    // Keep the choice stable until the scheduling inputs change.
    final day = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(2024)).inDays;
    final random = Random(day * 31 + next.shown.length);
    final weights = [
      for (final tip in candidates) tip.introducedIn == nexAppVersion ? 3 : 1,
    ];
    var roll = random.nextInt(weights.fold(0, (a, b) => a + b));
    var chosen = candidates.first;
    for (var i = 0; i < candidates.length; i++) {
      roll -= weights[i];
      if (roll < 0) {
        chosen = candidates[i];
        break;
      }
    }
    return (
      chosen,
      next.copyWith(
        current: chosen.id,
        currentSince: now,
        shown: {...next.shown, chosen.id: now},
      ),
      now.add(stayUp),
    );
  }

  static DateTime _daytimeAt(DateTime at) {
    if (at.hour < 7) return DateTime(at.year, at.month, at.day, 7);
    if (at.hour >= 22) return DateTime(at.year, at.month, at.day + 1, 7);
    return at;
  }

  /// The tip was closed — with its button ([acted]) or without.
  static NexTipState closed(
    NexTipState state, {
    required DateTime now,
    bool acted = false,
  }) => state.copyWith(
    clearCurrent: true,
    closedAt: now,
    ignored: acted ? 0 : state.ignored + 1,
  );
}
