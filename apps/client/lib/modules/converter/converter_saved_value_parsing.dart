part of 'converter_screen.dart';

ConverterCalendar _calendarOf(
  Object? value, {
  required ConverterCalendar fallback,
}) {
  for (final calendar in ConverterCalendar.values) {
    if (calendar.name == value) return calendar;
  }
  return fallback;
}

UnitCategory _categoryOf(Object? value, {required UnitCategory fallback}) {
  for (final category in UnitCategory.values) {
    if (category.name == value) return category;
  }
  return fallback;
}

String _unitIn(UnitCategory category, Object? id, {required String fallback}) {
  if (id is! String) return fallback;
  final unit = converterUnitById(id);
  return unit != null && unit.category == category ? unit.id : fallback;
}

SizeSystem? _systemIn(SizeChart chart, Object? id) {
  for (final system in chart.systems) {
    if (system.id == id) return system;
  }
  return null;
}

int? _intOf(Object? value) => switch (value) {
  final int number => number,
  final num number => number.toInt(),
  final String text => int.tryParse(converterLatinDigits(text)),
  _ => null,
};
