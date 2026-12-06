import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'occasion_reminders.dart';
import 'occasions_screen.dart';
import 'occasions_shared.dart';

/// Birthdays and occasions — dates that matter, kept in the calendar they
/// are celebrated in. A Jalali date returns on the same Jalali day every
/// year, a Gregorian date on its Gregorian day; the countdown, the greeting
/// to copy and the optional reminder follow from that. Nothing is sent for
/// anyone, and no contact or calendar is read.
class OccasionsModule extends NexStoredModule {
  const OccasionsModule();

  @override
  String get id => 'occasions';

  @override
  IconData get icon => Icons.cake_outlined;

  @override
  NexHue get hue => NexHue.rose;

  @override
  NexModuleStrings get strings => occasionsStrings;

  @override
  Widget screen(NexModuleStore store) => OccasionsScreen(store: store);

  /// As Nex starts and returns: every date's alarms are made again, so a
  /// birthday keeps ringing year after year without this screen being
  /// opened (2.4.0).
  @override
  Future<void> keepUp(NexModuleStore store, AppLocalizations l10n) =>
      renewOccasionReminders(store, l10n);

  @override
  Future<ModuleGlance?> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) => occasionsGlance(store, l10n, now);

  @override
  Future<List<ModuleDue>> dues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
  ) async =>
      OccasionsShared.fromRecords(await store.list('occasion'))
          .duesBetween(from, to);
}

const occasionsStrings = NexModuleStrings(
  en: {
    'title': 'Birthdays & occasions',
    'tagline': 'Dates that matter, in the calendar you keep them in',
    'about':
        'Birthdays, anniversaries and other dates you do not want to miss. '
        'A Jalali date returns on the same Jalali day every year and a '
        'Gregorian one on its Gregorian day. A countdown, a greeting to '
        'copy and an optional reminder — nothing is sent for you.',
    'point1': 'Each date repeats in its own calendar',
    'point2': 'Countdown to the next one',
    'point3': 'A greeting ready to copy',
    'point4': 'Reminders only if you ask',

    'empty': 'No dates yet. Add a birthday or an anniversary.',
    'add': 'Add an occasion',
    'moreDetails': 'Year, note and reminder',
    'moreDetailsHint':
        'The year gives an age; a reminder nudges you ahead. All optional.',
    'heroEyebrow': 'Next up',
    'heroToday': '{n} today',
    'heroNext': 'Next in {n} days',
    'heroNone': 'Nothing coming up',
    'heroWeek': '{n} this week',
    'sectionToday': 'Today',
    'sectionWeek': 'In the next 7 days',
    'sectionMonth': 'In the next 30 days',
    'sectionLater': 'Later',
    'sectionFix': 'Needs a date',
    'sectionArchived': 'Archived',
    'showArchived': 'Archived ({n})',
    'hideArchived': 'Hide archived',
    'today': 'Today',
    'tomorrow': 'Tomorrow',
    'inDays': 'in {n} days',
    'turns': 'turns {n}',
    'yearN': 'year {n}',
    'untitled': 'Untitled',
    'fixDate': 'Choose a day and month for this one.',
    'muted': 'Muted',
    'kindBirthday': 'Birthday',
    'kindAnniversary': 'Anniversary',
    'kindMemorial': 'Remembrance',
    'kindOther': 'Other',

    'newOccasion': 'New occasion',
    'editOccasion': 'Edit occasion',
    'kindLabel': 'What is it',
    'titleLabel': 'Name or title',
    'titleHint': 'For example: Sara\'s birthday',
    'titleRequired': 'Give it a name first.',
    'calendarLabel': 'Repeats every year in',
    'jalali': 'Jalali',
    'gregorian': 'Gregorian',
    'dayLabel': 'Day',
    'monthLabel': 'Month',
    'yearLabel': 'Year',
    'yearUnknown': 'I do not know the year',
    'pickDate': 'Pick from the calendar',
    'dayInvalid': 'That day does not exist in this month.',
    'yearInvalid': 'Write the year as a number.',
    'yearFuture': 'That year has not come yet.',
    'yearDayInvalid': 'That day did not exist in that year.',
    'leapTitle': 'In years without this day',
    'repeatAnnually': 'Repeat every year',
    'eventYear': 'Event year',
    'sectionPast': 'Past dates',
    'filterMonth': 'Browse by month',
    'emptyMonth': 'No occasions in this month.',
    'pastOccasion': 'Past',
    'leapLast': 'Use the last day of the month',
    'leapNext': 'Use the first day of the next month',
    'noteLabel': 'Note or gift ideas',
    'noteHint': 'Optional',
    'remindLabel': 'Remind me',
    'remindOnDay': 'Only on the day',
    'remindOneBefore': '1 day before',
    'remindThreeBefore': '3 days before',
    'remindWeekBefore': 'A week before',
    'remindTwoBefore': '2 weeks before',
    'remindMonthBefore': '30 days before',
    'remindAt': 'At {time}',
    'remindNote':
        'It rings on the day too, and keeps itself up to date every year. '
        'Nothing is sent to anyone.',
    'notifBodyToday': 'Today{age}. A greeting is ready in Nex.',
    'notifBodyTomorrow': 'Tomorrow{age}.',
    'notifBodyDays': 'In {n} days{age}.',
    'notifAge': ' — {what}',
    'remindFailed':
        'Saved, but the reminder could not be set. Check the notification '
        'permission.',
    'notifToday': '{name} is today.',
    'notifTomorrow': '{name} is tomorrow.',
    'notifDays': '{name} is in {n} days.',
    'notifNeutral': 'A date you keep is coming up. Open Nex.',
    'save': 'Save',

    'nextLabel': 'Next',
    'repeatsOn': 'Repeats every year on {date} in the {calendar} calendar.',
    'bothCalendars': 'Jalali: {a} · Gregorian: {b}',
    'reminderOff': 'No reminder.',
    'reminderOn': 'Reminder {when}, at {time}.',
    'reminderBoth': 'Reminder {when} and on the day, at {time}.',
    'reminderWhenToday': 'on the day',
    'reminderWhenDays': '{n} days before',
    'reminderMuted': 'Muted: no reminder.',
    'greetingTitle': 'Greeting',
    'copyGreeting': 'Copy greeting',
    'shareGreeting': 'Share',
    'greetingCopied': 'Greeting copied.',
    'greetBirthday': 'Happy birthday! Wishing you a wonderful year ahead.',
    'greetAnniversary': 'Happy anniversary! Here is to many more happy years.',
    'greetMemorial': 'Thinking of you today, and remembering together.',
    'greetOther': 'Thinking of you today.',
    'greetBirthday2':
        'Happy birthday! I hope this year brings you everything you have '
        'been hoping for.',
    'greetBirthday3':
        'Another year of you — the world is luckier for it. Happy birthday!',
    'greetAnniversary2':
        'Happy anniversary! May your love keep growing, year after year.',
    'greetAnniversary3':
        'Here is to another year together, and to all the good ones still '
        'to come.',
    'greetMemorial2': 'Remembering with you today. Their memory lives on.',
    'greetMemorial3': 'Thinking of you, and of them, today — with love.',
    'greetOther2': 'Wishing you a lovely day today!',
    'greetOther3': 'Thinking of you on this special day.',
    'anotherGreeting': 'Another',
    'heroTodayEyebrow': 'Today 🎉',
    'ringDay': 'day',
    'ringDays': 'days',
    'kept': 'Kept in the {calendar} calendar',
    'edit': 'Edit',
    'favorite': 'Mark as important',
    'unfavorite': 'Remove from important',
    'mute': 'Mute reminders',
    'unmute': 'Unmute',
    'archive': 'Archive',
    'unarchive': 'Unarchive',
    'delete': 'Delete',
    'deleted': 'Deleted',
    'undo': 'Undo',
    'saveError': 'Could not save. Try again.',
    'loadError': 'Could not load your dates.',
    'retry': 'Retry',
    'keepEditing': 'Keep editing',
    'discard': 'Discard',
    'discardTitle': 'Leave without saving?',
    'discardBody': 'What you wrote here has not been saved.',
    'more': 'More',
    'invalidTitle': 'This date is not complete',
    'glanceEmpty': 'Add a birthday or a date that matters',
    'glanceThisMonth': 'In the next 30 days',
    'glancePrivate': 'A date you keep is coming up',
    'search': 'Search',
    'searchHint': 'Find a date by name',
    'noResults': 'No dates match {query}',
    'duplicateTitle': 'Already kept?',
    'duplicateBody': '{name} keeps this same day.',
    'duplicateKeep': 'Save anyway',
  },
  fa: {
    'title': 'تولدها و مناسبت‌ها',
    'tagline': 'تاریخ‌های مهم، در تقویمی که نگهشان می‌دارید',
    'about':
        'تولد، سالگرد و تاریخ‌های دیگری که نمی‌خواهید از دستشان بدهید. '
        'تاریخ شمسی هر سال در همان روز شمسی برمی‌گردد و تاریخ میلادی در '
        'روز میلادی خودش. شمارش معکوس، یک پیام تبریک آمادهٔ کپی و یادآوریِ '
        'اختیاری — چیزی به‌جای شما فرستاده نمی‌شود.',
    'point1': 'هر تاریخ در تقویم خودش تکرار می‌شود',
    'point2': 'شمارش معکوس تا بعدی',
    'point3': 'پیام تبریک آمادهٔ کپی',
    'point4': 'یادآوری فقط اگر بخواهید',

    'empty': 'هنوز تاریخی ثبت نشده. یک تولد یا سالگرد اضافه کنید.',
    'add': 'افزودن مناسبت',
    'moreDetails': 'سال، یادداشت و یادآوری',
    'moreDetailsHint':
        'سال، سن را نشان می‌دهد؛ یادآوری از پیش خبر می‌دهد. همه اختیاری است.',
    'heroEyebrow': 'نزدیک‌ترین مناسبت',
    'heroToday': '{n} مورد امروز',
    'heroNext': 'بعدی {n} روز دیگر',
    'heroNone': 'چیزی در پیش نیست',
    'heroWeek': '{n} مورد این هفته',
    'sectionToday': 'امروز',
    'sectionWeek': '۷ روز آینده',
    'sectionMonth': '۳۰ روز آینده',
    'sectionLater': 'بعدتر',
    'sectionFix': 'تاریخ ندارد',
    'sectionArchived': 'بایگانی',
    'showArchived': 'بایگانی ({n})',
    'hideArchived': 'پنهان‌کردن بایگانی',
    'today': 'امروز',
    'tomorrow': 'فردا',
    'inDays': '{n} روز دیگر',
    'turns': '{n} ساله می‌شود',
    'yearN': 'سال {n}',
    'untitled': 'بدون نام',
    'fixDate': 'برای این مورد روز و ماه را انتخاب کنید.',
    'muted': 'بی‌صدا',
    'kindBirthday': 'تولد',
    'kindAnniversary': 'سالگرد',
    'kindMemorial': 'یادبود',
    'kindOther': 'دیگر',

    'newOccasion': 'مناسبت تازه',
    'editOccasion': 'ویرایش مناسبت',
    'kindLabel': 'چه مناسبتی است',
    'titleLabel': 'نام یا عنوان',
    'titleHint': 'مثلاً: تولد سارا',
    'titleRequired': 'اول یک نام بدهید.',
    'calendarLabel': 'هر سال در تقویم',
    'jalali': 'شمسی',
    'gregorian': 'میلادی',
    'dayLabel': 'روز',
    'monthLabel': 'ماه',
    'yearLabel': 'سال',
    'yearUnknown': 'سالش را نمی‌دانم',
    'pickDate': 'انتخاب از تقویم',
    'dayInvalid': 'این روز در این ماه وجود ندارد.',
    'yearInvalid': 'سال را به شکل عدد بنویسید.',
    'yearFuture': 'آن سال هنوز نرسیده است.',
    'yearDayInvalid': 'این روز در آن سال وجود نداشت.',
    'leapTitle': 'در سال‌هایی که این روز نیست',
    'repeatAnnually': 'تکرار هر سال',
    'eventYear': 'سال رویداد',
    'sectionPast': 'تاریخ‌های گذشته',
    'filterMonth': 'مرور بر اساس ماه',
    'emptyMonth': 'در این ماه مناسبتی ثبت نشده است.',
    'pastOccasion': 'گذشته',
    'leapLast': 'آخرین روز ماه',
    'leapNext': 'اولین روز ماه بعد',
    'noteLabel': 'یادداشت یا ایدهٔ هدیه',
    'noteHint': 'اختیاری',
    'remindLabel': 'یادآوری',
    'remindOnDay': 'فقط خود روز',
    'remindOneBefore': '۱ روز قبل',
    'remindThreeBefore': '۳ روز قبل',
    'remindWeekBefore': 'یک هفته قبل',
    'remindTwoBefore': 'دو هفته قبل',
    'remindMonthBefore': '۳۰ روز قبل',
    'remindAt': 'ساعت {time}',
    'remindNote':
        'در خود روز هم زنگ می‌خورد و هر سال خودش به‌روز می‌ماند. چیزی برای '
        'کسی فرستاده نمی‌شود.',
    'notifBodyToday': 'امروز است{age}. پیام تبریکش در نکس آماده است.',
    'notifBodyTomorrow': 'فردا است{age}.',
    'notifBodyDays': '{n} روز دیگر است{age}.',
    'notifAge': ' — {what}',
    'remindFailed':
        'ذخیره شد، اما یادآوری تنظیم نشد. مجوز اعلان را بررسی کنید.',
    'notifToday': '{name} امروز است.',
    'notifTomorrow': '{name} فردا است.',
    'notifDays': '{name} {n} روز دیگر است.',
    'notifNeutral': 'تاریخی که نگه داشته‌اید نزدیک است. نکس را باز کنید.',
    'save': 'ذخیره',

    'nextLabel': 'بعدی',
    'repeatsOn': 'هر سال در {date} تکرار می‌شود، در تقویم {calendar}.',
    'bothCalendars': 'شمسی: {a} · میلادی: {b}',
    'reminderOff': 'یادآوری ندارد.',
    'reminderOn': 'یادآوری {when}، ساعت {time}.',
    'reminderBoth': 'یادآوری {when} و در خود روز، ساعت {time}.',
    'reminderWhenToday': 'در خود روز',
    'reminderWhenDays': '{n} روز قبل',
    'reminderMuted': 'بی‌صدا: بدون یادآوری.',
    'greetingTitle': 'پیام تبریک',
    'copyGreeting': 'کپی پیام',
    'shareGreeting': 'ارسال',
    'greetingCopied': 'پیام کپی شد.',
    'greetBirthday': 'تولدت مبارک! سالی پر از شادی و سلامتی برایت آرزو می‌کنم.',
    'greetAnniversary': 'سالگردتان مبارک! آرزوی سال‌های بسیار شاد دیگر.',
    'greetMemorial': 'امروز به یاد شما هستم و با شما همراهم.',
    'greetOther': 'امروز به یادت هستم.',
    'greetBirthday2':
        'تولدت مبارک عزیزم! امیدوارم امسال همه‌چیز همون‌طوری بشه که دلت '
        'می‌خواد.',
    'greetBirthday3':
        'یه سال دیگه پر از خنده، آرامش و آرزوهای برآورده. تولدت مبارک!',
    'greetAnniversary2':
        'سالگردتون مبارک! عشقتون همیشه همین‌قدر گرم و پایدار بمونه.',
    'greetAnniversary3':
        'یه سال دیگه کنار هم؛ به سال‌های قشنگ‌تری که در پیشه. مبارک باشه!',
    'greetMemorial2': 'یادش همیشه گرامی. امروز به یادش هستم.',
    'greetMemorial3': 'امروز با تمام وجود به یادش هستم؛ روحش شاد.',
    'greetOther2': 'روزت مبارک! امیدوارم روز قشنگی داشته باشی.',
    'greetOther3': 'به مناسبت امروز، بهترین‌ها رو برات آرزو می‌کنم.',
    'anotherGreeting': 'یکی دیگر',
    'heroTodayEyebrow': 'امروز 🎉',
    'ringDay': 'روز',
    'ringDays': 'روز',
    'kept': 'در تقویم {calendar}',
    'edit': 'ویرایش',
    'favorite': 'مهم کردن',
    'unfavorite': 'برداشتن علامت مهم',
    'mute': 'بی‌صدا کردن یادآوری',
    'unmute': 'برگرداندن صدا',
    'archive': 'بایگانی',
    'unarchive': 'خروج از بایگانی',
    'delete': 'حذف',
    'deleted': 'حذف شد',
    'undo': 'بازگردانی',
    'saveError': 'ذخیره نشد. دوباره تلاش کنید.',
    'loadError': 'تاریخ‌ها خوانده نشد.',
    'retry': 'تلاش دوباره',
    'keepEditing': 'ادامهٔ ویرایش',
    'discard': 'دور انداختن',
    'discardTitle': 'بدون ذخیره بیرون می‌روید؟',
    'discardBody': 'آنچه این‌جا نوشتید ذخیره نشده است.',
    'more': 'بیشتر',
    'invalidTitle': 'این تاریخ کامل نیست',
    'glanceEmpty': 'یک تولد یا تاریخ مهم اضافه کنید',
    'glanceThisMonth': 'در ۳۰ روز آینده',
    'glancePrivate': 'تاریخی که نگه داشته‌اید نزدیک است',
    'search': 'جست‌وجو',
    'searchHint': 'یافتن تاریخ با نام',
    'noResults': 'تاریخی مطابق {query} پیدا نشد',
    'duplicateTitle': 'قبلاً ثبت شده؟',
    'duplicateBody': '«{name}» همین روز را نگه می‌دارد.',
    'duplicateKeep': 'به هر حال ذخیره کن',
  },
);
