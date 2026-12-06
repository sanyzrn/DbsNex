import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'templates.dart';

class PersonalJournalsModule extends NotebookShelfModule {
  const PersonalJournalsModule();

  @override
  String get id => 'personal_journals';

  @override
  IconData get icon => Icons.auto_stories_outlined;

  @override
  NexHue get hue => NexHue.violet;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => personalJournalsTemplates;
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Personal journals',
    'tagline': 'Small reflections and memories',
    'about': 'Write your own memories and reflections in private pages on this device.',
    'point1': 'Memories',
    'point2': 'Morning and evening',
    'pageCount': '{count} pages',
  },
  fa: {
    'title': 'دفترهای شخصی',
    'tagline': 'خاطره‌ها و مرورهای کوتاه',
    'about':
        'خاطره‌ها و یادداشت‌های شخصی را در برگه‌های خصوصی همین دستگاه بنویسید.',
    'point1': 'خاطره‌ها',
    'point2': 'صبح و شب',
    'pageCount': '{count} برگه',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, personalJournalsTemplates);
