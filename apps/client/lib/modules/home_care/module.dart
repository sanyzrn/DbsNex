import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'maintenance.dart';
import 'templates.dart';

class HomeCareModule extends NotebookShelfModule {
  const HomeCareModule();

  @override
  String get id => 'home_care';

  @override
  IconData get icon => Icons.home_outlined;

  @override
  NexHue get hue => NexHue.amber;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => homeCareTemplates;

  /// The module's two lines on its tile (2.9.19): the maintenance rhythm
  /// first — what is overdue, or the next turn that is booked, and how far
  /// the completions have run — read through the same dues and histories
  /// every other screen reads, so the tile can never disagree with them.
  @override
  Future<ModuleGlance> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final records = (await store.list('page'))
        .where((record) => record.body['archived'] != true)
        .toList();
    if (records.isEmpty) {
      return ModuleGlance(
        headline: strings.text(l10n, 'pageCount', {'count': 0}),
      );
    }
    final templates = await effectiveTemplates(store);
    final byKey = {for (final template in templates) template.key: template};
    final reading = homeCareMaintenanceReading(
      records,
      byKey['appliance_care'] ?? applianceTemplate,
      now,
    );
    var overdue = reading.overdue;
    ModuleRecord? next = reading.next;
    ModuleRecord? over = reading.over;
    // The other notebooks keep their own due days: plants' next care, the
    // child log's — a due day past is a due day past, whatever notebook it
    // belongs to, and the tile says the whole module's rhythm, not one
    // notebook's.
    final today = DateTime(now.year, now.month, now.day);
    for (final record in records) {
      final template = byKey[record.body['template']];
      if (template == null) continue;
      if (template.rhythm != null) continue;
      for (final field in template.fields) {
        if (!field.due || field.hidden) continue;
        final day = notebookDay(record.body[field.key]);
        if (day == null) continue;
        if (day.isBefore(today)) {
          overdue++;
          if (over == null || day.isBefore(_nextDayOf(over, byKey))) {
            over = record;
          }
        } else if (next == null || day.isBefore(_nextDayOf(next, byKey))) {
          next = record;
        }
      }
    }
    String t(String key, [Map<String, Object?> args = const {}]) =>
        strings.text(l10n, key, args);
    final persian = l10n.localeName.startsWith('fa');
    final soonest = over ?? next;
    return ModuleGlance(
      headline: overdue > 0
          ? t('glanceOverdue', {'count': overdue})
          : next != null
          ? t('glanceNext', {
              'title': (byKey[next.body['template']] ?? applianceTemplate)
                  .title(next.body),
            })
          : t('glanceQuiet'),
      detail: overdue > 0 && soonest != null
          ? t('glanceSoonest', {
              'title': (byKey[soonest.body['template']] ?? applianceTemplate)
                  .title(soonest.body),
            })
          : next != null
          ? nexDueWhen(
              l10n,
              _nextDayOf(next, byKey),
              DateTime(now.year, now.month, now.day),
            )
          : reading.completions > 0
          ? t('glanceRhythm', {'n': reading.completions})
          : null,
      facts: [
        if (overdue > 0)
          ModuleGlanceFact(
            t('glanceDue'),
            nexDigits('$overdue', persian: persian),
          ),
        if (reading.completions > 0)
          ModuleGlanceFact(
            t('glanceDone'),
            nexDigits('${reading.completions}', persian: persian),
          ),
      ],
    );
  }
}

DateTime _nextDayOf(ModuleRecord record, Map<String, NotebookTemplate> byKey) {
  final template = byKey[record.body['template']];
  DateTime? day;
  for (final field in template?.fields ?? const <NotebookField>[]) {
    if (!field.due || field.hidden) continue;
    final candidate = notebookDay(record.body[field.key]);
    if (candidate == null) continue;
    if (day == null || candidate.isBefore(day)) day = candidate;
  }
  return day ?? DateTime(2100, 1, 1);
}

/// The appliance notebook as built, for the reading when a stored
/// customization cannot be resolved — the built-in carries the rhythm either
/// way.
final applianceTemplate = homeCareTemplates
    .where((template) => template.key == 'appliance_care')
    .first;

const _strings = NexModuleStrings(
  en: {
    'title': 'Home & care',
    'tagline': 'Recurring home maintenance and routines',
    'about':
        'Track recurring home maintenance — every N days, months or years — '
        'alongside your routines and care logs, with the completion history '
        'each rhythm leaves behind.',
    'point1': 'Recurring maintenance',
    'point2': 'Care history',
    'point3': 'Rooms and appliances',
    'pageCount': '{count} pages',
    'glanceOverdue': '{count} past due',
    'glanceNext': 'Next: {title}',
    'glanceQuiet': 'Nothing past due',
    'glanceSoonest': 'Soonest: {title}',
    'glanceRhythm': '{n} completions logged',
    'glanceDue': 'Past due',
    'glanceDone': 'Done',
  },
  fa: {
    'title': 'خانه و مراقبت',
    'tagline': 'نگهداری تکرارشوندهٔ خانه و روتین‌ها',
    'about':
        'علاوه بر روتین‌ها و سابقهٔ مراقبت، نگهداری‌های تکرارشوندهٔ خانه را با '
        'ریتم هر چند روز، ماه یا سال پیگیری کنید و سابقهٔ هر ریتم را نگه دارید.',
    'point1': 'نگهداری تکرارشونده',
    'point2': 'سابقهٔ مراقبت',
    'point3': 'اتاق‌ها و لوازم',
    'pageCount': '{count} برگه',
    'glanceOverdue': '{count} مورد از موعد گذشته',
    'glanceNext': 'بعدی: {title}',
    'glanceQuiet': 'چیزی از موعد نگذشته',
    'glanceSoonest': 'نزدیک‌ترین: {title}',
    'glanceRhythm': '{n} ثبت در سابقه',
    'glanceDue': 'از موعد گذشته',
    'glanceDone': 'انجام‌شده',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, homeCareTemplates);
