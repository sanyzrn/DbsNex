import 'dart:async';

/// The civil day an installments screen is showing facts for, kept current
/// while the screen stays open — across local midnight, and on a resume the
/// next morning — so due-today, overdue, in-grace and month figures follow
/// the day the person is actually in, without reopening the route.
///
/// Exactly one midnight timer is alive at any moment. It is armed once when
/// the screen opens and re-armed only from its own handler; a day that
/// turned on a resume never reschedules anything, and nothing ever polls.
/// [dispose] cancels the one timer, and the screen then keeps the last day
/// it had, like a pinned one always does.
class InstalmentDayClock {
  InstalmentDayClock({required this.onDayChanged, DateTime Function()? now})
    : _now = now ?? _localNow {
    _day = _civil(_now());
  }

  /// Runs once each time the civil day the screen is showing turns.
  final void Function() onDayChanged;

  final DateTime Function() _now;
  Timer? _midnight;
  late DateTime _day;

  /// The day the screen is currently showing. Its groups, status chips and
  /// month figures are all derived from this one day.
  DateTime get day => _day;

  static DateTime _localNow() => DateTime.now();

  static DateTime _civil(DateTime now) =>
      DateTime(now.year, now.month, now.day);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Arms the one midnight timer. Called once; the handler alone re-arms.
  void start() => _arm();

  void _arm() {
    _midnight?.cancel();
    final now = _now();
    // The next local midnight; a day the local calendar does not have is
    // normalised by the date constructor itself.
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _onMidnight);
  }

  void _onMidnight() {
    // Re-arm first, then turn: one timer stays alive whatever the refresh
    // does, and a firing that landed late — a device waking from sleep —
    // simply lands on the day it finds.
    _arm();
    _turnIfChanged();
  }

  /// Rereads the day — a resume. The armed midnight is left exactly as it
  /// was, so a date change by itself never reschedules it.
  void checkNow() => _turnIfChanged();

  void _turnIfChanged() {
    final next = _civil(_now());
    if (_sameDay(_day, next)) return;
    _day = next;
    onDayChanged();
  }

  /// Cancels the one timer.
  void dispose() {
    _midnight?.cancel();
    _midnight = null;
  }
}
