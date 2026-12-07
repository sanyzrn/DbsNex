import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart'
    show nexPersianMonthNames, nexPersianMonthNamesLatin;
import 'package:nex_ui/nex_ui.dart' show NexSpacing;

import '../platform/display_date.dart';
import '../widgets/nex_time_picker.dart';

/// Latin digits, whatever they were typed with. Persian and Arabic digits
/// read as the same numbers to the people who type them.
String _latinDigits(String text) =>
    text.replaceAllMapped(RegExp('[۰-۹٠-٩]'), (match) {
      final code = match[0]!.codeUnitAt(0);
      return (code - (code >= 0x6f0 ? 0x6f0 : 0x660)).toString();
    });

/// A day as a person typed it into a field, on either calendar: Latin,
/// Persian or Arabic digits; `/`, `-` or `.`; one- or two-digit month and
/// day. A year the civil window (1900–2100) can hold is that civil year; a
/// year it cannot is read on the Jalali calendar and converted, because the
/// two windows do not overlap — «۱۴۰۵/۰۹/۱۴» and «2026-12-05» are the same
/// day, whichever one a person wrote. Impossible dates (30 Esfand in a
/// common year, 30 February) are refused, never rolled into the next month.
DateTime? nexModuleTypedDay(Object? raw) {
  if (raw is! String) return null;
  final match = RegExp(r'^(\d{4})[/.\-](\d{1,2})[/.\-](\d{1,2})$')
      .firstMatch(_latinDigits(raw.trim()));
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  if (year >= 1900 && year <= 2100) {
    final civil = DateTime(year, month, day);
    if (civil.year == year && civil.month == month && civil.day == day) {
      return civil;
    }
  }
  try {
    final civil = nexGregorianDate(year, month, day);
    if (civil.year >= 1900 && civil.year <= 2100) return civil;
  } on RangeError {
    // An impossible Jalali day: refused below.
  }
  return null;
}

/// The app's time picker, for a module's own reminder rows.
Future<TimeOfDay?> nexPickModuleTime(
  BuildContext context, {
  required TimeOfDay initial,
}) => nexPickTime(context, initial: initial);

class NexModuleCalendar extends InheritedWidget {
  const NexModuleCalendar({
    super.key,
    required this.solar,
    required super.child,
  });
  final bool solar;
  static bool solarOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NexModuleCalendar>()?.solar ??
      (Localizations.localeOf(context).languageCode == 'fa');
  @override
  bool updateShouldNotify(NexModuleCalendar oldWidget) =>
      solar != oldWidget.solar;
}

Future<DateTime?> nexPickModuleDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) => nexPickDate(
  context,
  initial: initial,
  first: first,
  last: last,
  solar: NexModuleCalendar.solarOf(context),
);

String nexModuleDateLabel(BuildContext context, DateTime date) =>
    nexDisplayDate(
      date,
      solar: NexModuleCalendar.solarOf(context),
      persian: Localizations.localeOf(context).languageCode == 'fa',
    );

/// The day as the field itself shows it, on the calendar the app is set to:
/// «۱۴۰۵/۰۹/۱۴» for a Persian reader on the Solar Hijri calendar, the civil
/// `YYYY-MM-DD` (or `/`, per [hyphenated]) otherwise. The calendar a record
/// keeps never changes; this is only what a person reads and types.
String nexModuleEntryText(
  BuildContext context,
  DateTime day, {
  bool hyphenated = false,
}) {
  if (!NexModuleCalendar.solarOf(context)) {
    final separator = hyphenated ? '-' : '/';
    return '${day.year}$separator'
        '${nexPad2(day.month)}$separator${nexPad2(day.day)}';
  }
  final persian = Localizations.localeOf(context).languageCode == 'fa';
  final date = nexPersianDate(day);
  return nexDigits(
    '${date.year}/${nexPad2(date.month)}/${nexPad2(date.day)}',
    persian: persian,
  );
}

/// The field itself, on the calendar the app is set to.
///
/// In Jalali mode the field shows and accepts a Jalali day («۱۴۰۵/۰۹/۱۴»);
/// in civil mode the same field shows the civil day — the calendar setting
/// decides, never the interface language. Whatever a person types, pastes
/// or picks, both calendars read ([nexModuleTypedDay]), so nothing has to be
/// re-typed when the setting changes: the field re-renders the same day in
/// the other calendar the moment the setting flips. The readable line under
/// the field («۱۴ آذر ۱۴۰۵», «5 December 2026») says the day in words in
/// both modes, because a date a person has to work out is not a date they
/// can check.
///
/// While the field is focused the text stays exactly as typed — a rewrite
/// mid-word would steal the cursor. On blur, and whenever a value arrives
/// from somewhere other than the keyboard (a seed, the picker, a "today"
/// chip, a restored draft), the text settles into the calendar's own
/// spelling of the same day.
class NexModuleDateEntry extends StatefulWidget {
  const NexModuleDateEntry({
    super.key,
    required this.controller,
    required this.child,
    this.hyphenated = false,
    this.parseDay,
    this.onPicked,
  });
  final TextEditingController controller;
  final Widget child;
  final bool hyphenated;
  final DateTime? Function(String)? parseDay;
  final VoidCallback? onPicked;

  @override
  State<NexModuleDateEntry> createState() => _NexModuleDateEntryState();
}

class _NexModuleDateEntryState extends State<NexModuleDateEntry> {
  bool _focused = false;
  bool? _solar;
  bool _settleQueued = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_written);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_written);
    super.dispose();
  }

  @override
  void didUpdateWidget(NexModuleDateEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_written);
      widget.controller.addListener(_written);
      _scheduleSettle();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final solar = NexModuleCalendar.solarOf(context);
    // The setting flipped, or this is the first build: the same day reads
    // in the calendar now in force, whichever one it was written in.
    if (_solar != solar) {
      _solar = solar;
      _scheduleSettle();
    }
  }

  DateTime? _readDay(String text) =>
      nexModuleTypedDay(text) ?? widget.parseDay?.call(text);

  /// Rewrites the text into the calendar's own spelling of the same day.
  void _settle() {
    if (!mounted) return;
    final day = _readDay(widget.controller.text);
    if (day == null) return;
    final settled = nexModuleEntryText(
      context,
      day,
      hyphenated: widget.hyphenated,
    );
    if (settled != widget.controller.text) {
      widget.controller.value = widget.controller.value.copyWith(text: settled);
    }
  }

  /// A settle after this frame, never during a build: a seed settling on
  /// the first build, or a calendar flip mid-screen, would otherwise call
  /// a form's onChanged while that form is still building.
  void _scheduleSettle() {
    if (_settleQueued || !mounted) return;
    _settleQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _settleQueued = false;
      _settle();
    });
  }

  void _written() {
    // Typing keeps the text as typed; the calendar's spelling returns on
    // blur. Everything else — seeds, chips, restored drafts — settles now.
    if (!_focused) _scheduleSettle();
  }

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          // The focus of the field inside, so a blur is where the text
          // settles — without owning the field's own node.
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (focused) {
              _focused = focused;
              if (!focused) _scheduleSettle();
            },
            child: widget.child,
          ),
        ),
        // Beside the field, not under it: a calendar button on a row
        // of its own read as belonging to nothing, and cost every form 48dp.
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: NexSpacing.xs,
            top: 4,
          ),
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).datePickerHelpText,
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () async {
              final parsed = _readDay(widget.controller.text);
              final first = DateTime(1900), last = DateTime(2100, 12, 31);
              final candidate = parsed ?? DateTime.now();
              final picked = await nexPickModuleDate(
                context,
                initial: candidate.isBefore(first)
                    ? first
                    : candidate.isAfter(last)
                    ? last
                    : candidate,
                first: first,
                last: last,
              );
              if (picked == null || !context.mounted) return;
              widget.controller.text = nexModuleEntryText(
                context,
                picked,
                hyphenated: widget.hyphenated,
              );
              widget.onPicked?.call();
            },
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.controller,
          builder: (context, value, _) {
            final day = _readDay(value.text);
            if (day == null || day.year < 1900 || day.year > 2100) {
              return const SizedBox.shrink();
            }
            final solar = NexModuleCalendar.solarOf(context);
            return Padding(
              padding: const EdgeInsetsDirectional.only(
                start: NexSpacing.md,
                top: NexSpacing.xs,
              ),
              child: Text(
                nexReadableDate(
                  day,
                  solar: solar,
                  persian: Localizations.localeOf(context).languageCode == 'fa',
                ),
                key: ValueKey(
                  solar ? 'module-date-solar' : 'module-date-civil',
                ),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

const _gregorianMonthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _gregorianMonthsFa = [
  'ژانویه',
  'فوریه',
  'مارس',
  'آوریل',
  'مه',
  'ژوئن',
  'ژوئیه',
  'اوت',
  'سپتامبر',
  'اکتبر',
  'نوامبر',
  'دسامبر',
];

/// The name of month [month] (1–12) in the calendar [solar] picks, in the
/// reader's language — «Mehr» / «مهر», «October» / «اکتبر».
String nexModuleMonthName(
  BuildContext context, {
  required bool solar,
  required int month,
}) {
  final persian = Localizations.localeOf(context).languageCode == 'fa';
  final index = (month.clamp(1, 12)) - 1;
  return solar
      ? (persian ? nexPersianMonthNames : nexPersianMonthNamesLatin)[index]
      : (persian ? _gregorianMonthsFa : _gregorianMonthsEn)[index];
}

/// One month of the calendar a person reads — Jalali or Gregorian — laid
/// out for a grid. The days are real civil days: a Jalali month starts on
/// the Gregorian date the calendar says it does, and ends on the one before
/// the next, so a record keyed by Gregorian date lands in the right cell.
class NexModuleMonth {
  const NexModuleMonth(this.solar, this.year, this.month);

  /// The month [day] falls in, in the calendar [solar] picks.
  factory NexModuleMonth.of(DateTime day, {required bool solar}) {
    if (!solar) return NexModuleMonth(false, day.year, day.month);
    final p = nexPersianDate(day);
    return NexModuleMonth(true, p.year, p.month);
  }

  final bool solar;
  final int year;
  final int month;

  /// The first day of the month, as a local civil date.
  DateTime get first =>
      solar ? nexGregorianDate(year, month, 1) : DateTime(year, month);

  int get days => solar
      ? nexPersianMonthDays(year, month)
      : DateTime(year, month + 1, 0).day;

  /// The civil date of day number [day] (1-based) in this month.
  DateTime dayAt(int day) =>
      solar ? nexGregorianDate(year, month, day) : DateTime(year, month, day);

  /// This month moved by [by] months (negative for earlier).
  NexModuleMonth shift(int by) {
    final index = year * 12 + (month - 1) + by;
    return NexModuleMonth(solar, index ~/ 12, index % 12 + 1);
  }

  /// Empty cells before day 1 when weeks start on [firstWeekday] (Dart's
  /// numbering: Monday 1 … Sunday 7).
  int leadingBlanks(int firstWeekday) =>
      (first.weekday - firstWeekday.clamp(1, 7)) % 7;

  /// «Mehr 1405» / «October 2026», in the reader's language and digits.
  String title(BuildContext context) {
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final name = solar
        ? (persian ? nexPersianMonthNames : nexPersianMonthNamesLatin)[month -
              1]
        : (persian ? _gregorianMonthsFa : _gregorianMonthsEn)[month - 1];
    return nexDigits('$name $year', persian: persian);
  }

  @override
  bool operator ==(Object other) =>
      other is NexModuleMonth &&
      other.solar == solar &&
      other.year == year &&
      other.month == month;

  @override
  int get hashCode => Object.hash(solar, year, month);
}
