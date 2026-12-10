import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:flutter/material.dart';

import '../../modules/module_api.dart';
import '../../platform/sharing.dart' show nexSendFileOut;
import '../photo_viewer.dart';

part 'notebook_editor.dart';
part 'notebook_editor_dialogs.dart';
part 'notebook_editor_presentation.dart';
part 'notebook_clients.dart';
part 'notebook_clients_sheets.dart';
part 'notebook_csv.dart';
part 'notebook_fields.dart';
part 'notebook_landing.dart';
part 'notebook_pages.dart';
part 'notebook_row.dart';
part 'notebook_states.dart';
part 'notebook_character.dart';
part 'notebook_overview.dart';
part 'notebook_recap.dart';
part 'notebook_settlement.dart';
part 'notebook_reminders.dart';
part 'notebook_views.dart';
part 'notebook_template_settings.dart';
part 'notebook_share.dart';

const notebookScreenStrings = NexModuleStrings(
  en: {
    'search': 'Search',
    'all': 'All states',
    'month': 'Filter by month',
    'archive': 'Archive page',
    'archiveFilter': 'Archive',
    'archived': 'Archived pages',
    'active': 'Active pages',
    'restore': 'Restore page',
    'emptyHint': 'Tap “{name}” to add the first one.',
    'archiveNotice': 'This page is archived.',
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
    'nextAppointmentLine': 'Next appointment {date}',
    'copyVisit': 'Start a new visit with these details',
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
    'pagesCount': '{count} {noun}',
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
    'returningClient': 'Returning client',
    'firstRecordedVisit': 'First visit',
    'earlierVisits': '{n} earlier visits',
    'lastSeen': 'last {date}',
    'sessionNumber': 'Session {n}',
    'buildingOn': 'following {date}',
    'firstSession': 'The first session in this course',
    'lastTime': 'Last time {date}',
    'firstEntry': 'The first entry in this notebook',
    'journalQuiet': 'Start with today. The rest can wait.',
    'lentTo': 'Lent to {name}',
    'finishedOn': 'finished {date}',
    'startedOn': 'started {date}',
    'orderTotalLine': 'Total {amount}',
    'orderPaidLine': 'Paid {amount}',
    'orderBalanceLine': 'Balance {amount}',
    'balanceOf': 'Balance {amount}',
    'settlementTitle': 'Payment and balance',
    'settlementNoTotal': 'No total yet',
    'settlementUnpriced': 'Items without prices',
    'settlementNothingPaid': 'Nothing paid yet',
    'settlementPartial': 'Partially paid',
    'settlementSettled': 'Paid in full',
    'settlementOverpaid': 'Overpaid',
    'settlementAwaiting': 'Incomplete payment',
    'settlementNoTotalHint': 'Add items or a total to see what is left.',
    'settlementUnpricedHint': 'An item is missing a quantity or a price.',
    'settlementTotalLabel': 'Total',
    'settlementPaidLabel': 'Paid',
    'settlementBalanceLabel': 'Balance',
    'settlementOverpaidBy': 'Overpaid by',
    'settlementDeposit': 'Deposit {amount}',
    'settlementPayments': '{n} payments {amount}',
    'settlementPaymentsOne': '1 payment {amount}',
    'settlementPaymentsCount': '{n} payments',
    'settlementPaymentsCountOne': '1 payment',
    'settlementFromItems': 'Counted from {n} items',
    'settlementFromItemsOne': 'Counted from 1 item',
    'settlementManualTotal': 'Manual total',
    'settlementAgreedAmount': 'Agreed amount',
    'settlementEdit': 'Edit payments',
    'rowNotPaid': 'Not paid yet',
    'rowOverpaid': 'Overpaid {amount}',
    'weekOf': 'Week of {date}',
    'lastWeek': 'Last week',
    'weekStripNote': 'Entries this week',
    'visitNumber': 'Visit {n}',
    'lastVisitMark': 'Last visit',
    // The second line of a notebook's tile on the module's shelf: the one
    // thing worth knowing about that notebook before opening it.
    'tileLatest': 'latest {date}',
    'tileNext': 'next {date}',
    'tileOpen': '{n} open',
    'tileOverdue': '{n} overdue',
    'tileReading': '{n} reading',
    // The weekday a home-care note belongs to — the family reads week by week.
    'weekday1': 'Mon',
    'weekday2': 'Tue',
    'weekday3': 'Wed',
    'weekday4': 'Thu',
    'weekday5': 'Fri',
    'weekday6': 'Sat',
    'weekday7': 'Sun',
    'weekdayFull1': 'Monday',
    'weekdayFull2': 'Tuesday',
    'weekdayFull3': 'Wednesday',
    'weekdayFull4': 'Thursday',
    'weekdayFull5': 'Friday',
    'weekdayFull6': 'Saturday',
    'weekdayFull7': 'Sunday',
    'stateDone': 'Done',
    'stateStarted': 'Started',
    'stateWaiting': 'Not started',
    'more': 'More',
    // The views a list can be read in, and the words of the switch.
    'viewList': 'List',
    'viewCalendar': 'Calendar',
    'viewBoard': 'Board',
    'viewPlaces': 'By place',
    // The counts the strip above a list states first.
    'metricOpen': 'Open',
    'metricOverdue': 'Overdue',
    'metricUpcoming': 'Upcoming',
    'metricDueSoon': 'Due this week',
    'metricThisMonth': 'This month',
    'metricStreak': 'days in a row',
    'metricReading': 'Reading',
    'metricToRead': 'To read',
    'metricFinished': 'Finished',
    'metricOwing': 'Owing',
    'metricCompletion': '{n}% done',
    // The calendar view of a dated notebook.
    'calendarToday': 'Today',
    'calendarEmpty': 'Nothing on this day.',
    'calendarCount': '{n} on this day',
    'calendarMore': 'Tap a day to see its pages.',
    // A journal's month, read back to its writer.
    'reviewTitle': 'This month',
    'reviewEntries': '{n} entries',
    'reviewMoodTop': 'Mostly {mood}',
    'reviewMoodNone': 'No mood recorded yet',
    'reviewTags': 'Tags',
    'moodLabel': 'Mood',
    // A page's reminder.
    'reminderTitle': 'Reminder',
    'reminderOn': 'Remind me',
    'remindLeadAt': 'At the time',
    'remindLeadHour': '1 hour before',
    'remindLeadDay': '1 day before',
    'reminderRings': 'Alerts {when}',
    // Sharing a page as text.
    'shareRecord': 'Share this page',
    'shareTitle': 'Share page',
    'shareCopy': 'Copy text',
    'shareSend': 'Share',
    'shareCopied': 'Copied.',
    // Amounts, off a shoulder's view.
    'hideAmounts': 'Hide amounts',
    'showAmounts': 'Show amounts',
    // A notebook a person makes their own.
    'templateCustomize': 'Customize',
    'templateSettings': 'Customize notebook',
    'templateSettingsNote':
        'Turn a field off to stop being asked for it. Add your own to keep something the built-in has no field for.',
    'templateFields': 'Fields',
    'templateRequired': 'Needed to save',
    'templateMyFields': 'My own fields',
    'templateAddField': 'Add my field',
    'templateFieldName': 'Field name (English)',
    'templateFieldNameFa': 'Field name (Persian)',
    'templateFieldType': 'Kind of answer',
    'templateRemoveField': 'Remove field',
    'templateSave': 'Save changes',
    'templateSaved': 'Notebook updated.',
    'templateReset': 'Back to built-in',
    'templateResetDone': 'Back to the built-in notebook.',
    'templateDuplicate': 'Save as my own notebook',
    'templateDuplicateName': 'Notebook name (optional)',
    'templateDuplicateDone': 'Added to your notebooks.',
    // The photos a notebook keeps.
    'galleryTitle': 'Photos',
    'galleryEmpty': 'No photo has been added to a page yet.',
    // Recording money as it arrives.
    'addPayment': 'Record payment',
    // A salon's next visit, offered when it is left open.
    'followUpTitle': 'Next visit',
    'followUpWeeks': '{n} weeks',
    'followUpHint': 'Touch-ups usually return every 3–4 weeks.',
    // A home notebook's care cycle, completed in one tap.
    'cycleTitle': 'Care done today',
    'cycleDone': 'Done — next {date}',
    'cycleNeedsInterval': 'Add a repeat interval to schedule the next one.',
    // The distances a family counts in a row's own line.
    'readingPages': '{current} of {total} pages',
    'sessionOfTotal': 'Session {n} of {m}',
    // A journal's tags.
    'tagAll': 'All tags',
  },
  fa: {
    'search': 'جست‌وجو',
    'all': 'همهٔ وضعیت‌ها',
    'month': 'فیلتر ماه',
    'archive': 'بایگانی برگه',
    'archiveFilter': 'بایگانی',
    'archived': 'برگه‌های بایگانی‌شده',
    'active': 'برگه‌های فعال',
    'restore': 'بازگردانی برگه',
    'emptyHint': 'برای افزودن نخستین مورد، «{name}» را بزنید.',
    'archiveNotice': 'این برگه بایگانی شده است.',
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
    'nextAppointmentLine': 'نوبت بعدی {date}',
    'copyVisit': 'مراجعهٔ تازه با همین جزئیات',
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
    'pagesCount': '{count} {noun}',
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
    'returningClient': 'مشتری بازگشتی',
    'firstRecordedVisit': 'نخستین مراجعه',
    'earlierVisits': '{n} مراجعهٔ پیشین',
    'lastSeen': 'آخرین {date}',
    'sessionNumber': 'جلسهٔ {n}',
    'buildingOn': 'در ادامهٔ {date}',
    'firstSession': 'نخستین جلسهٔ این دوره',
    'lastTime': 'بار پیشین {date}',
    'firstEntry': 'نخستین نوشتهٔ این دفتر',
    'journalQuiet': 'با امروز شروع کنید؛ بقیه می‌تواند بماند.',
    'lentTo': 'امانت به {name}',
    'finishedOn': 'پایان {date}',
    'startedOn': 'شروع {date}',
    'orderTotalLine': 'مجموع {amount}',
    'orderPaidLine': 'پرداخت‌شده {amount}',
    'orderBalanceLine': 'مانده {amount}',
    'balanceOf': 'مانده {amount}',
    'settlementTitle': 'پرداخت و مانده',
    'settlementNoTotal': 'مبلغ کل ثبت نشده',
    'settlementUnpriced': 'اقلام بدون قیمت',
    'settlementNothingPaid': 'پرداختی ثبت نشده',
    'settlementPartial': 'پرداخت جزئی',
    'settlementSettled': 'تسویه شد',
    'settlementOverpaid': 'بیش‌پرداخت',
    'settlementAwaiting': 'پرداخت ناتمام',
    'settlementNoTotalHint': 'برای دیدن مانده، اقلام یا مبلغ کل را ثبت کنید.',
    'settlementUnpricedHint': 'قلمی از اقلام تعداد یا قیمت ندارد.',
    'settlementTotalLabel': 'مجموع',
    'settlementPaidLabel': 'پرداخت‌شده',
    'settlementBalanceLabel': 'مانده',
    'settlementOverpaidBy': 'بیش‌پرداخت',
    'settlementDeposit': 'بیعانه {amount}',
    'settlementPayments': '{n} پرداخت {amount}',
    'settlementPaymentsOne': '۱ پرداخت {amount}',
    'settlementPaymentsCount': '{n} پرداخت',
    'settlementPaymentsCountOne': '۱ پرداخت',
    'settlementFromItems': 'از مجموع {n} قلم',
    'settlementFromItemsOne': 'از مجموع ۱ قلم',
    'settlementManualTotal': 'مبلغ دستی',
    'settlementAgreedAmount': 'مبلغ توافق‌شده',
    'settlementEdit': 'ویرایش پرداخت‌ها',
    'rowNotPaid': 'پرداخت نشده',
    'rowOverpaid': 'بیش‌پرداخت {amount}',
    'weekOf': 'هفتهٔ {date}',
    'lastWeek': 'هفتهٔ پیشین',
    'weekStripNote': 'نوشته‌های این هفته',
    'visitNumber': 'مراجعهٔ {n}',
    'lastVisitMark': 'آخرین مراجعه',
    'tileLatest': 'تازه‌ترین {date}',
    'tileNext': 'بعدی {date}',
    'tileOpen': '{n} باز',
    'tileOverdue': '{n} گذشته',
    'tileReading': '{n} در حال خواندن',
    'weekday1': 'د',
    'weekday2': 'س',
    'weekday3': 'چ',
    'weekday4': 'پ',
    'weekday5': 'ج',
    'weekday6': 'ش',
    'weekday7': 'ی',
    'weekdayFull1': 'دوشنبه',
    'weekdayFull2': 'سه‌شنبه',
    'weekdayFull3': 'چهارشنبه',
    'weekdayFull4': 'پنج‌شنبه',
    'weekdayFull5': 'جمعه',
    'weekdayFull6': 'شنبه',
    'weekdayFull7': 'یکشنبه',
    'stateDone': 'انجام شد',
    'stateStarted': 'شروع شده',
    'stateWaiting': 'شروع نشده',
    'more': 'بیشتر',
    'viewList': 'فهرست',
    'viewCalendar': 'تقویم',
    'viewBoard': 'تخته',
    'viewPlaces': 'بر اساس محل',
    'metricOpen': 'باز',
    'metricOverdue': 'گذشته',
    'metricUpcoming': 'پیش‌رو',
    'metricDueSoon': 'همین هفته',
    'metricThisMonth': 'این ماه',
    'metricStreak': 'روز پیوسته',
    'metricReading': 'در حال خواندن',
    'metricToRead': 'برای خواندن',
    'metricFinished': 'تمام‌شده',
    'metricOwing': 'مانده',
    'metricCompletion': '{n}٪ کامل',
    'calendarToday': 'امروز',
    'calendarEmpty': 'در این روز چیزی نیست.',
    'calendarCount': '{n} مورد در این روز',
    'calendarMore': 'برای دیدن برگه‌ها روزی را انتخاب کنید.',
    'reviewTitle': 'این ماه',
    'reviewEntries': '{n} نوشته',
    'reviewMoodTop': 'بیشتر {mood}',
    'reviewMoodNone': 'هنوز حال‌وهوایی ثبت نشده',
    'reviewTags': 'برچسب‌ها',
    'moodLabel': 'حال‌وهوا',
    'reminderTitle': 'یادآور',
    'reminderOn': 'یادآوری کن',
    'remindLeadAt': 'سر وقت',
    'remindLeadHour': '۱ ساعت قبل‌تر',
    'remindLeadDay': '۱ روز قبل‌تر',
    'reminderRings': 'هشدار {when}',
    'shareRecord': 'هم‌رسانی این برگه',
    'shareTitle': 'هم‌رسانی برگه',
    'shareCopy': 'رونوشت متن',
    'shareSend': 'هم‌رسانی',
    'shareCopied': 'رونوشت شد.',
    'hideAmounts': 'پنهان‌کردن مبالغ',
    'showAmounts': 'نمایش مبالغ',
    'templateCustomize': 'سفارشی‌سازی',
    'templateSettings': 'سفارشی‌کردن دفتر',
    'templateSettingsNote':
        'فیلدی را خاموش کنید تا دیگر پرسیده نشود؛ فیلد خودتان را بسازید تا چیزهایی را نگه دارید که دفتر آماده برایشان جایی ندارد.',
    'templateFields': 'فیلدها',
    'templateRequired': 'برای ذخیره لازم است',
    'templateMyFields': 'فیلدهای خودم',
    'templateAddField': 'افزودن فیلد خودم',
    'templateFieldName': 'نام فیلد (انگلیسی)',
    'templateFieldNameFa': 'نام فیلد (فارسی)',
    'templateFieldType': 'نوع پاسخ',
    'templateRemoveField': 'برداشتن فیلد',
    'templateSave': 'ذخیرهٔ تغییرها',
    'templateSaved': 'دفتر به‌روزرسانی شد.',
    'templateReset': 'بازگشت به پیش‌فرض',
    'templateResetDone': 'دفتر به حالت پیش‌فرض برگشت.',
    'templateDuplicate': 'ذخیره به‌عنوان دفتر خودم',
    'templateDuplicateName': 'نام دفتر (اختیاری)',
    'templateDuplicateDone': 'به دفترهای شما افزوده شد.',
    'galleryTitle': 'عکس‌ها',
    'galleryEmpty': 'هنوز عکسی به برگه‌ای اضافه نشده است.',
    'addPayment': 'ثبت پرداخت',
    'followUpTitle': 'مراجعهٔ بعدی',
    'followUpWeeks': '{n} هفته',
    'followUpHint': 'ترمیم‌ها معمولاً هر ۳ تا ۴ هفته برمی‌گردند.',
    'cycleTitle': 'مراقبت امروز انجام شد',
    'cycleDone': 'انجام شد — بعدی {date}',
    'cycleNeedsInterval': 'برای زمان‌بندیِ بعدی، بازهٔ تکرار را ثبت کنید.',
    'readingPages': 'صفحهٔ {current} از {total}',
    'sessionOfTotal': 'جلسهٔ {n} از {m}',
    'tagAll': 'همهٔ برچسب‌ها',
  },
);

Future<T?> _notebookPush<T>(BuildContext context, Widget page) {
  final solar = NexModuleCalendar.solarOf(context);
  // The page being opened carries the reader's hidden-amounts choice with
  // it, the same notifier and not a copy: one toggle above, one below, and
  // neither can disagree with the other.
  final visibility = _NotebookVisibility.of(context);
  return Navigator.of(context).push(
    NexPageRoute<T>(
      builder: (_) => NexModuleCalendar(
        solar: solar,
        child: visibility == null
            ? page
            : _NotebookVisibility(notifier: visibility, child: page),
      ),
    ),
  );
}

/// Whether the amounts of the notebook being read are hidden right now. A
/// session's choice, like the cheques' own: nothing is written, and every
/// notebook that shows no money never shows the toggle at all.
bool _notebookAmountsHidden(BuildContext context) =>
    _NotebookVisibility.of(context)?.value ?? false;

/// One money figure as the page shows it: masked to dots while the reader
/// has hidden amounts, and in whole tomans otherwise.
String _notebookMoneyText(BuildContext context, BigInt rial) =>
    _notebookAmountsHidden(context)
        ? '••••'
        : nexTomanText(rial, AppLocalizations.of(context));

/// The scope a notebook's hidden-amounts choice lives in. An
/// [InheritedNotifier] over one [ValueNotifier], so every money line on a
/// page repaints at once the moment the eye icon is tapped.
class _NotebookVisibility extends InheritedNotifier<ValueNotifier<bool>> {
  const _NotebookVisibility({super.notifier, required super.child});

  static ValueNotifier<bool>? of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_NotebookVisibility>()
          ?.notifier;
}

/// Wraps a notebook tree in the scope its toggle lives in. Rebuilt per page;
/// pushed pages re-provide the same notifier through [_notebookPush].
class _NotebookPrivacy extends StatefulWidget {
  const _NotebookPrivacy({required this.child});

  final Widget child;

  @override
  State<_NotebookPrivacy> createState() => _NotebookPrivacyState();
}

class _NotebookPrivacyState extends State<_NotebookPrivacy> {
  late final _hidden = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hidden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _NotebookVisibility(notifier: _hidden, child: widget.child);
}

/// The eye in a notebook's own app bar. Only where a notebook has money to
/// hide is it ever placed there; its tooltip says what it does.
Widget _notebookPrivacyButton(BuildContext context) {
  final words = notebookScreenStrings;
  final hidden = _notebookAmountsHidden(context);
  final notifier = _NotebookVisibility.of(context);
  return IconButton(
    key: const ValueKey('notebook-privacy'),
    tooltip: words(context, hidden ? 'showAmounts' : 'hideAmounts'),
    icon: Icon(
      hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
    onPressed: notifier == null ? null : () => notifier.value = !notifier.value,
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
    // One scope for the whole tree a notebook opens: the landing, its pages,
    // their editors and the sheets below them all read one toggle.
    return _NotebookPrivacy(
      child: templates.length == 1
          ? _NotebookPages(
              template: templates.single,
              store: store,
              kind: kind,
              sharedClients: sharedClients,
              title: title,
              // The hero's large line is the notebook's own count, read where
              // the records are: a module page opens on a real number, never
              // on its own name repeated in a larger size.
              hero: (
                icon: icon,
                moduleId: store.module,
                eyebrow: title,
                caption: strings(context, 'tagline'),
              ),
              hue: hue,
            )
          : _NotebookLanding(
              store: store,
              templates: templates,
              strings: strings,
              icon: icon,
              hue: hue,
              sharedClients: sharedClients,
              kind: kind,
              title: title,
            ),
    );
  }
}
