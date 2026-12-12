import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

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

  /// Count overdue pages the same way as the notebook shelf and summary.
  @override
  Future<ModuleGlance> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final records = (await store.list('page'))
        .where((record) => record.body['archived'] != true)
        .toList();
    String t(String key, [Map<String, Object?> args = const {}]) =>
        strings.text(l10n, key, args);
    if (records.isEmpty) {
      return ModuleGlance(headline: t('pageCount', {'count': 0}));
    }

    final templates = await effectiveTemplates(store);
    final byKey = {for (final template in templates) template.key: template};
    final today = DateTime(now.year, now.month, now.day);
    var overdue = 0;
    var completions = 0;
    ({DateTime day, String title})? first;
    for (final record in records) {
      final template = byKey[record.body['template']];
      if (template == null) continue;
      if (template.key == 'appliance_care') {
        completions += notebookRows(record.body[template.rhythm?.log]).length;
      }
      final due = notebookFirstDueDay(template, record.body);
      if (due == null) continue;
      if (due.isBefore(today)) overdue++;
      if (first == null || due.isBefore(first.day)) {
        first = (day: due, title: template.title(record.body));
      }
    }
    final persian = l10n.localeName.startsWith('fa');
    return ModuleGlance(
      headline: overdue > 0
          ? t('glanceOverdue', {'count': overdue})
          : first != null
          ? t('glanceNext', {'title': first.title})
          : t('glanceQuiet'),
      detail: overdue > 0
          ? t('glanceOldestOverdue', {'title': first?.title})
          : first != null
          ? nexDueWhen(l10n, first.day, today)
          : completions > 0
          ? t('glanceRhythm', {'n': completions})
          : null,
      facts: [
        if (overdue > 0)
          ModuleGlanceFact(
            t('glanceDue'),
            nexDigits('$overdue', persian: persian),
          ),
        if (completions > 0)
          ModuleGlanceFact(
            t('glanceDone'),
            nexDigits('$completions', persian: persian),
          ),
      ],
    );
  }
}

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
    'glanceOldestOverdue': 'Longest overdue: {title}',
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
    'glanceOldestOverdue': 'بیشترین تأخیر: {title}',
    'glanceRhythm': '{n} ثبت در سابقه',
    'glanceDue': 'از موعد گذشته',
    'glanceDone': 'انجام‌شده',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, homeCareTemplates);
