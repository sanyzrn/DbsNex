import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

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
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Sessions & learning',
    'tagline': 'Classes, practice and appointments',
    'about': 'Record sessions, attendance, appointments and follow-up work.',
    'point1': 'Attendance',
    'point2': 'Session notes',
    'pageCount': '{count} pages',
  },
  fa: {
    'title': 'جلسه‌ها و آموزش',
    'tagline': 'کلاس، تمرین و نوبت',
    'about': 'جلسه‌ها، حضور، نوبت‌ها و کارهای بعدی را ثبت کنید.',
    'point1': 'حضور و غیاب',
    'point2': 'یادداشت جلسه',
    'pageCount': '{count} برگه',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, sessionsLearningTemplates);
