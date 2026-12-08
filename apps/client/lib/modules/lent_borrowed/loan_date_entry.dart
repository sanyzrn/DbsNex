import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'loan_dates.dart';
import 'loan_model.dart';
import 'number_input.dart';

/// Absolute date entry, on the calendar the app is set to. The field holds
/// the day in that calendar — Jalali `1405/09/14` for a Persian reader on
/// the solar calendar, `yyyy/MM/dd` civil otherwise — the shared calendar
/// button beside it lets a person pick a day, and storage keeps the local
/// civil `YYYY-MM-DD` key.
///
/// Typed entry accepts `/`, `-` or `.` separators, one- or two-digit month
/// and day, and Latin, Persian or Arabic digits, on either calendar. A
/// year the civil window (1900–2100) can hold is the civil year; a year it
/// cannot is read on the Jalali calendar and converted, so a Persian year
/// such as 1405 is never silently stored as the civil year 1405 — it
/// becomes the civil day it is. Impossible dates are refused, never
/// normalized to a different day.
String? parseDateEntry(String raw) {
  final match = RegExp(r'^(\d{4})[/.\-](\d{1,2})[/.\-](\d{1,2})$')
      .firstMatch(normalizeNumber(raw.trim()));
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (year >= 1900 && year <= 2100) {
    final date = DateTime.utc(year, month, day);
    if (date.year == year && date.month == month && date.day == day) {
      return civilDateKey(date);
    }
  }
  final converted = nexModuleTypedDay(raw);
  return converted == null ? null : civilDateKey(converted);
}

/// The civil key as the field shows it, `yyyy/MM/dd`.
String dateEntryText(String key) => key.replaceAll('-', '/');

/// The civil key as the shared module-date label — Jalali with Persian
/// digits for a solar-calendar reader, the civil date otherwise. Built as a
/// local date: a UTC midnight would read as the day before on a device
/// west of Greenwich.
String loanDateLabel(BuildContext context, String key) {
  final date = parseCivilDate(key);
  if (date == null) return key;
  return nexModuleDateLabel(context, DateTime(date.year, date.month, date.day));
}
