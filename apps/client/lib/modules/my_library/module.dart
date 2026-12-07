import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'templates.dart';

class MyLibraryModule extends NotebookShelfModule {
  const MyLibraryModule();

  @override
  String get id => 'my_library';

  @override
  IconData get icon => Icons.menu_book_outlined;

  @override
  NexHue get hue => NexHue.slate;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => myLibraryTemplates;
}

const _strings = NexModuleStrings(
  en: {
    'title': 'My Library',
    'tagline': 'Books, reading states and quotes',
    'about':
        'Track books you own or want to read and keep page-numbered notes.',
    'point1': 'Reading list',
    'point2': 'Reading notes',
    'pageCount': '{count} pages',
  },
  fa: {
    'title': 'کتابخانهٔ من',
    'tagline': 'کتاب، وضعیت مطالعه و گزیده‌ها',
    'about':
        'کتاب‌های خود و فهرست مطالعه را همراه گزیده‌های صفحه‌دار ثبت کنید.',
    'point1': 'فهرست مطالعه',
    'point2': 'یادداشت مطالعه',
    'pageCount': '{count} برگه',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, myLibraryTemplates);
