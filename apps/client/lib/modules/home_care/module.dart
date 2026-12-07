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
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Home & care',
    'tagline': 'Recipes, routines and care logs',
    'about': 'Keep the pages you use to organize home and care routines.',
    'point1': 'Weekly checklists',
    'point2': 'Care history',
    'pageCount': '{count} pages',
  },
  fa: {
    'title': 'خانه و مراقبت',
    'tagline': 'دستور غذا، کارهای خانه و مراقبت',
    'about': 'برگه‌های برنامه‌ریزی کارهای خانه و مراقبت را یک‌جا نگه دارید.',
    'point1': 'چک‌لیست هفتگی',
    'point2': 'سابقهٔ مراقبت',
    'pageCount': '{count} برگه',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, homeCareTemplates);
