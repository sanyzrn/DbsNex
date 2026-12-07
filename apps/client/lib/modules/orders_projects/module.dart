import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'templates.dart';

class OrdersProjectsModule extends NotebookShelfModule {
  const OrdersProjectsModule();

  @override
  String get id => 'orders_projects';

  @override
  IconData get icon => Icons.assignment_outlined;

  @override
  NexHue get hue => NexHue.sky;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => ordersProjectsTemplates;
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Orders & projects',
    'tagline': 'Projects, orders and deliveries',
    'about': 'Keep each order’s details, stages and handoff in one place.',
    'point1': 'Project checklists',
    'point2': 'Delivery dates',
    'pageCount': '{count} pages',
  },
  fa: {
    'title': 'سفارش‌ها و پروژه‌ها',
    'tagline': 'پروژه، سفارش و تحویل',
    'about': 'جزئیات، مراحل و تحویل هر سفارش را در یک جا ثبت کنید.',
    'point1': 'چک‌لیست پروژه',
    'point2': 'موعد تحویل',
    'pageCount': '{count} برگه',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, ordersProjectsTemplates);
