// Persian New Year calculation adapted from jalaali-js v1.2.8 (MIT).
// https://github.com/jalaali/jalaali-js/tree/v1.2.8
// Copyright (c) 2020 Behrang Norouzinia.
// See third_party/jalaali-js-LICENSE.txt.

import 'dart:typed_data';

/// At least two digits; values wider than two digits remain intact.
String nexPad2(int value) => value.toString().padLeft(2, '0');

String nexDigits(String text, {required bool persian}) {
  if (!persian || text.isEmpty) return text;
  Uint16List? out;
  final length = text.length;
  for (var i = 0; i < length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit >= 0x30 && unit <= 0x39) {
      out ??= Uint16List.fromList(text.codeUnits);
      out[i] = unit + 0x06C0;
    }
  }
  return out == null ? text : String.fromCharCodes(out);
}

({int year, int month, int day}) nexPersianDate(DateTime value) {
  final date = DateTime.utc(value.year, value.month, value.day);
  var year = value.year - 621;
  var start = DateTime.utc(year + 621, 3, _marchDay(year));
  if (date.isBefore(start)) {
    year--;
    start = DateTime.utc(year + 621, 3, _marchDay(year));
  }
  final days = date.difference(start).inDays;
  return days < 186
      ? (year: year, month: 1 + days ~/ 31, day: 1 + days % 31)
      : (year: year, month: 7 + (days - 186) ~/ 30, day: 1 + (days - 186) % 30);
}

final _marchDayCache = <int, int>{};

int _marchDay(int year) {
  final cached = _marchDayCache[year];
  if (cached != null) return cached;
  const breaks = [
    -61,
    9,
    38,
    199,
    426,
    686,
    756,
    818,
    1111,
    1181,
    1210,
    1635,
    2060,
    2097,
    2192,
    2262,
    2324,
    2394,
    2456,
    3178,
  ];
  if (year < breaks.first || year >= breaks.last) {
    throw RangeError('Persian calendar year');
  }
  var previous = breaks.first;
  var leap = -14;
  var jump = 0;
  for (final next in breaks.skip(1)) {
    jump = next - previous;
    if (year < next) break;
    leap += (jump ~/ 33) * 8 + (jump % 33) ~/ 4;
    previous = next;
  }
  final n = year - previous;
  leap += (n ~/ 33) * 8 + ((n % 33) + 3) ~/ 4;
  if (jump % 33 == 4 && jump - n == 4) leap++;
  final gregorian = year + 621;
  final gregorianLeap =
      gregorian ~/ 4 - (((gregorian ~/ 100) + 1) * 3) ~/ 4 - 150;
  final day = 20 + leap - gregorianLeap;
  if (_marchDayCache.length > 128) _marchDayCache.clear();
  _marchDayCache[year] = day;
  return day;
}

String nexDisplayDate(
  DateTime value, {
  bool solar = false,
  bool persian = false,
  bool time = false,
  bool seconds = false,
}) {
  final local = value.toLocal();
  final date = solar && local.year >= 561 && local.year <= 3797
      ? nexPersianDate(local)
      : (year: local.year, month: local.month, day: local.day);
  String two(int v) => v.toString().padLeft(2, '0');
  final text =
      '${date.year}/${two(date.month)}/${two(date.day)}'
      '${time ? '  ${two(local.hour)}:${two(local.minute)}${seconds ? ':${two(local.second)}' : ''}' : ''}';
  return nexDigits(text, persian: persian);
}

/// Converts a validated Solar Hijri date to the local civil date used by storage.
DateTime nexGregorianDate(int year, int month, int day) {
  if (month < 1 ||
      month > 12 ||
      day < 1 ||
      day > nexPersianMonthDays(year, month)) {
    throw RangeError('Invalid Persian date');
  }
  final offset = month <= 6 ? (month - 1) * 31 : 186 + (month - 7) * 30;
  final utc = DateTime.utc(
    year + 621,
    3,
    _marchDay(year),
  ).add(Duration(days: offset + day - 1));
  return DateTime(utc.year, utc.month, utc.day);
}

int nexPersianMonthDays(int year, int month) {
  if (month < 1 || month > 12) throw RangeError('Persian month');
  if (month <= 6) return 31;
  if (month <= 11) return 30;
  final days = DateTime.utc(
    year + 622,
    3,
    _marchDay(year + 1),
  ).difference(DateTime.utc(year + 621, 3, _marchDay(year))).inDays;
  return days - 336;
}

/// The Solar Hijri months, Farvardin first, as a Persian reader writes them.
const nexPersianMonthNames = [
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'تیر',
  'مرداد',
  'شهریور',
  'مهر',
  'آبان',
  'آذر',
  'دی',
  'بهمن',
  'اسفند',
];

/// The same months in Latin letters, for an English interface.
const nexPersianMonthNamesLatin = [
  'Farvardin',
  'Ordibehesht',
  'Khordad',
  'Tir',
  'Mordad',
  'Shahrivar',
  'Mehr',
  'Aban',
  'Azar',
  'Dey',
  'Bahman',
  'Esfand',
];
