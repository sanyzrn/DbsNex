import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path_provider/path_provider.dart' show getTemporaryDirectory;

import '../../modules/module_api.dart';
import '../../platform/export_cache.dart' show discardPickedCopy;
import '../../platform/sharing.dart' show nexSendFileOut;
import '../../screens/camera_sheet.dart' show nexTakePhoto;
import '../photo_viewer.dart';

part 'notebook_editor.dart';
part 'notebook_editor_presentation.dart';
part 'notebook_editor_save.dart';
part 'notebook_clients.dart';
part 'notebook_clients_sheets.dart';
part 'notebook_csv.dart';
part 'notebook_fields.dart';
part 'notebook_landing.dart';
part 'notebook_pages.dart';
part 'notebook_states.dart';
part 'notebook_character.dart';
part 'notebook_overview.dart';
part 'notebook_recap.dart';
part 'notebook_settlement.dart';
part 'notebook_privacy.dart';
part 'notebook_summary.dart';
part 'notebook_reminders.dart';
part 'notebook_customize.dart';
part 'notebook_field_editor.dart';
part 'notebook_list.dart';
part 'notebook_editor_actions.dart';
part 'notebook_editor_flows.dart';
part 'notebook_order_tools.dart';
part 'notebook_gallery.dart';
part 'notebook_rhythm.dart';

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
    'sessionOfTotal': 'Session {n} of {total}',
    'sessionsRemaining': '{n} sessions remaining',
    'sessionsStreak': 'Attended {n} in a row',
    'nextSessionNew': 'Book the next session',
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
    // 2.9.18: the strip, the views, the person's own form.
    'viewList': 'List',
    'viewTimeline': 'Timeline',
    'undated': 'No date',
    'copySummary': 'Copy summary',
    'shareSummary': 'Share summary',
    'summaryCopied': 'Summary copied.',
    'summaryCopiedUnsaved': 'Summary copied (includes unsaved edits).',
    'summaryShareFailed': 'Could not share the summary.',
    // 2.9.18: the invoice of an order, the quick log of a payment or a
    // cost, the repeat of the last service, and the photo gallery.
    'shareInvoice': 'Share invoice',
    'invoiceShareFailed': 'Could not share the invoice.',
    'logPayment': 'Log payment',
    'logCost': 'Log cost',
    'photoGallery': 'Photo gallery',
    'photoGalleryEmpty': 'No photo is kept in this notebook yet.',
    'photoBefore': 'Before',
    'photoAfter': 'After',
    'repeatLast': 'Repeat last service',
    'visitPhotos': '{n} photos',
    'cycleBooked': 'Follow-up booked for {date}.',
    'rhythmTitle': 'Maintenance rhythm',
    'rhythmNext': 'Next due {date}',
    'rhythmNoDue': 'No due day yet — mark it done to book the next one.',
    'rhythmEvery': 'Every {n} {unit}',
    'rhythmUnset': 'Set how often it repeats to keep it on a rhythm.',
    'rhythmTimes': 'Completed {n} times',
    'rhythmDoneToday': 'Done today',
    'rhythmDoneMarked': 'Marked done for today — save to keep the update.',
    'rhythmWarranty': 'Warranty until {date}',
    'hideAmounts': 'Hide amounts',
    'showAmounts': 'Show amounts',
    'amountHidden': 'Amount hidden',
    'recordMissing': 'This page is no longer here.',
    'reminder': 'Automatic reminder',
    'reminderAutoNote': 'Follows this page’s date and time when saved.',
    'reminderOff': 'Off',
    'reminderRings': 'Rings {when}',
    'reminderRingsFor': '{label}: rings {when}',
    'reminderNeedFuture':
        'Add a future date on this page to arm this reminder.',
    'reminderWillReplaceCustom':
        'Saving will replace the custom reminder to avoid duplicate alerts.',
    'reminderCustomTitle': 'Custom date & time',
    'reminderCustomNote': 'One-time alarm at any date and time you pick.',
    'reminderCustomSetAt': 'Scheduled for {date} · {time}',
    'reminderCustomReplacedAuto': 'Custom reminder set. Automatic reminder turned off to avoid duplicates.',
    'reminderSetFailed': 'Reminder was not set. Check the future time and notification permission.',
    'customize': 'Customize form',
    'customizeTitle': 'Make this notebook yours',
    'customizeNote': 'Hide a field you never use, move what matters to the top, add one of your own. Records keep everything they already hold.',
    'addField': 'Add your own field',
    'editField': 'Edit field',
    'removeField': 'Remove field',
    'fieldLabelEn': 'Label (English)',
    'fieldLabelFa': 'Label (Persian)',
    'fieldKind': 'Kind of field',
    'fieldRequired': 'Required',
    'fieldDue': 'Counts as a due date',
    'fieldChoices': 'Choices',
    'addChoice': 'Add choice',
    'fieldLocked': 'The records need this one',
    'builtInField': 'Built-in',
    'ownField': 'Yours',
    'resetForm': 'Reset to the built-in form',
    'savePersonal': 'Save as my own notebook',
    'nameEn': 'Name (English)',
    'nameFa': 'Name (Persian)',
    'deleteNotebook': 'Delete this notebook',
    'deleteNotebookBody': 'Its {n} pages go with it.',
    'personalMark': 'Your own notebook',
    'fillRequired': 'Required',
    'choiceEmpty': 'Add at least one choice.',
    'save': 'Save',
    'cancel2': 'Cancel',
    'editAction': 'Edit',
    'moveToStage': 'Move to {stage}',
    'stageMoved': 'Moved to {stage}.',
    'rhythmUpdated': 'Marked done today — next due date updated.',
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
    'sessionOfTotal': 'جلسهٔ {n} از {total}',
    'sessionsRemaining': '{n} جلسه مانده',
    'sessionsStreak': '{n} جلسهٔ پیوسته با حضور',
    'nextSessionNew': 'ثبت جلسهٔ بعد',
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
    'viewTimeline': 'خط زمانی',
    'undated': 'بدون تاریخ',
    'copySummary': 'رونوشت خلاصه',
    'shareSummary': 'هم‌رسانی خلاصه',
    'summaryCopied': 'خلاصه رونوشت شد.',
    'summaryCopiedUnsaved': 'خلاصه رونوشت شد (شامل ویرایش‌های ذخیره‌نشده).',
    'summaryShareFailed': 'هم‌رسانی خلاصه انجام نشد.',
    'shareInvoice': 'هم‌رسانی فاکتور',
    'invoiceShareFailed': 'هم‌رسانی فاکتور انجام نشد.',
    'logPayment': 'ثبت پرداخت',
    'logCost': 'ثبت هزینه',
    'photoGallery': 'گالری عکس‌ها',
    'photoGalleryEmpty': 'هنوز عکسی در این دفتر نگه نشده است.',
    'photoBefore': 'قبل',
    'photoAfter': 'بعد',
    'repeatLast': 'تکرار آخرین خدمت',
    'visitPhotos': '{n} عکس',
    'cycleBooked': 'نوبتِ بعدی برای {date} ثبت شد.',
    'rhythmTitle': 'ریتم نگهداری',
    'rhythmNext': 'موعد بعدی {date}',
    'rhythmNoDue':
        'هنوز موعدی ثبت نشده — با «امروز انجام شد» موعد بعدی را رزرو کنید.',
    'rhythmEvery': 'هر {n} {unit}',
    'rhythmUnset': 'برای ادامهٔ ریتم، فاصلهٔ تکرار را تعیین کنید.',
    'rhythmTimes': '{n} بار انجام شده',
    'rhythmDoneToday': 'امروز انجام شد',
    'rhythmDoneMarked':
        'برای امروز ثبت شد — برای نگهداری تغییر، ذخیره را بزنید.',
    'rhythmWarranty': 'گارانتی تا {date}',
    'hideAmounts': 'پنهان‌کردن مبالغ',
    'showAmounts': 'نمایش مبالغ',
    'amountHidden': 'مبلغ پنهان است',
    'recordMissing': 'این برگه دیگر اینجا نیست.',
    'reminder': 'یادآوری خودکار',
    'reminderAutoNote': 'با ذخیره، روی تاریخ و ساعت همین برگه تنظیم می‌شود.',
    'reminderOff': 'خاموش',
    'reminderRings': 'زنگ می‌زند {when}',
    'reminderRingsFor': '{label}: زنگ می‌زند {when}',
    'reminderNeedFuture': 'برای فعال شدن، تاریخ آینده در این برگه ثبت کنید.',
    'reminderWillReplaceCustom':
        'با ذخیره، جایگزین یادآوری دلخواه می‌شود تا اعلان تکراری نگیرید.',
    'reminderCustomTitle': 'تاریخ و ساعت دلخواه',
    'reminderCustomNote': 'یک زنگ مستقل در هر تاریخ و ساعتی که انتخاب کنید.',
    'reminderCustomSetAt': 'تنظیم‌شده برای {date} · {time}',
    'reminderCustomReplacedAuto': 'یادآوری دلخواه تنظیم شد؛ یادآوری خودکار برای جلوگیری از تکرار خاموش شد.',
    'reminderSetFailed':
        'یادآوری تنظیم نشد؛ زمان آینده و مجوز اعلان را بررسی کنید.',
    'customize': 'شخصی‌سازی فرم',
    'customizeTitle': 'این دفتر را خودت کن',
    'customizeNote': 'فیلدی را که استفاده نمی‌کنی پنهان کن، مهم‌ترها را بالا ببر، فیلد خودت را بیفزا. آنچه برگه‌ها دارند می‌ماند.',
    'addField': 'افزودن فیلد دلخواه',
    'editField': 'ویرایش فیلد',
    'removeField': 'برداشتن فیلد',
    'fieldLabelEn': 'برچسب (انگلیسی)',
    'fieldLabelFa': 'برچسب (فارسی)',
    'fieldKind': 'نوع فیلد',
    'fieldRequired': 'ضروری',
    'fieldDue': 'به‌عنوان موعد',
    'fieldChoices': 'گزینه‌ها',
    'addChoice': 'افزودن گزینه',
    'fieldLocked': 'برگه‌ها به این نیاز دارند',
    'builtInField': 'اصلی',
    'ownField': 'دلخواه',
    'resetForm': 'بازگشت به فرم اصلی',
    'savePersonal': 'به‌عنوان دفتر خودم ذخیره کن',
    'nameEn': 'نام (انگلیسی)',
    'nameFa': 'نام (فارسی)',
    'deleteNotebook': 'حذف این دفتر',
    'deleteNotebookBody': '«{n}» برگه‌اش هم با آن می‌رود.',
    'personalMark': 'دفتر خودت',
    'fillRequired': 'ضروری',
    'choiceEmpty': 'دست‌کم یک گزینه بیفزا.',
    'save': 'ذخیره',
    'cancel2': 'انصراف',
    'editAction': 'ویرایش',
    'moveToStage': 'انتقال به {stage}',
    'stageMoved': 'به مرحلهٔ «{stage}» منتقل شد.',
    'rhythmUpdated': 'برای امروز ثبت شد و موعد بعدی به‌روزرسانی شد.',
  },
);

Future<T?> _notebookPush<T>(BuildContext context, Widget page) {
  final solar = NexModuleCalendar.solarOf(context);
  // The privacy a notebook screen chose travels with the pages it opens —
  // an editor pushed from a list that hides amounts hides them too, and
  // turning it back on there is the same one tap it is on the list.
  final privacy = NotebookVisibility.of(context);
  return Navigator.of(context).push(
    NexPageRoute<T>(
      builder: (_) => NexModuleCalendar(
        solar: solar,
        child: privacy == null
            ? page
            : NotebookVisibility(notifier: privacy, child: page),
      ),
    ),
  );
}

class NotebookScreen extends StatefulWidget {
  const NotebookScreen({
    super.key,
    required this.store,
    required this.templates,
    required this.strings,
    required this.icon,
    this.sharedClients = false,
    this.kind = 'page',
    this.hue = NexHue.slate,
    this.openTemplate,
    this.openRecord,
    this.initialStatus,
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final NexModuleStrings strings;
  final IconData icon;
  final bool sharedClients;
  final String kind;
  final NexHue hue;
  final String? openTemplate;
  final String? openRecord;
  final String? initialStatus;

  @override
  State<NotebookScreen> createState() => _NotebookScreenState();
}

class _NotebookScreenState extends State<NotebookScreen> {
  late Future<List<NotebookTemplate>> _templates;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    _templates = _load();
    // A form saved or a notebook made one's own while another screen of this
    // module was open is what this screen rebuilds on, so the landing and
    // the lists always show the templates as they now are.
    _changes = widget.store.changes.listen((_) {
      if (!mounted) return;
      final templates = _load();
      setState(() {
        _templates = templates;
      });
    });
  }

  @override
  void didUpdateWidget(NotebookScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store ||
        oldWidget.templates != widget.templates) {
      _templates = _load();
    }
  }

  Future<List<NotebookTemplate>> _load() =>
      notebookEffectiveTemplates(widget.templates, widget.store);

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.strings(context, 'title');
    return _NotebookPrivacy(
      child: FutureBuilder<List<NotebookTemplate>>(
        future: _templates,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _NotebookFailure(onRetry: _reload);
          final effective = snapshot.data;
          if (effective == null) return const _NotebookLoading();
          // A module's own home opening this shelf at one notebook: that
          // notebook's pages, the same way the landing opens them — no hero,
          // the arrangement and every shared reading kept as they were.
          final deep = widget.openTemplate == null
              ? null
              : effective
                    .where((template) => template.key == widget.openTemplate)
                    .firstOrNull;
          if (deep != null) {
            return _NotebookPages(
              template: deep,
              builtIn: widget.templates,
              store: widget.store,
              kind: widget.kind,
              sharedClients: widget.sharedClients,
              title: effective.length == 1 ? title : null,
              openRecord: widget.openRecord,
              initialStatus: widget.initialStatus,
              hero: effective.length == 1
                  ? (
                      icon: widget.icon,
                      moduleId: widget.store.notebookFamilyModule,
                      eyebrow: title,
                      caption: widget.strings(context, 'tagline'),
                    )
                  : null,
              hue: widget.hue,
            );
          }
          if (effective.length == 1) {
            return _NotebookPages(
              template: effective.single,
              builtIn: widget.templates,
              store: widget.store,
              kind: widget.kind,
              sharedClients: widget.sharedClients,
              title: title,
              // The hero's large line is the notebook's own count, read where the
              // records are: a module page opens on a real number, never on its
              // own name repeated in a larger size.
              hero: (
                icon: widget.icon,
                moduleId: widget.store.notebookFamilyModule,
                eyebrow: title,
                caption: widget.strings(context, 'tagline'),
              ),
              hue: widget.hue,
            );
          }
          return _NotebookLanding(
            store: widget.store,
            templates: effective,
            builtIn: widget.templates,
            strings: widget.strings,
            icon: widget.icon,
            hue: widget.hue,
            sharedClients: widget.sharedClients,
            kind: widget.kind,
            title: title,
          );
        },
      ),
    );
  }

  void _reload() {
    if (!mounted) return;
    final templates = _load();
    setState(() {
      _templates = templates;
    });
  }
}
