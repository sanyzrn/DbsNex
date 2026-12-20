import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'converter_date.dart';
import 'converter_strings.dart';
import 'converter_result.dart';
import 'converter_widgets.dart';

/// The Dates tab: a date in any of the three calendars, the other two ready
/// to read, and the two date sums people actually need — how many days
/// between two dates, and what day it is plus or minus a number of days.
class ConverterDatesView extends StatelessWidget {
  const ConverterDatesView({
    super.key,
    required this.calendar,
    required this.controller,
    required this.errorText,
    required this.onCalendar,
    required this.onChanged,
    required this.onToday,
    required this.onPick,
    required this.onDaysBetween,
    required this.onAddDays,
  });

  final ConverterCalendar calendar;
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<ConverterCalendar> onCalendar;
  final ValueChanged<String> onChanged;
  final VoidCallback onToday;
  final Future<void> Function() onPick;
  final VoidCallback onDaysBetween;
  final VoidCallback onAddDays;

  @override
  Widget build(BuildContext context) {
    final strings = converterStrings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings(context, 'dateInCalendar'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              key: const ValueKey('converter-today'),
              onPressed: onToday,
              style: TextButton.styleFrom(
                foregroundColor: converterInk(context),
              ),
              icon: const Icon(Icons.today_outlined, size: 18),
              label: Text(strings(context, 'today')),
            ),
          ],
        ),
        ConverterGroup(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final value in ConverterCalendar.values)
                    Expanded(
                      child: ConverterChoice(
                        selected: value == calendar,
                        label: strings(context, switch (value) {
                          ConverterCalendar.solar => 'calSolarShort',
                          ConverterCalendar.gregorian => 'calGregorianShort',
                          ConverterCalendar.lunar => 'calLunarShort',
                        }),
                        onTap: () => onCalendar(value),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ConverterDateField(
          fieldKey: const ValueKey('converter-date'),
          controller: controller,
          onChanged: onChanged,
          onPick: onPick,
          errorText: errorText,
        ),
        const SizedBox(height: NexSpacing.md),
        ConverterGroup(
          child: Column(
            children: [
              ListTile(
                key: const ValueKey('converter-days-between'),
                onTap: onDaysBetween,
                leading: Icon(
                  Icons.date_range_outlined,
                  color: converterInk(context),
                ),
                title: Text(strings(context, 'daysBetween')),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
              const ConverterDivider(),
              ListTile(
                key: const ValueKey('converter-add-days'),
                onTap: onAddDays,
                leading: Icon(
                  Icons.event_repeat_outlined,
                  color: converterInk(context),
                ),
                title: Text(strings(context, 'addDays')),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
