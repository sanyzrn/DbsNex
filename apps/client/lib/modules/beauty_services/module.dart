import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'templates.dart';

class BeautyServicesModule extends NotebookShelfModule {
  const BeautyServicesModule();

  @override
  String get id => 'beauty_services';

  @override
  IconData get icon => Icons.brush_outlined;

  @override
  NexHue get hue => NexHue.rose;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => beautyServicesTemplates;

  @override
  bool get sharedClients => true;
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Beauty services',
    'tagline': 'Client visits and service notes',
    'about':
        'Keep a shared client list and a separate page for each salon visit.',
    'point1': 'Shared clients',
    'point2': 'Service history',
    'pageCount': '{count} pages',
  },
  fa: {
    'title': 'خدمات زیبایی',
    'tagline': 'مراجعه‌ها و یادداشت‌های خدمات',
    'about':
        'فهرست مشتری‌ها و برگهٔ جداگانهٔ هر مراجعه را در یک دفتر نگه دارید.',
    'point1': 'مشتری‌های مشترک',
    'point2': 'سابقهٔ خدمات',
    'pageCount': '{count} برگه',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, beautyServicesTemplates);
