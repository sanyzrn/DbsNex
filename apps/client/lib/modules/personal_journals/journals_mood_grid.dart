import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'journal_model.dart';

/// The grid of one month: seven days a row, in the week the calendar being
/// read begins, every day a rounded mark coloured by the level it holds.
class JournalMoodGrid extends StatelessWidget {
  const JournalMoodGrid({
    super.key,
    required this.month,
    required this.marks,
    required this.levelOf,
    required this.accent,
    required this.today,
    this.onDay,
  });

  final NexModuleMonth month;
  final Map<String, JournalDayMarks> marks;
  final int? Function(JournalDayMarks marks) levelOf;
  final Color accent;
  final DateTime today;

  /// Opens a marked day's pages; null keeps the marks quiet.
  final ValueChanged<DateTime>? onDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final solar = NexModuleCalendar.solarOf(context);
    final persian = NexModuleStrings.persian(context);
    final firstWeekday = solar ? DateTime.saturday : DateTime.monday;
    final blanks = month.leadingBlanks(firstWeekday);
    final cells = <DateTime?>[
      for (var i = 0; i < blanks; i++) null,
      for (var day = 1; day <= month.days; day++) month.dayAt(day),
    ];
    final trailing = (7 - cells.length % 7) % 7;
    for (var i = 0; i < trailing; i++) {
      cells.add(null);
    }
    final weekdays = solar
        ? (persian
              ? const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج']
              : const ['S', 'S', 'M', 'T', 'W', 'T', 'F'])
        : (persian
              ? const ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی']
              : const ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
    return Column(
      key: ValueKey('journals-mood-grid-${month.year}-${month.month}'),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
          child: Row(
            children: [
              for (final (i, label) in weekdays.indexed)
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: i == 6 ? 0 : NexSpacing.xs,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (var row = 0; row < cells.length; row += 7)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
            child: Row(
              children: [
                for (var cell = row; cell < row + 7; cell++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: cell == row + 6 ? 0 : NexSpacing.xs,
                      ),
                      child: cells[cell] == null
                          ? const SizedBox(height: 44)
                          : JournalMoodCell(
                              day: cells[cell]!,
                              dayMarks: marks[notebookDateText(cells[cell]!)],
                              levelOf: levelOf,
                              accent: accent,
                              isToday:
                                  cells[cell]!.year == today.year &&
                                  cells[cell]!.month == today.month &&
                                  cells[cell]!.day == today.day,
                              onDay: onDay,
                            ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class JournalMoodCell extends StatelessWidget {
  const JournalMoodCell({
    super.key,
    required this.day,
    required this.dayMarks,
    required this.levelOf,
    required this.accent,
    required this.isToday,
    this.onDay,
  });

  final DateTime day;
  final JournalDayMarks? dayMarks;
  final int? Function(JournalDayMarks marks) levelOf;
  final Color accent;
  final bool isToday;
  final ValueChanged<DateTime>? onDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final solar = NexModuleCalendar.solarOf(context);
    final dayNumber = solar ? nexPersianDate(day).day : day.day;
    final level = dayMarks == null ? null : levelOf(dayMarks!);
    final colour = journalLevelColor(level, accent, scheme);
    final cell = Container(
      key: ValueKey('journals-day-${notebookDateText(day)}'),
      height: 44,
      decoration: BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(NexRadius.sm),
        border: isToday ? Border.all(color: scheme.outline) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            nexDigits('$dayNumber', persian: persian),
            style: theme.textTheme.labelSmall?.copyWith(
              color: level == 1 ? scheme.onErrorContainer : scheme.onSurface,
            ),
          ),
          if (dayMarks != null && level == null)
            Container(
              width: 4,
              height: 4,
              margin: const EdgeInsetsDirectional.only(top: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    if (dayMarks == null || onDay == null) return cell;
    return InkWell(
      borderRadius: BorderRadius.circular(NexRadius.sm),
      onTap: () => onDay!(day),
      child: cell,
    );
  }
}
