import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:flutter/material.dart';

import '../../modules/module_api.dart';
import '../../platform/sharing.dart' show nexSendFileOut;
import '../photo_viewer.dart';

part 'notebook_editor.dart';
part 'notebook_clients.dart';
part 'notebook_clients_sheets.dart';
part 'notebook_csv.dart';
part 'notebook_fields.dart';
part 'notebook_landing.dart';
part 'notebook_pages.dart';
part 'notebook_states.dart';

const notebookScreenStrings = NexModuleStrings(
  en: {
    'add': 'New page',
    'edit': 'Edit page',
    'search': 'Search pages',
    'all': 'All states',
    'month': 'Filter by month',
    'archive': 'Archive page',
    'archiveFilter': 'Archive',
    'archived': 'Archived pages',
    'active': 'Active pages',
    'restore': 'Restore page',
    'empty': 'No pages to show',
    'emptyHint': 'Tap “New page” to add the first one.',
    'noMatch': 'No page matches these filters.',
    'noArchived': 'Nothing is archived.',
    'saved': 'Saved.',
    'archivedDone': 'Page archived.',
    'restoredDone': 'Page restored.',
    'arrangeDrag': 'Drag to reorder',
    'showOnPage': 'Show on this page',
    'working': 'Saving…',
    'fixIssues': '{n} fields need attention.',
    'details': 'Optional details',
    'unset': 'Unrecorded',
    'loadError': 'Could not load pages.',
    'draftReadError': 'Could not read the draft. Retry to open this page.',
    'retry': 'Retry',
    'saveError': 'Could not save. Try again.',
    'client': 'Choose an existing client',
    'history': 'Client visit history',
    'clientSearch': 'Search clients',
    'clientEmpty': 'No client with that name.',
    'visitSummary': '{n} records · latest {date}',
    'copyVisit': 'New visit from previous visit',
    'clientHint': 'Use a name or nickname you can recognize',
    'week': 'This week',
    'copyWeek': 'Use as next week’s checklist',
    'addRow': 'Add row',
    'removeRow': 'Remove row',
    'moveEarlier': 'Move row earlier',
    'moveLater': 'Move row later',
    'reference': 'Filename, document reference or web link',
    'total': 'Order total',
    'balance': 'Balance',
    'editVisit': 'Edit visit',
    'updateVisit': 'Update visit',
    'saveNewVisit': 'Save new visit',
    'bookAppointment': 'Book appointment',
    'bookNew': 'Book new appointment',
    'usePreviousDetails': 'Use details from previous visit',
    'gallery': 'Choose from gallery',
    'camera': 'Take photo',
    'photoOpen': 'Open photo',
    'photoReplace': 'Replace photo',
    'photoRemove': 'Remove photo',
    'photoMissing': 'This photo is not in this library.',
    'arrange': 'Arrange notebooks',
    'arrangeNote': 'Drag to reorder. Turn a notebook off to hide it from this page — its pages stay.',
    'hide': 'Hide',
    'show': 'Show',
    'hidden': 'Hidden',
    'allHidden': 'All notebooks are hidden on this page.',
    'showHidden': 'Show hidden notebooks',
    'pagesCount': '{count} pages',
    'clientsCount': '{count} customers',
    'sortByVisit': 'Most recent record',
    'sortByName': 'Alphabetical',
    'upcoming': 'Upcoming appointments',
    'noHistoryRecords': 'No earlier visit records.',
    'cancelledVisit': 'Cancelled',
    'missedVisit': 'No-show',
    'filteredVisits': 'Showing {n} of {m} records',
    'allServices': 'All services',
    'anyDate': 'Any date',
    'dateFilter': 'Date range',
    'clearDate': 'Clear dates',
    'clientsEmpty': 'No customer matches.',
    'fromDate': 'From {date}',
    'untilDate': 'Until {date}',
    'dateRange': '{from} – {to}',
    'resetFilters': 'Reset filters',
    'exportCustomers': 'Export customers',
    'importCustomers': 'Import customers',
    'exportEmpty': 'There is no customer to export yet.',
    'exportHint': 'A text file with one customer a line. It opens in Excel.',
    'importPick': 'Choose a CSV file',
    'importTitle': 'Import customers',
    'importPreview': '{newCount} to add · {duplicates} possible duplicates · {invalid} invalid',
    'importConfirm': 'Add {n} customers',
    'importDone': '{n} customers added.',
    'importNothing': 'There is nothing to add.',
    'importReadError': 'This file could not be read as UTF-8 text.',
    'importInvalidHeader': 'The first row must be one column, named Name.',
    'importDuplicate': 'Already on this list. Nex files customers by name, so a second entry with the same name would overwrite it — edit the name to keep both.',
    'importDuplicateFile': 'Same name as an earlier row of this file.',
    'importInvalidRow': 'This row has no customer name.',
    'importInvalidColumns': 'This row has more values than the header.',
    'sampleFile': 'Get sample file',
    'csvNameColumn': 'Name',
  },
  fa: {
    'add': 'برگهٔ تازه',
    'edit': 'ویرایش برگه',
    'search': 'جست‌وجوی برگه‌ها',
    'all': 'همهٔ وضعیت‌ها',
    'month': 'فیلتر ماه',
    'archive': 'بایگانی برگه',
    'archiveFilter': 'بایگانی',
    'archived': 'برگه‌های بایگانی‌شده',
    'active': 'برگه‌های فعال',
    'restore': 'بازگردانی برگه',
    'empty': 'برگه‌ای برای نمایش نیست',
    'emptyHint': 'برای افزودن نخستین برگه، «برگهٔ تازه» را بزنید.',
    'noMatch': 'برگه‌ای با این فیلترها نیست.',
    'noArchived': 'چیزی بایگانی نشده است.',
    'saved': 'ذخیره شد.',
    'archivedDone': 'برگه بایگانی شد.',
    'restoredDone': 'برگه بازگردانی شد.',
    'arrangeDrag': 'برای جابه‌جایی بکشید',
    'showOnPage': 'نمایش در این صفحه',
    'working': 'در حال ذخیره…',
    'fixIssues': '{n} مورد نیاز به بررسی دارد.',
    'details': 'جزئیات اختیاری',
    'unset': 'ثبت نشده',
    'loadError': 'بارگذاری برگه‌ها انجام نشد.',
    'draftReadError':
        'خواندن پیش‌نویس انجام نشد. برای باز کردن برگه دوباره تلاش کنید.',
    'retry': 'تلاش دوباره',
    'saveError': 'ذخیره انجام نشد. دوباره تلاش کنید.',
    'client': 'انتخاب مشتری از فهرست',
    'history': 'سابقهٔ مراجعهٔ مشتری‌ها',
    'clientSearch': 'جست‌وجوی مشتری‌ها',
    'clientEmpty': 'مشتری‌ای با این نام نیست.',
    'visitSummary': '{n} برگه · تازه‌ترین {date}',
    'copyVisit': 'مراجعهٔ تازه از روی مراجعهٔ قبلی',
    'clientHint': 'نام یا نشانه‌ای بنویسید که به یاد می‌آورید',
    'week': 'این هفته',
    'copyWeek': 'استفاده برای چک‌لیست هفتهٔ بعد',
    'addRow': 'افزودن ردیف',
    'removeRow': 'برداشتن ردیف',
    'moveEarlier': 'انتقال ردیف به بالا',
    'moveLater': 'انتقال ردیف به پایین',
    'reference': 'نام فایل، مرجع مدرک یا پیوند وب',
    'total': 'مبلغ کل سفارش',
    'balance': 'مانده',
    'editVisit': 'ویرایش مراجعه',
    'updateVisit': 'به‌روزرسانی مراجعه',
    'saveNewVisit': 'ثبت مراجعهٔ تازه',
    'bookAppointment': 'ثبت نوبت',
    'bookNew': 'ثبت نوبت تازه',
    'usePreviousDetails': 'استفاده از جزئیات مراجعهٔ قبلی',
    'gallery': 'انتخاب از گالری',
    'camera': 'گرفتن عکس',
    'photoOpen': 'بازکردن عکس',
    'photoReplace': 'تعویض عکس',
    'photoRemove': 'برداشتن عکس',
    'photoMissing': 'این عکس در این کتابخانه نیست.',
    'arrange': 'چیدمان دفترها',
    'arrangeNote': 'برای تغییر ترتیب بکشید. دفتری را خاموش کنید تا از این صفحه پنهان شود؛ برگه‌هایش می‌مانند.',
    'hide': 'پنهان‌کردن',
    'show': 'نمایش',
    'hidden': 'پنهان',
    'allHidden': 'همهٔ دفترها در این صفحه پنهان‌اند.',
    'showHidden': 'نمایش دفترهای پنهان',
    'pagesCount': '{count} برگه',
    'clientsCount': '{count} مشتری',
    'sortByVisit': 'تازه‌ترین برگه',
    'sortByName': 'بر اساس نام',
    'upcoming': 'نوبت‌های پیش‌رو',
    'noHistoryRecords': 'برگه‌ای از مراجعه‌های قبلی نیست.',
    'cancelledVisit': 'لغوشده',
    'missedVisit': 'عدم مراجعه',
    'filteredVisits': 'نمایش {n} از {m} برگه',
    'allServices': 'همهٔ خدمات',
    'anyDate': 'هر تاریخی',
    'dateFilter': 'بازهٔ تاریخ',
    'clearDate': 'حذف بازهٔ تاریخ',
    'clientsEmpty': 'مشتری‌ای مطابق نیست.',
    'fromDate': 'از {date}',
    'untilDate': 'تا {date}',
    'dateRange': '{from} – {to}',
    'resetFilters': 'پاک‌کردن فیلترها',
    'exportCustomers': 'برون‌بری مشتری‌ها',
    'importCustomers': 'درون‌ریزی مشتری‌ها',
    'exportEmpty': 'هنوز مشتری‌ای برای برون‌بری نیست.',
    'exportHint': 'یک پروندهٔ متنی با یک مشتری در هر سطر. در اکسل باز می‌شود.',
    'importPick': 'انتخاب پروندهٔ CSV',
    'importTitle': 'درون‌ریزی مشتری‌ها',
    'importPreview':
        '{newCount} تازه · {duplicates} نام تکراری · {invalid} نامعتبر',
    'importConfirm': 'افزودن {n} مشتری',
    'importDone': '{n} مشتری افزوده شد.',
    'importNothing': 'چیزی برای افزودن نیست.',
    'importReadError': 'این پرونده به شکل متن UTF-8 خوانده نشد.',
    'importInvalidHeader': 'سطر نخست باید یک ستون باشد با نام «نام».',
    'importDuplicate': 'از قبل در فهرست است. نِکس مشتری‌ها را با نام نگه می‌دارد، پس نام تکراری روی همین مشتری نوشته می‌شود — برای نگه‌داشتن هر دو، نام را کمی تغییر دهید.',
    'importDuplicateFile': 'هم‌نام با سطر بالاتر همین پرونده.',
    'importInvalidRow': 'در این سطر نام مشتری نیست.',
    'importInvalidColumns': 'این سطر بیشتر از سرستون مقدار دارد.',
    'sampleFile': 'نمونهٔ پرونده',
    'csvNameColumn': 'نام',
  },
);

Future<T?> _notebookPush<T>(BuildContext context, Widget page) {
  final solar = NexModuleCalendar.solarOf(context);
  return Navigator.of(context).push(
    NexPageRoute<T>(
      builder: (_) => NexModuleCalendar(solar: solar, child: page),
    ),
  );
}

class NotebookScreen extends StatelessWidget {
  const NotebookScreen({
    super.key,
    required this.store,
    required this.templates,
    required this.strings,
    required this.icon,
    this.sharedClients = false,
    this.kind = 'page',
    this.hue = NexHue.slate,
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final NexModuleStrings strings;
  final IconData icon;
  final bool sharedClients;
  final String kind;
  final NexHue hue;

  @override
  Widget build(BuildContext context) {
    final title = strings(context, 'title');
    if (templates.length == 1) {
      return _NotebookPages(
        template: templates.single,
        store: store,
        kind: kind,
        sharedClients: sharedClients,
        title: title,
        hero: _hero(context),
        hue: hue,
      );
    }
    return _NotebookLanding(
      store: store,
      templates: templates,
      strings: strings,
      icon: icon,
      hue: hue,
      sharedClients: sharedClients,
      kind: kind,
      title: title,
    );
  }

  Widget _hero(BuildContext context) => NexModuleHero(
    icon: icon,
    moduleId: store.module,
    headline: strings(context, 'title'),
    caption: strings(context, 'tagline'),
  );
}
