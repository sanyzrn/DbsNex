import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'schedule.dart';
import 'templates.dart';

class SessionsLearningModule extends NotebookShelfModule {
  const SessionsLearningModule();

  @override
  String get id => 'sessions_learning';

  @override
  IconData get icon => Icons.school_outlined;

  @override
  NexHue get hue => NexHue.teal;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => sessionsLearningTemplates;

  /// The module's two lines on its tile (2.9.19): the next session first —
  /// the day, the course, and how far the course has run — read through the
  /// same schedule grouping the module's own view reads, so the tile can
  /// never disagree with the calendar a tap opens.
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
    // The waiting day of every record, by the schedule's own rules: the
    // session while it is still ahead or today, and once it has been held,
    // the next date its record still names. Cancelled appointments never
    // wait, and a day already gone is not one either.
    final today = DateTime(now.year, now.month, now.day);
    DateTime? waitingDay(NotebookTemplate template, Map<String, Object?> body) {
      final day = notebookDay(body[template.dateKey]);
      if (day != null && !day.isBefore(today)) return day;
      return sessionsFollowUpDay(template, body);
    }

    ModuleRecord? next;
    DateTime? nextDay;
    for (final record in records) {
      final template = byKey[record.body['template']];
      if (template == null) continue;
      if (notebookVisitNoService(record.body) != null) continue;
      final waiting = waitingDay(template, record.body);
      if (waiting == null || waiting.isBefore(today)) continue;
      if (next == null || waiting.isBefore(nextDay!)) {
        next = record;
        nextDay = waiting;
      }
    }
    String t(String key, [Map<String, Object?> args = const {}]) =>
        strings.text(l10n, key, args);
    final persian = l10n.localeName.startsWith('fa');
    if (next == null || nextDay == null) {
      return ModuleGlance(
        headline: t('glanceQuiet'),
        detail: records.length > 1
            ? t('pageCount', {'count': records.length})
            : null,
      );
    }
    final template = byKey[next.body['template']]!;
    final title = template.title(next.body);
    // How far the course of the next session has run, when it promises a
    // total of its own — the same number the record's own card counts.
    final numbers = notebookSessionNumbers(records, template);
    final progress = numbers[next.id] == null
        ? null
        : notebookCourseProgress(next.body, numbers[next.id]!);
    return ModuleGlance(
      headline: t('glanceNext', {
        'title': title.isEmpty ? template.en : title,
        'date': nexReadableDate(
          nextDay,
          persian: persian,
          solar: store.solarCalendar,
        ),
      }),
      detail: progress == null
          ? nexDueWhen(l10n, nextDay, DateTime(now.year, now.month, now.day))
          : t('glanceProgress', {
              'n': progress.number,
              'total': progress.total,
            }),
      progress: progress == null ? null : progress.number / progress.total,
      facts: [
        ModuleGlanceFact(
          t('glanceSessions'),
          nexDigits('${records.length}', persian: persian),
        ),
      ],
    );
  }
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Sessions & learning',
    'tagline': 'Courses, practice and appointments',
    'about':
        'Record sessions, attendance and appointments; track how far a '
        'course has run, keep its homework in a checklist, and read the '
        'week on a schedule.',
    'point1': 'Course progress',
    'point2': 'Homework checklists',
    'point3': 'Session schedule',
    'pageCount': '{count} pages',
    'glanceNext': 'Next: {title} · {date}',
    'glanceQuiet': 'No session ahead',
    'glanceProgress': 'Session {n} of {total}',
    'glanceSessions': 'Sessions',
  },
  fa: {
    'title': 'جلسه‌ها و آموزش',
    'tagline': 'دوره، تمرین و نوبت',
    'about':
        'جلسه‌ها، حضور و نوبت‌ها را ثبت کنید؛ پیشرفت دوره را پیگیری کنید، '
        'تکالیف را در چک‌لیست نگه دارید و هفته را در یک برنامه ببینید.',
    'point1': 'پیشرفت دوره',
    'point2': 'چک‌لیست تکالیف',
    'point3': 'برنامهٔ جلسه‌ها',
    'pageCount': '{count} برگه',
    'glanceNext': 'بعدی: {title} · {date}',
    'glanceQuiet': 'جلسه‌ای در پیش نیست',
    'glanceProgress': 'جلسهٔ {n} از {total}',
    'glanceSessions': 'جلسه‌ها',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, sessionsLearningTemplates);
