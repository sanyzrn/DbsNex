// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get homeFoldersLabel => 'فولدرها';

  @override
  String get homeContentType => 'نوع محتوا';

  @override
  String get homeFolderRemove => 'خروج از پوشه';

  @override
  String get homeFolderCreate => 'ساخت پوشهٔ جدید';

  @override
  String get homeFolderName => 'نام پوشه';

  @override
  String get homeFolderFailed =>
      'پوشه تغییر نکرد. انتخاب را بررسی و دوباره تلاش کنید.';

  @override
  String get homeFolderExisting => 'افزودن به پوشهٔ موجود';

  @override
  String get homeFolderAdd => 'افزودن به پوشه';

  @override
  String get homeFolderMove => 'انتقال به پوشه';

  @override
  String get homeFolderFind => 'جست‌وجوی پوشه';

  @override
  String get homeFolderNoMatch => 'پوشه‌ای پیدا نشد';

  @override
  String get homeFolderDeleted => 'پوشه حذف شد';

  @override
  String homeFolderChanged(String count) {
    return '$count مورد به‌دلیل تغییر بعدی برنگشت.';
  }

  @override
  String get homeFolderTime => 'مرتب‌سازی بر اساس زمان';

  @override
  String get homeFolderType => 'مرتب‌سازی بر اساس نوع';

  @override
  String get homeFolderEmpty => 'پوشه خالی است';

  @override
  String homeFolderMultiple(String count) {
    return '$count پوشه';
  }

  @override
  String homeFolderTrashSummary(
    String count,
    String archived,
    String scheduled,
  ) {
    return '$count به سطل زباله · $archived بایگانی‌شده · $scheduled زمان‌بندی‌شده';
  }

  @override
  String get homeFolderKeep => 'حفظ محتویات پوشه‌ها';

  @override
  String get homeFolderDeleteOnly => 'فقط حذف پوشه';

  @override
  String get homeFolderDeleteOnlyMany => 'فقط حذف پوشه‌ها';

  @override
  String get homeFolderKeepPins => 'همهٔ موارد و سنجاق‌هایشان حفظ می‌شوند.';

  @override
  String homeFolderKeepLoose(String count) {
    return 'حذف پوشه‌های انتخابی و انتقال $count یادداشت مستقل به سطل زباله.';
  }

  @override
  String get homeFolderDeleteAll => 'حذف پوشه و محتویات';

  @override
  String get homeFolderDeleteAllMany => 'حذف پوشه‌ها و محتویات';

  @override
  String homeFolderConfirmLoose(String count) {
    return 'پوشه‌ها حذف و $count یادداشت مستقل به سطل زباله منتقل شوند؟ محتویات پوشه‌ها حفظ می‌شوند.';
  }

  @override
  String get homeFolderLabel => 'پوشه';

  @override
  String homeFolderMoved(String count, String name) {
    return '$count مورد به «$name» منتقل شد.';
  }

  @override
  String homeFolderRemoved(String count, String name) {
    return '$count مورد از «$name» خارج شد.';
  }

  @override
  String homeFolderSkipped(String count) {
    return '$count مورد برنگشت.';
  }

  @override
  String get homeFolderItem => '۱ مورد';

  @override
  String homeFolderItems(String count) {
    return '$count مورد';
  }

  @override
  String homeFolderSelected(String picked, String total) {
    return '$picked از $total';
  }

  @override
  String get planAlarmUpdateFailed =>
      'تغییر ذخیره شد، اما تنظیم اعلان ناموفق بود.';

  @override
  String get planUndoExpired => 'زمان ارسال قبلی گذشته و واگرد ممکن نیست.';

  @override
  String planUndoSkipped(String count) {
    return 'واگرد $count مورد به دلیل تغییر یا خطا ممکن نبود.';
  }

  @override
  String get homeReadBrief => 'ادامهٔ مرور';

  @override
  String get settingsLandscape => 'چشم‌انداز';

  @override
  String get landscapeEnable => 'نمایش در خانه';

  @override
  String get landscapePreview => 'پیش‌نمایش تعاملی';

  @override
  String get homeDamavand => 'دماوند';

  @override
  String get homeTools => 'ابزارهای من';

  @override
  String homeDueCount(String count) {
    return '$count موعد';
  }

  @override
  String get homeHi => 'سلام';

  @override
  String get homeMorning => 'صبح بخیر';

  @override
  String get homeEvening => 'عصر بخیر';

  @override
  String get homeNight => 'شب بخیر';

  @override
  String get homeHey => 'درود';

  @override
  String get homeRefreshBrief => 'به‌روزرسانی مرور';

  @override
  String get planOccasionsTitle => 'تولدها و مناسبت‌ها';

  @override
  String get planOccasionsAbout =>
      'تولد، سالگرد و مناسبت‌های دلخواه با تاریخ شمسی و میلادی، محاسبهٔ سن و سالگرد، یادآوری زودهنگام و یادداشت هدیه‌ها.';

  @override
  String get reminderDailyShort => 'روزانه';

  @override
  String get libraryTagsHint => 'نام و رنگ برای آنچه دسته می‌کنید';

  @override
  String get libraryTrashHint => '۳۰ روز نگه داشته می‌شود';

  @override
  String libraryTagCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString برچسب',
      zero: 'هنوز برچسبی نیست',
    );
    return '$_temp0';
  }

  @override
  String libraryThreadCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString رشته',
      zero: 'هنوز رشته‌ای نیست',
    );
    return '$_temp0';
  }

  @override
  String libraryTrashCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت · ۳۰ روز نگه داشته می‌شود',
      zero: 'خالی',
    );
    return '$_temp0';
  }

  @override
  String get toolsSectionPrivate => 'خصوصی';

  @override
  String intelligenceStateOn(String provider) {
    return 'روشن — $provider';
  }

  @override
  String intelligenceAbilitiesOn(String count, String total) {
    return '$count از $total قابلیت فعال';
  }

  @override
  String get intelligenceStateOffShort => 'هیچ چیز از این گوشی بیرون نمی‌رود';

  @override
  String get languagePreviewTitle => 'این‌طور دیده می‌شود';

  @override
  String get languagePreviewNote =>
      'قبل از جمعه با صاحبخانه دربارهٔ شوفاژ تماس بگیرم';

  @override
  String get calendar => 'تقویم';

  @override
  String get calendarPersian => 'شمسی';

  @override
  String get calendarGregorian => 'میلادی';

  @override
  String get openSettings => 'بازکردن تنظیمات';

  @override
  String get chatNetworkError =>
      'ارتباط با سرویس برقرار نشد. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get chatTimeout =>
      'پاسخ سرویس بیش از حد طول کشید. پیام شما حفظ شده؛ دوباره تلاش کنید.';

  @override
  String get chatAuthError =>
      'سرویس اجازهٔ دسترسی نداد. کلید API و مجوز حساب را بررسی کنید.';

  @override
  String get chatRateLimited =>
      'محدودیت استفاده از سرویس رسیده است. کمی صبر کنید و دوباره تلاش کنید.';

  @override
  String get chatServiceError =>
      'سرویس موقتاً در دسترس نیست. بعداً دوباره تلاش کنید.';

  @override
  String get appTitle => 'Nex';

  @override
  String get capture => 'ثبت';

  @override
  String get captureHint => 'چی تو ذهنته؟';

  @override
  String get homeMenuLayout => 'نمای خانه';

  @override
  String get layoutTitle => 'نمای خانه';

  @override
  String get controlCenterDisplay => 'نمایش و اندازه کارت';

  @override
  String get controlCenterSections => 'بخش‌های خانه';

  @override
  String get controlCenterCustomizeHint => 'کنترل‌ها را مرتب یا پنهان کنید.';

  @override
  String get controlCenterReset => 'بازگردانی پیش‌فرض';

  @override
  String get controlCenterEmpty =>
      'کنترلی نمایش داده نمی‌شود. از تنظیمات ظاهر، نمای خانه را شخصی‌سازی کنید.';

  @override
  String get layoutSubtitle => 'چه چیزهایی بالای یادداشت‌ها دیده شوند.';

  @override
  String get layoutGreeting => 'خوش‌آمدگویی';

  @override
  String get layoutDaySummary => 'مرور';

  @override
  String get layoutSearchField => 'جعبهٔ جست‌وجو';

  @override
  String get layoutTagRow => 'نوار برچسب‌ها';

  @override
  String get layoutConsoleSections => 'اجزا';

  @override
  String get layoutRandomTheme => 'تم تصادفی';

  @override
  String get layoutShowSection => 'روی صفحه‌ی اصلی';

  @override
  String get layoutLookSection => 'نما';

  @override
  String chatAboutGroup(String label, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'دربارهٔ $label · $countString یادداشت';
  }

  @override
  String get groupActions => 'عملیات گروه';

  @override
  String get groupAsk => 'دربارهٔ این‌ها بپرس';

  @override
  String get groupDelete => 'حذف این گروه';

  @override
  String groupDeleteBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت به زباله‌دان می‌رود. از کتابخانه ← زباله‌دان می‌توانید برشان گردانید.';
  }

  @override
  String groupDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت حذف شد';
  }

  @override
  String get assistantVoiceGroup => 'چطور حرف بزند';

  @override
  String get assistantReachGroup => 'دسترسی‌ها';

  @override
  String get assistantAboutYouNote =>
      'این نام برای خطاب‌کردن شما همراه درخواست دستیار ارسال می‌شود؛ نام پروفایل روی دستگاه می‌ماند.';

  @override
  String get assistantAboutYouGroup => 'شخصی‌سازی';

  @override
  String get assistantProfileIntro =>
      'نامی که دستیار شما را با آن صدا می‌کند و شیوهٔ پاسخ‌دادنش را انتخاب کنید. معرفی کوتاه به بخش حافظه منتقل شده است.';

  @override
  String get assistantCallMe => 'شما را چه صدا کند؟';

  @override
  String get assistantCallMeHint => 'نامی که دوست دارید';

  @override
  String get assistantAboutMe => 'معرفی کوتاه';

  @override
  String get assistantAboutMeHint => 'دستیار چه چیزهایی دربارهٔ شما بداند؟';

  @override
  String get assistantResponseStyle => 'سبک پاسخ‌گویی';

  @override
  String get assistantStyleNatural => 'طبیعی';

  @override
  String get assistantStyleFriendly => 'دوستانه';

  @override
  String get assistantStyleFormal => 'رسمی';

  @override
  String get assistantStyleSerious => 'جدی';

  @override
  String get assistantStyleRomantic => 'عاشقانه';

  @override
  String get assistantStyleCustom => 'دلخواه';

  @override
  String get portraitTitle => 'پرترهٔ نوشتن شما';

  @override
  String get portraitSubtitle => 'برداشتی از اینکه چه و چطور می‌نویسید.';

  @override
  String portraitLocked(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت دیگر تا باز شدن پرتره',
    );
    return '$_temp0';
  }

  @override
  String portraitLockedDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '…و یادداشت در $countString روز دیگر.',
    );
    return '$_temp0';
  }

  @override
  String get portraitRhythm => 'کِی می‌نویسید';

  @override
  String get portraitMorning => 'صبح';

  @override
  String get portraitAfternoon => 'ظهر';

  @override
  String get portraitEvening => 'عصر';

  @override
  String get portraitNight => 'شب';

  @override
  String get portraitPeakMorning =>
      'سحرخیز نوشتن: بیشتر یادداشت‌هایتان پیش از ظهر نوشته می‌شوند.';

  @override
  String get portraitPeakAfternoon =>
      'بیشتر یادداشت‌هایتان بعدازظهر نوشته می‌شوند.';

  @override
  String get portraitPeakEvening =>
      'عصرنویس: بیشتر یادداشت‌هایتان بعد از ساعت پنج نوشته می‌شوند.';

  @override
  String get portraitPeakNight =>
      'شب‌زنده‌دار: بیشتر یادداشت‌هایتان بعد از ساعت ده شب نوشته می‌شوند.';

  @override
  String get portraitNotes => 'یادداشت';

  @override
  String get portraitActiveDays => 'روز فعال در ۳۰ روز اخیر';

  @override
  String get portraitTicked => 'موارد تیک‌خورده';

  @override
  String get portraitTopics => 'برچسب‌ها';

  @override
  String get portraitKinds => 'چه نگه می‌دارید';

  @override
  String get portraitWrite => 'پرترهٔ من را بنویس';

  @override
  String get portraitRewrite => 'دوباره بنویس';

  @override
  String portraitPrivacy(String count) {
    return 'برای نوشتن، نمونه‌ای از حداکثر $count یادداشت شما یک بار برای سرویس هوش مصنوعی فرستاده می‌شود.';
  }

  @override
  String get portraitNeedsAi =>
      'برای پرترهٔ نوشته‌شده، در تنظیمات ← هوش مصنوعی یک سرویس انتخاب کنید.';

  @override
  String get portraitWriting => 'در حال خواندن یادداشت‌ها…';

  @override
  String get portraitFailed => 'پرتره نوشته نشد. کمی بعد دوباره امتحان کنید.';

  @override
  String get portraitStrengths => 'نقاط قوت';

  @override
  String get portraitInvitation => 'یک پیشنهاد';

  @override
  String portraitWritten(String date, String count) {
    return 'نوشته‌شده در $date از روی $count یادداشت';
  }

  @override
  String get portraitDisclaimer =>
      'بازتابی از یادداشت‌هایتان، نه آزمون یا تشخیص.';

  @override
  String get portraitStreak => 'روز پیاپی';

  @override
  String get portraitLast30 => '۳۰ روز اخیر';

  @override
  String get portraitShape => 'نیم‌رخ شما';

  @override
  String portraitBestStreak(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'بلندترین رشته: $countString روز',
    );
    return '$_temp0';
  }

  @override
  String get disclosurePortrait => 'پرترهٔ نوشتن';

  @override
  String get settingsPersonalization => 'شخصی‌سازی';

  @override
  String get settingsUsingNex => 'کار با نکس';

  @override
  String get settingsPrivacyAndData => 'حریم خصوصی و داده‌ها';

  @override
  String get timelineScrollToTop => 'رفتن به بالای صفحه';

  @override
  String get homeProfileMenu => 'منوی نمایه';

  @override
  String get planRecurringItem => 'تکرارشونده';

  @override
  String get planRecurringItems => 'تکرارشونده';

  @override
  String get planScheduledNote => 'یادداشت زمان‌بندی‌شده';

  @override
  String get planScheduledNotes => 'یادداشت زمان‌بندی‌شده';

  @override
  String get planNoteReminder => 'یادآور یادداشت';

  @override
  String get planReminders => 'یادآورها';

  @override
  String get planArchiveReturn => 'بازگشت از بایگانی';

  @override
  String get planMoveOrSnooze => 'جابه‌جایی یا تعویق';

  @override
  String get planAdvanceAlert => 'پیش‌آگاهی';

  @override
  String get planOptional => 'اختیاری';

  @override
  String get planReminderDone => 'انجام شد';

  @override
  String planActualDue(String when) {
    return 'سررسید اصلی: $when';
  }

  @override
  String planMovedFrom(String when) {
    return 'جابه‌جا شده از $when';
  }

  @override
  String planAdvanceFrom(String when) {
    return 'پیش‌آگاهی از ساعت $when';
  }

  @override
  String planTimelineArrival(String when) {
    return 'ساعت $when در خط زمانی ظاهر می‌شود';
  }

  @override
  String get planArchiveReturnDetail => 'از بایگانی به خط زمانی برمی‌گردد';

  @override
  String get planNudgeWithMemories =>
      'فقط اگر موردی در انتظار یا خاطره‌ای باشد';

  @override
  String get planNudgeWithoutMemories =>
      'فقط اگر موردی در انتظار باشد؛ روزهای خلوت ساکت است';

  @override
  String get planNudgeExplanation =>
      'یادآوری اختیاری روزانه. فقط وقتی موردی در انتظار باشد یا خاطره‌ای برای آن روز وجود داشته باشد اعلان می‌دهد؛ روزهای خلوت ساکت می‌ماند.';

  @override
  String get planPreviousPeriod => 'قبلی';

  @override
  String get planNextPeriod => 'بعدی';

  @override
  String get planLoanDue => 'موعد قرض یا طلب';

  @override
  String get planLoanDues => 'قرض و طلب';

  @override
  String get planLoanDuesRetry => 'تلاش دوباره برای بارگیری موعدهای قرض و طلب';

  @override
  String get planDateOnly => 'بدون ساعت';

  @override
  String get planLoanReceivable => 'موعد دریافت طلب';

  @override
  String get planLoanPayable => 'موعد پرداخت بدهی';

  @override
  String get planWeek => 'هفته';

  @override
  String get planMonthCurrent => 'این ماه';

  @override
  String get planMonthOpenDay => 'رفتن به برنامه روز';

  @override
  String get planMonthDayEmpty => 'این روز رویدادی ندارد';

  @override
  String get planMonthEvents => 'رویدادهای ماه';

  @override
  String get planMonthExpand => 'نمایش رویدادهای ماه';

  @override
  String get planMonthCollapse => 'جمع کردن رویدادهای ماه';

  @override
  String get planMonthEmpty => 'این ماه رویدادی ندارد';

  @override
  String get planMonthIncomplete => 'بعضی رویدادها بارگذاری نشدند.';

  @override
  String get planMonthAllDay => 'تمام‌روز';

  @override
  String get planMonthPast => 'گذشته';

  @override
  String get planMonthLoading => 'در حال دریافت رویدادها…';

  @override
  String get planMonth => 'ماه';

  @override
  String planAgendaCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString مورد';
  }

  @override
  String get planNothingScheduled => 'در این روز موردی برنامه‌ریزی نشده است.';

  @override
  String get planNoEntriesOfType => 'از این نوع در این روز موردی نیست.';

  @override
  String get planShowAllTypes => 'نمایش همهٔ موارد';

  @override
  String get planNotesRetry => 'تلاش دوباره برای بارگیری یادداشت‌ها';

  @override
  String get planTitle => 'برنامه';

  @override
  String get profileTitle => 'پروفایل';

  @override
  String get profileOpenHint => 'تصویر، نام، تاریخ تولد و بیو';

  @override
  String get profileChangePhoto => 'تغییر تصویر پروفایل';

  @override
  String get profileRemovePhoto => 'حذف تصویر';

  @override
  String get profilePhotoFailed => 'تصویر پروفایل ذخیره نشد.';

  @override
  String get profileBirthday => 'تاریخ تولد';

  @override
  String get profileBirthdayEmpty => 'ثبت نشده';

  @override
  String get profileBio => 'بیو';

  @override
  String get profileBioHint => 'چند کلمه دربارهٔ خودتان';

  @override
  String get profilePhotoTitle => 'عکس پروفایل';

  @override
  String get profilePhotoGallery => 'انتخاب از گالری';

  @override
  String get profilePhotoCamera => 'گرفتن عکس';

  @override
  String profileAge(String age) {
    return '$age ساله';
  }

  @override
  String get profileBirthdayToday => 'تولدتان مبارک!';

  @override
  String get profileBirthdayTomorrow => 'فردا تولد شماست';

  @override
  String profileBirthdayIn(String days) {
    return '$days روز تا تولد';
  }

  @override
  String get securityTitle => 'امنیت';

  @override
  String get securityAppLock => 'قفل برنامه';

  @override
  String get securityOff => 'خاموش';

  @override
  String get securityDevicePasscode => 'رمز دستگاه';

  @override
  String get securityDevicePasscodeSubtitle =>
      'Nex را با رمز، پین یا الگوی گوشی یا رایانه باز کنید.';

  @override
  String get securityBiometric => 'اثر انگشت یا بیومتریک';

  @override
  String get securityBiometricSubtitle =>
      'به‌جای رمز جایگزین، اثر انگشت، چهره یا Windows Hello ثبت‌شده را بخواهد.';

  @override
  String get securityLocalOnly =>
      'احراز هویت را خود دستگاه انجام می‌دهد. Nex هیچ رمز یا دادهٔ بیومتریکی را دریافت یا ذخیره نمی‌کند.';

  @override
  String get securityScreenshotBlocked =>
      'تا وقتی قفل روشن است، صفحهٔ برنامه‌های اخیر Nex را خالی نشان می‌دهد و تا قفل است نمی‌توان از آن تصویر گرفت. وقتی باز و جلوی خودتان است، صفحه مال شماست و می‌توانید از آن اسکرین‌شات بگیرید.';

  @override
  String get sponsorLabel => 'حمایت‌شده';

  @override
  String get sponsorDismiss => 'پنهانش کن';

  @override
  String get notificationSoundReminders => 'صدای یادآور';

  @override
  String get notificationSoundDaily => 'صدای یادآوری روزانه';

  @override
  String get notificationSoundSubtitle =>
      'صدا، لرزش و اهمیت، در تنظیمات اندروید';

  @override
  String get notificationSoundUnavailable => 'این گوشی چنین صفحه‌ای ندارد.';

  @override
  String get widgetSettingsTitle => 'ویجت‌های صفحهٔ اصلی';

  @override
  String get widgetSettingsCapturePair => 'میان‌بر دوم در ویجت کوچک ثبت';

  @override
  String get widgetSettingsPlanTitles => 'نمایش عنوان‌ها در برنامهٔ امروز';

  @override
  String get widgetSettingsPlanTitlesHint =>
      'وقتی برنامه نمایش داده می‌شود، ساعت و نوع هر مورد پیداست.';

  @override
  String get widgetSettingsIntro =>
      'انتخاب کنید ویجت خط زمانی کدام یادداشت‌ها را نشان دهد.';

  @override
  String get widgetSettingsKinds => 'نوع یادداشت';

  @override
  String get widgetSettingsEverything => 'همه';

  @override
  String get widgetSettingsTag => 'برچسب';

  @override
  String get widgetSettingsAnyTag => 'هر برچسبی';

  @override
  String get widgetSettingsNoTags => 'هنوز برچسبی نیست.';

  @override
  String get widgetSettingsScanNote =>
      'با فیلتر روشن، ویجت از میان تازه‌ترین یادداشت‌ها نتیجه نشان می‌دهد، نه با جست‌وجوی کل کتابخانه.';

  @override
  String get widgetSettingsPinnedFirst => 'یادداشت‌های سنجاق‌شده اول';

  @override
  String get widgetSettingsPinnedFirstHint =>
      'روشن باشد، سنجاق‌شده‌ها مثل خود Nex بالا می‌نشینند. خاموش باشد، همان‌جایی می‌مانند که تاریخشان می‌گوید، انگار اصلاً سنجاق نشده‌اند.';

  @override
  String get widgetSettingsWhenLocked =>
      'نمایش محتوای ویجت‌ها وقتی نکس قفل است';

  @override
  String get widgetSettingsWhenLockedHint =>
      'اگر روشن باشد، یادداشت‌ها، خلاصه و برنامهٔ امروز حتی وقتی نکس قفل است روی صفحهٔ اصلی دیده می‌شوند.';

  @override
  String get securityLockNow => 'همین حالا قفل کن';

  @override
  String get securityLockWhen => 'زمان قفل‌شدن';

  @override
  String get securityLockImmediately => 'به‌محض خروج';

  @override
  String get securityLockImmediatelyHint => 'هر بار که نکس به پس‌زمینه می‌رود';

  @override
  String get securityLockAfterTitle => 'پس از مدتی';

  @override
  String securityLockAfter(String delay) {
    return 'پس از $delay';
  }

  @override
  String get securityLockAfterHint => 'رفتن کوتاه به اپ دیگر دوباره نمی‌پرسد';

  @override
  String get securityLockManual => 'فقط وقتی خودم بخواهم';

  @override
  String get securityLockManualHint => 'نکس باز می‌ماند تا وقتی قفل را بزنی';

  @override
  String get securityStateOn => 'نکس پیش از باز شدن می‌پرسد';

  @override
  String get securityStateOff => 'نکس بی‌پرسش باز می‌شود';

  @override
  String securityLockSeconds(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ثانیه';
  }

  @override
  String securityLockMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString دقیقه';
  }

  @override
  String securityLockHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ساعت';
  }

  @override
  String get securityPasscodeUnavailable =>
      'ابتدا برای دستگاه رمز، پین یا الگو تنظیم کنید.';

  @override
  String get securityBiometricUnavailable =>
      'اثر انگشت یا بیومتریک ثبت‌شده‌ای پیدا نشد.';

  @override
  String get securityLockedOut =>
      'تلاش‌ها زیاد شد. کمی صبر کنید و دوباره امتحان کنید.';

  @override
  String get securityLockedOutHard =>
      'تلاش‌ها زیاد شد. اول قفل گوشی را با پین، الگو یا رمزش باز کنید، بعد دوباره امتحان کنید.';

  @override
  String get securityConfirmWeaker =>
      'برای کمتر قفل شدن، تأیید کنید که خودتان هستید';

  @override
  String get securityAuthenticateReason =>
      'برای محافظت از یادداشت‌ها Nex را باز کنید';

  @override
  String get securityLockedTitle => 'Nex قفل است';

  @override
  String get securityLockedSubtitle =>
      'برای بازکردن یادداشت‌ها با دستگاه احراز هویت کنید.';

  @override
  String get securityUnlock => 'بازکردن';

  @override
  String get pinLimitReached => 'می‌توانید حداکثر ۵ یادداشت را پین کنید';

  @override
  String get notePinned => 'پین شد';

  @override
  String get showPinned => 'نمایش پین‌شده‌ها';

  @override
  String get storageModels => 'مدل آفلاین';

  @override
  String get storageImages => 'تصاویر';

  @override
  String get storageAudio => 'ضبط‌ها';

  @override
  String get storageBackups => 'پشتیبان‌ها';

  @override
  String get storageNotes => 'یادداشت‌ها و نمایه';

  @override
  String get storageOther => 'فایل‌های دیگر';

  @override
  String get storageEmpty => 'هنوز چیزی ذخیره نشده.';

  @override
  String get remindRepeat => 'تکرار';

  @override
  String get remindRepeatOnce => 'یک‌بار';

  @override
  String get remindRepeatDaily => 'هر روز';

  @override
  String get remindRepeatWeekly => 'هر هفته';

  @override
  String remindRepeatingAt(String when, String repeat) {
    return '$when · $repeat';
  }

  @override
  String get nudgeNotScheduled =>
      'یادآوری روزانه روشن شد، ولی این گوشی آلارمش را قبول نکرد.';

  @override
  String get search => 'جست‌وجو';

  @override
  String get searchHint => 'جست‌وجو در یادداشت‌ها…';

  @override
  String get searchStart => 'برای پیدا کردن یادداشت، تایپ کنید.';

  @override
  String get settings => 'تنظیمات';

  @override
  String get voice => 'صدا';

  @override
  String get camera => 'دوربین';

  @override
  String get gallery => 'گالری';

  @override
  String get photo => 'عکس';

  @override
  String get file => 'فایل';

  @override
  String get text => 'متن';

  @override
  String get filters => 'فیلترها';

  @override
  String get date => 'تاریخ';

  @override
  String get clear => 'پاک کردن';

  @override
  String resultCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString نتیجه',
      one: 'یک نتیجه',
      zero: 'نتیجه‌ای پیدا نشد',
    );
    return '$_temp0';
  }

  @override
  String nothingMatches(String query) {
    return 'چیزی با «$query» پیدا نشد.';
  }

  @override
  String get closestThing => 'نزدیک‌ترین چیزی که نوشته‌اید:';

  @override
  String get nothingClose => 'چیزی نزدیک به آن هم پیدا نشد.';

  @override
  String get emptyPromise => 'هر چیزی که اینجا بگذارید، می‌ماند.';

  @override
  String get emptySupport => 'چیز دیگری از شما خواسته نمی‌شود.';

  @override
  String get emptyType => 'بنویسید';

  @override
  String get emptySpeak => 'بگویید';

  @override
  String get emptyPhotograph => 'عکس بگیرید';

  @override
  String get emptyNoSave => 'دکمهٔ ذخیره‌ای در کار نیست.';

  @override
  String get emptyAi =>
      'آنچه ثبت می‌کنید را هم می‌خواند؛ صدا را متن می‌کند، از عکس‌ها متن درمی‌آورد و برچسب پیشنهاد می‌دهد. با فعال‌کردن یک سرویس در تنظیمات، خلاصه‌سازی و جست‌وجو هم اضافه می‌شود.';

  @override
  String get delete => 'حذف';

  @override
  String get addTag => 'افزودن برچسب';

  @override
  String get noteDeleted => 'یادداشت حذف شد';

  @override
  String get undo => 'برگرداندن';

  @override
  String get undoLastEdit => 'برگرداندن آخرین تغییر';

  @override
  String get redoEdit => 'تکرار تغییر';

  @override
  String get cancel => 'بی‌خیال';

  @override
  String get restore => 'بازیابی';

  @override
  String get rename => 'تغییر نام';

  @override
  String get merge => 'ادغام';

  @override
  String get mergeTagTitle => 'تگ‌ها ادغام شوند؟';

  @override
  String mergeTagBody(int count, String source, String target) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشتِ دارای «$source» به «$target» منتقل می‌شوند.';
  }

  @override
  String mergeTagDone(String target) {
    return 'با «$target» ادغام شد';
  }

  @override
  String tagRemoved(String tag) {
    return 'برچسب «$tag» برداشته شد';
  }

  @override
  String get timelineGroupPinned => 'سنجاق‌شده';

  @override
  String get timelineGroupToday => 'امروز';

  @override
  String get timelineGroupYesterday => 'دیروز';

  @override
  String get timelineGroupRecentDays => '۷ روز اخیر';

  @override
  String get timelineGroupWeek => 'هفتهٔ گذشته';

  @override
  String get timelineGroupMonth => 'ماه گذشته';

  @override
  String get timelineGroupOlder => 'قدیمی‌تر';

  @override
  String timelineGroupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت',
      one: '۱ یادداشت',
    );
    return '$_temp0';
  }

  @override
  String get tags => 'برچسب‌ها';

  @override
  String get tagActions => 'کارهای برچسب';

  @override
  String noteCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت',
      one: 'یک یادداشت',
      zero: 'بدون یادداشت',
    );
    return '$_temp0';
  }

  @override
  String get renameTag => 'تغییر نام برچسب';

  @override
  String get deleteTag => 'برچسب حذف شود؟';

  @override
  String get deleteTagBody =>
      'برچسب فقط از روی یادداشت‌ها برداشته می‌شود؛ خود یادداشت‌ها حذف نمی‌شوند.';

  @override
  String get recentlyDeletedEmpty => 'چیزی به‌تازگی حذف نشده.';

  @override
  String get appearance => 'ظاهر';

  @override
  String get language => 'زبان';

  @override
  String get haptics => 'بازخورد لرزشی';

  @override
  String get intelligence => 'هوش مصنوعی';

  @override
  String get about => 'دربارهٔ Nex';

  @override
  String get localFirstTitle => 'ذخیره روی همین دستگاه';

  @override
  String localFirstBody(String path) {
    return 'یادداشت‌های شما روی همین دستگاه، در $path نگهداری می‌شوند';
  }

  @override
  String get copyPath => 'کپی مسیر داده‌ها';

  @override
  String get silenceTitle => 'سکوت، خودش یک ویژگی است';

  @override
  String get silenceBody =>
      'نکس فقط یادآورها و اعلان‌های دانلودی را می‌فرستد که خودتان درخواست کرده‌اید؛ بدون پیام‌های تشویقی برای بازگشت به اپ.';

  @override
  String get privacy => 'حریم خصوصی';

  @override
  String get privacyPolicy => 'سیاست حریم خصوصی';

  @override
  String get privacyBody =>
      'ثبت و جست‌وجوی یادداشت‌ها نه چیزی جمع‌آوری می‌کند و نه چیزی به بیرون می‌فرستد.';

  @override
  String get shareDiagnostics => 'اشتراک‌گذاری گزارش خطا';

  @override
  String get shareDiagnosticsBody =>
      'ثبت محلی چند خطای آخر، برای وقتی چیزی خراب شد. چیزی به هیچ‌جا فرستاده نمی‌شود مگر خودتان اینجا اشتراک بگذارید.';

  @override
  String get noDiagnosticsYet => 'چیزی برای اشتراک‌گذاری نیست';

  @override
  String get openSourceLicenses => 'پروانه‌های متن‌باز';

  @override
  String get theme => 'تم';

  @override
  String get appearanceModeSetting => 'حالت ظاهری';

  @override
  String get themeViewAll => 'مشاهدهٔ همه';

  @override
  String get themeLight => 'روشن';

  @override
  String get themeDark => 'تیره';

  @override
  String get themeNight => 'شب';

  @override
  String get themePreviewAppearance => 'پیش‌نمایش ظاهر';

  @override
  String get themePresetsPaused =>
      'تم‌های آماده موقتاً غیرفعال‌اند؛ انتخاب قبلی شما حفظ شده است.';

  @override
  String get themeSystem => 'مثل سیستم';

  @override
  String get comfortMode => 'حالت آسایش';

  @override
  String get accentColorSetting => 'رنگ تاکید';

  @override
  String get accentColorSettingSubtitle =>
      'رنگ نشانگر، حلقهٔ فوکوس و حالت‌های فعال را در سراسر اپ تغییر می‌دهد';

  @override
  String get accentColorPickerTitle => 'رنگ تاکید';

  @override
  String get uiScale => 'اندازهٔ متن و رابط';

  @override
  String get uiScaleSmall => 'کوچک';

  @override
  String get uiScaleDefault => 'پیش‌فرض';

  @override
  String get uiScaleWideNote =>
      'در پنجرهٔ پهن، رابط در ۹۰٪ اندازهٔ انتخاب‌شده رسم می‌شود.';

  @override
  String get uiScaleLarge => 'بزرگ';

  @override
  String get uiScaleLarger => 'بزرگ‌تر';

  @override
  String get enterSubmitsCapture => 'اینتر یادداشت را ثبت کند';

  @override
  String get enterSubmitsCaptureSubtitle =>
      'در حالت خاموش، اینتر خط جدید شروع می‌کند. Shift+Enter در هر دو حالت همیشه خط جدید می‌سازد.';

  @override
  String get languageSystem => 'مثل سیستم';

  @override
  String get storage => 'فضای ذخیره‌سازی';

  @override
  String get stopRecording => 'پایان ضبط';

  @override
  String recordingElapsed(String elapsed) {
    return 'در حال ضبط · $elapsed';
  }

  @override
  String get discard => 'دور ریختن';

  @override
  String get captureFailed =>
      'ثبت ذخیره نشد. یادداشت‌های قبلی شما دست‌نخورده ماندند.';

  @override
  String get noteNotFound => 'یادداشت پیدا نشد';

  @override
  String get mediaUnavailable => 'این فایل رسانه‌ای در دسترس نیست.';

  @override
  String get copy => 'کپی';

  @override
  String get saveToDevice => 'ذخیره در گوشی';

  @override
  String get savedToDevice => 'ذخیره شد';

  @override
  String get saveToDeviceFailed => 'فایل ذخیره نشد';

  @override
  String get renameFileTitle => 'تغییر نام فایل';

  @override
  String get fileNameEmpty => 'نامی وارد کنید';

  @override
  String get fileNameForbidden =>
      'نام نمی‌تواند این نویسه‌ها را داشته باشد: \\ / : * ? \" < > |';

  @override
  String get fileNameTooLong => 'این نام خیلی بلند است';

  @override
  String get share => 'هم‌رسانی';

  @override
  String get swipeActions => 'کشیدن یادداشت';

  @override
  String get swipeListViewHint =>
      'در نمای فهرستی، کارت را به چپ یا راست بکشید تا میان‌بر آن سمت را ببینید.';

  @override
  String get transcription => 'تبدیل گفتار به متن';

  @override
  String get ocr => 'شرح و متن تصویر';

  @override
  String get tagSuggestions => 'پیشنهاد برچسب';

  @override
  String get semanticSearch => 'جست‌وجوی معنایی';

  @override
  String get summarization => 'خلاصه‌سازی';

  @override
  String get relatedNotes => 'یادداشت‌های مرتبط';

  @override
  String get sync => 'همگام‌سازی';

  @override
  String get syncNow => 'همگام‌سازی همین حالا';

  @override
  String get export => 'خروجی گرفتن';

  @override
  String exportedTo(String path) {
    return 'خروجی در $path ذخیره شد';
  }

  @override
  String get restoreBackup => 'بازیابی از پشتیبان';

  @override
  String get restoreBody =>
      'کتابخانهٔ فعلی با نسخهٔ پشتیبان انتخاب‌شده جایگزین شود؟ پیش از بازیابی، یک نسخهٔ ایمنی از کتابخانهٔ فعلی روی همین دستگاه نگه داشته می‌شود.';

  @override
  String get deleteBackup => 'حذف پشتیبان';

  @override
  String get deleteBackupBody =>
      'این فایل پشتیبان روی دستگاه حذف می‌شود و برگشت‌پذیر نیست.';

  @override
  String backupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString پشتیبان',
      one: 'یک پشتیبان',
      zero: 'بدون پشتیبان',
    );
    return '$_temp0';
  }

  @override
  String get syncFailed =>
      'همگام‌سازی ناموفق بود. چیزی روی این دستگاه عوض نشد.';

  @override
  String get backupFailed =>
      'پشتیبان نوشته نشد. یادداشت‌هایتان دست‌نخورده‌اند.';

  @override
  String get exportFailed => 'خروجی نوشته نشد. یادداشت‌هایتان دست‌نخورده‌اند.';

  @override
  String get restoredStaysLocal =>
      'یادداشت‌های بازیابی‌شده روی همین دستگاه می‌مانند — همگام‌سازی آن‌ها را بالا نمی‌فرستد.';

  @override
  String get recapRefreshFailed => 'مرور به‌روز نشد.';

  @override
  String get recapRefreshing => 'در حال به‌روزرسانی مرور…';

  @override
  String get whatsNewAbout => 'همهٔ تغییرات، نسخه به نسخه';

  @override
  String get whatsNewBadge => 'تازه';

  @override
  String get whatsNewEarlier => 'نسخه‌های پیشین';

  @override
  String get whatsNewSearchHint => 'جست‌وجو در همهٔ تغییرات';

  @override
  String get whatsNewNoMatch => 'هیچ تغییری این را نمی‌گوید';

  @override
  String whatsNewChanges(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString تغییر',
      one: '۱ تغییر',
    );
    return '$_temp0';
  }

  @override
  String get whatsNewTitle => 'تازه‌ها';

  @override
  String whatsNewSubtitle(String version) {
    return 'نکس $version رسید. این‌ها عوض شده‌اند.';
  }

  @override
  String get shareSaved => 'در نکس ذخیره شد.';

  @override
  String shareTooLarge(Object name, Object size, Object limit) {
    return 'نکس برای یادداشت است، نه فایل‌های سنگین. «$name» حجمش $size است و سقف ضمیمه $limit است.';
  }

  @override
  String get operationFailed =>
      'این کار انجام نشد. یادداشت‌های قبلی شما دست‌نخورده ماندند.';

  @override
  String noteType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'text': 'متن',
      'voice': 'صدا',
      'photo': 'عکس',
      'video': 'ویدئو',
      'media': 'رسانه',
      'file': 'فایل',
      'checklist': 'چک‌لیست',
      'link': 'لینک',
      'other': 'یادداشت',
    });
    return '$_temp0';
  }

  @override
  String get addAction => 'افزودن';

  @override
  String get all => 'همه';

  @override
  String get filterHasReminder => 'دارای یادآور';

  @override
  String get swipeLeading => 'یادداشت را به چپ بکشید';

  @override
  String get swipeTrailing => 'یادداشت را به راست بکشید';

  @override
  String get noTagsYet => 'هنوز برچسبی نساخته‌اید';

  @override
  String get madeBy => 'ساختهٔ';

  @override
  String get website => 'وب‌سایت';

  @override
  String get edit => 'ویرایش';

  @override
  String get save => 'ذخیره';

  @override
  String get editNote => 'ویرایش یادداشت';

  @override
  String get editorFullScreen => 'تمام‌صفحه';

  @override
  String get editorSmaller => 'کوچک‌تر';

  @override
  String get aiEditTools => 'ویرایش با هوش مصنوعی';

  @override
  String get aiEditAutoStyle => 'استایل خودکار';

  @override
  String get aiEditFix => 'اصلاح نگارش';

  @override
  String get aiEditFormal => 'رسمی';

  @override
  String get aiEditFriendly => 'صمیمی';

  @override
  String get aiEditConcise => 'کوتاه‌تر';

  @override
  String get aiEditSimple => 'ساده';

  @override
  String get aiEditApplied => 'ویرایش‌شده با هوش مصنوعی';

  @override
  String get aiEditUndo => 'بازگرداندن';

  @override
  String get aiEditFailed => 'ویرایش انجام نشد. متن اصلی شما حفظ شده است.';

  @override
  String get aiEditUnchanged => 'چیزی برای تغییر نبود — همین‌طور خوب است.';

  @override
  String get caption => 'توضیح';

  @override
  String get addCaption => 'افزودن توضیح';

  @override
  String get editCaption => 'ویرایش توضیح';

  @override
  String get attachmentsTitle => 'پیوست‌ها';

  @override
  String attachmentsSummary(int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '($countString فایل · $size)';
  }

  @override
  String get attach => 'پیوست';

  @override
  String get attachAdd => 'پیوست عکس یا فایل';

  @override
  String mediaSkippedOne(String name) {
    return '«$name» عکس یا ویدئو نیست و افزوده نشد. برای افزودن آن از «فایل» استفاده کنید.';
  }

  @override
  String mediaSkippedMany(String count) {
    return '$count فایل انتخاب‌شده عکس یا ویدئو نبودند و افزوده نشدند. برای افزودن آن‌ها از «فایل» استفاده کنید.';
  }

  @override
  String get attachTakePhoto => 'دوربین';

  @override
  String get attachRecordVoice => 'ضبط صدا';

  @override
  String get attachChooseMedia => 'انتخاب عکس و ویدئو';

  @override
  String get attachChooseFile => 'انتخاب فایل';

  @override
  String get attachRemove => 'برداشتن از این یادداشت';

  @override
  String get attachMakeMain => 'عکس اصلی یادداشت شود';

  @override
  String get attachMadeMain => 'حالا عکس اصلی یادداشت است';

  @override
  String get attachDetach => 'یادداشت جداگانه شود';

  @override
  String get attachDetached => 'حالا یادداشت جداگانه‌ای است';

  @override
  String get attachVoice => 'صدای ضبط‌شده';

  @override
  String get attachMoveEarlier => 'جابه‌جایی به قبل';

  @override
  String get attachMoveLater => 'جابه‌جایی به بعد';

  @override
  String get attachRemoved => 'پیوست برداشته شد';

  @override
  String get attachOpen => 'باز کردن';

  @override
  String get attachFailed => 'این فایل پیوست نشد';

  @override
  String attachedMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString فایل دیگر';
  }

  @override
  String get noCaption => 'بدون توضیح';

  @override
  String get captureClipboardUnreadable => 'خواندن کلیپ‌بورد ممکن نبود.';

  @override
  String get captureClipboardEmpty => 'متنی برای چسباندن نیست.';

  @override
  String get tagRenameNameRequired => 'نام برچسب را وارد کن.';

  @override
  String get tagRenameNameTaken => 'برچسبی با این نام وجود دارد.';

  @override
  String get tagName => 'نام برچسب';

  @override
  String get tag => 'برچسب';

  @override
  String get pin => 'پین کردن';

  @override
  String get unpin => 'برداشتن پین';

  @override
  String get summary => 'خلاصه';

  @override
  String get summarize => 'خلاصه‌سازی';

  @override
  String get dismiss => 'نادیده بگیر';

  @override
  String get transcript => 'متن گفتار';

  @override
  String get voiceSearchHint =>
      'برای قابل جست‌وجو شدن این ضبط، در «هوش مصنوعی Nex» گزینهٔ «تبدیل صدا به متن» را بزنید.';

  @override
  String get tapToExpand => 'برای نمایش تمام‌صفحه روی تصویر بزنید';

  @override
  String get copied => 'کپی شد';

  @override
  String get nothingToCopy => 'این یادداشت متنی برای کپی ندارد';

  @override
  String get details => 'جزئیات';

  @override
  String detailsAgo(String span) {
    return '$span پیش';
  }

  @override
  String get detailsNotEdited => 'بدون تغییر از همان موقع';

  @override
  String get detailsEdited => 'آخرین تغییر';

  @override
  String detailsWords(String words, String chars) {
    return '$words واژه · $chars نویسه';
  }

  @override
  String detailsReading(String minutes) {
    return 'حدود $minutes دقیقه خواندن';
  }

  @override
  String get detailsLength => 'اندازهٔ متن';

  @override
  String detailsChecklist(String done, String total) {
    return '$done از $total تیک خورده';
  }

  @override
  String get detailsProgress => 'پیشرفت';

  @override
  String get detailsDuration => 'مدت';

  @override
  String get detailsFile => 'فایل';

  @override
  String get detailsAddress => 'نشانی';

  @override
  String get detailsOnPhone => 'روی این گوشی';

  @override
  String detailsWithAttached(String size, String count) {
    return '$size، همراه $count پیوست';
  }

  @override
  String get detailsPinned => 'سنجاق‌شده';

  @override
  String get detailsReminder => 'یادآور';

  @override
  String get created => 'ساخته شده';

  @override
  String get updated => 'آخرین تغییر';

  @override
  String get size => 'حجم';

  @override
  String get createTag => 'برچسب تازه';

  @override
  String get libraryTitle => 'کتابخانه';

  @override
  String get dataAndBackup => 'داده و پشتیبان';

  @override
  String get libraryOpenFailed =>
      'Nex نتوانست کتابخانهٔ روی دستگاه شما را باز کند. فایل‌های شما دست‌نخورده ماندند.';

  @override
  String get libraryNewerVersion =>
      'این کتابخانه با نسخهٔ جدیدتری از نکس ذخیره شده است. برای باز کردنش آخرین نسخه را نصب کنید؛ یادداشت‌هایتان سالم‌اند و تغییری نکرده‌اند.';

  @override
  String get tryAgain => 'تلاش دوباره';

  @override
  String libraryOpenDetail(String error) {
    return 'مشکل: $error';
  }

  @override
  String get restoreBackupHint =>
      'اگر فایل پشتیبان دارید، بازگردانی آن در اینجا می‌تواند کتابخانه را بازیابی کند.';

  @override
  String restoreFailed(String error) {
    return 'بازگردانی ناموفق بود: $error';
  }

  @override
  String get updateAvailableBadge => 'به‌روزرسانی در دسترس است';

  @override
  String get closeLabel => 'بستن';

  @override
  String get timelineLoadFailed => 'مجموعه یادداشت‌ها بارگیری نشد.';

  @override
  String deletedWhen(String when) {
    return 'حذف‌شده $when';
  }

  @override
  String get filteredEmpty => 'یادداشت‌ها پشت پالایه‌ها پنهان شده‌اند.';

  @override
  String get clearFilters => 'پاک کردن پالایه‌ها';

  @override
  String get searchFilters => 'پالایه‌ها';

  @override
  String searchFiltersClear(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'پاک کردن همه ($countString)';
  }

  @override
  String get searchFilterTags => 'برچسب‌ها';

  @override
  String get searchFilterMissingTag => 'برچسب در دسترس نیست';

  @override
  String get searchFilterTypes => 'نوع‌ها';

  @override
  String get searchFilterDates => 'زمان افزودن';

  @override
  String get searchFilterAnyTime => 'همه زمان‌ها';

  @override
  String get searchFilterToday => 'امروز';

  @override
  String get searchFilterLast7Days => '۷ روز گذشته';

  @override
  String get searchFilterLast30Days => '۳۰ روز گذشته';

  @override
  String get searchFiltersHint =>
      'برای ترکیب انتخاب کنید. پالایه‌ها بی‌درنگ اعمال می‌شوند.';

  @override
  String searchFiltersActive(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString مورد فعال';
  }

  @override
  String get showFilters => 'نمایش پالایه‌ها';

  @override
  String get opening => 'Nex در حال باز شدن است';

  @override
  String get revealInFolder => 'کپی مسیر فایل';

  @override
  String get trash => 'سطل زباله';

  @override
  String get trashRetention =>
      'یادداشت‌های اینجا بعد از ۳۰ روز برای همیشه پاک می‌شوند.';

  @override
  String get deleteForever => 'حذف همیشگی';

  @override
  String get emptyTrash => 'خالی کردن سطل';

  @override
  String get open => 'باز کردن';

  @override
  String get cannotOpen =>
      'روی این دستگاه برنامه‌ای برای باز کردن این فایل نیست.';

  @override
  String get sendFeedback => 'ارسال بازخورد';

  @override
  String get sendFeedbackSubtitle => 'نظرتان را دربارهٔ اپ به ما بگویید';

  @override
  String get feedbackHint => 'چه چیزی در ذهن دارید؟';

  @override
  String get feedbackSend => 'ارسال';

  @override
  String get feedbackSent => 'بازخورد ارسال شد — ممنون از وقتی که گذاشتید';

  @override
  String get feedbackQueuedOffline =>
      'اینترنت وصل نیست — به محض وصل شدن ارسال می‌شود';

  @override
  String get feedbackFailed => 'ارسال نشد';

  @override
  String get feedbackUnavailable =>
      'قابلیت ارسال بازخورد هنوز در این نسخه فعال نیست';

  @override
  String get capabilities => 'Nex چه می‌کند';

  @override
  String get capabilityCapture => 'ثبت متن، صدا، عکس و فایل، بدون دکمهٔ ذخیره';

  @override
  String get capabilitySearch =>
      'جست‌وجوی متن، برچسب، تاریخ و نوع، همه روی همین دستگاه';

  @override
  String get capabilityOffline =>
      'همهٔ کارهای اصلی بدون هیچ اینترنتی کار می‌کنند';

  @override
  String get capabilityExport =>
      'خروجی کامل به شکل JSON، Markdown و فایل‌های اصلی';

  @override
  String get version => 'نسخه';

  @override
  String emptyTrashBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت برای همیشه از بین می‌روند و برگشتی ندارند.',
      one: 'یک یادداشت برای همیشه از بین می‌رود و برگشتی ندارد.',
    );
    return '$_temp0';
  }

  @override
  String get checkForUpdate => 'بررسی بروزرسانی';

  @override
  String get updatesFromBazaar =>
      'نکس از کافه‌بازار نصب شده، پس به‌روزرسانی‌هایش هم از کافه‌بازار می‌رسد.';

  @override
  String get updatesFromStore =>
      'این نسخهٔ نکس از طریق فروشگاهی که از آن نصبش کرده‌اید به‌روز می‌شود.';

  @override
  String get updatesFromMyket =>
      'نکس از مایکت نصب شده، پس به‌روزرسانی‌هایش هم از مایکت می‌رسد.';

  @override
  String get checkingForUpdate => 'در حال گشتن دنبال نسخهٔ تازه‌تر…';

  @override
  String get upToDate => 'شما آخرین نسخه را دارید.';

  @override
  String get downloadAndInstall => 'دانلود و نصب';

  @override
  String get downloading => 'در حال دانلود…';

  @override
  String get readyToInstall => 'دانلود شد. آمادهٔ نصب است.';

  @override
  String get install => 'نصب';

  @override
  String get updateInstallNotice =>
      'اندروید برای نصب از شما تأیید می‌گیرد. یادداشت‌های شما دست‌نخورده می‌مانند.';

  @override
  String get updateNoSpace => 'فضای خالی برای دانلود به‌روزرسانی کافی نیست.';

  @override
  String get updateCheckFailed =>
      'دسترسی به سرور بروزرسانی ممکن نشد. اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get installBlocked =>
      'نصب‌کننده باز نشد. در تنظیمات گوشی به Nex اجازهٔ نصب برنامهٔ ناشناس بدهید و دوباره امتحان کنید.';

  @override
  String installedVersion(String version) {
    return 'نسخهٔ نصب‌شده $version';
  }

  @override
  String updateAvailable(String version) {
    return 'نسخهٔ $version منتشر شده';
  }

  @override
  String get changelogEmpty => 'تاریخچهٔ تغییرات در دسترس نیست.';

  @override
  String get autoUpdateCheck => 'بررسی خودکار';

  @override
  String get autoUpdateCheckHint =>
      'روزی یک بار، بی‌سروصدا. نسخهٔ جدید فقط با یک نقطه اینجا خبر داده می‌شود — هیچ‌وقت اعلان نمی‌آید.';

  @override
  String get updateReady => 'دانلود شد و آمادهٔ نصب است';

  @override
  String get yourName => 'نام شما';

  @override
  String get yourNamePlaceholder => 'خالی بگذارید تا سلامی در کار نباشد';

  @override
  String greetingMorning(String name) {
    return 'سلام $name، صبح قشنگت بخیر';
  }

  @override
  String greetingAfternoon(String name) {
    return 'سلام $name، ظهرت بخیر';
  }

  @override
  String greetingEvening(String name) {
    return 'سلام $name، عصرت بخیر';
  }

  @override
  String greetingNight(String name) {
    return 'خب $name، هنوز بیداری؟';
  }

  @override
  String get updateDownloadedToast => 'به‌روزرسانی دانلود شد — آمادهٔ نصب';

  @override
  String greetingMorningB(String name) {
    return 'صبح بخیر، $name، امروزت روشن';
  }

  @override
  String greetingMorningC(String name) {
    return 'خوش اومدی $name، یه روز تازه پیش رومونه';
  }

  @override
  String greetingAfternoonB(String name) {
    return 'خسته نباشی $name، یه نفس تازه کنیم؟';
  }

  @override
  String greetingAfternoonC(String name) {
    return 'خب $name، روزت چطور می‌گذره؟';
  }

  @override
  String greetingEveningB(String name) {
    return 'راستی $name، روزت چطور بود؟';
  }

  @override
  String greetingEveningC(String name) {
    return 'خوش اومدی $name، وقت یه چای و کمی آرامشه';
  }

  @override
  String greetingNightB(String name) {
    return 'سلام $name، شب آرومی داشته باشی';
  }

  @override
  String greetingNightC(String name) {
    return 'خسته نباشی $name، یه کم استراحت کنیم؟';
  }

  @override
  String get backupStatusNone => 'هنوز پشتیبانی گرفته نشده';

  @override
  String backupStatusLast(String when) {
    return 'آخرین پشتیبان: $when';
  }

  @override
  String get backupAutoGroup => 'خودکار';

  @override
  String get backupOnPhone => 'روی همین گوشی';

  @override
  String backupOnPhoneSub(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'هر ۱۲ ساعت هنگام استفاده از نکس · $countString نسخهٔ آخر نگه داشته می‌شود';
  }

  @override
  String get backupFolderOff =>
      'خاموش · نسخه‌ای که با گم شدن گوشی از بین نمی‌رود';

  @override
  String get backupFolderChange => 'تغییر پوشه';

  @override
  String get backupPointsGroup => 'نقطه‌های بازیابی روی این گوشی';

  @override
  String get backupBeforeRestore => 'ذخیره‌شده درست پیش از یک بازیابی';

  @override
  String backupShowAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'نمایش همه ($countString)';
  }

  @override
  String get backupManualGroup => 'نگه‌داشتن نسخه یا انتقال به گوشی جدید';

  @override
  String get fullBackupSub =>
      'یک فایل برای گوشی جدید: همه‌چیز با کد بازیابی رمزگذاری می‌شود';

  @override
  String get exportNotes => 'خروجی گرفتن از یادداشت‌ها';

  @override
  String get exportSub =>
      'یادداشت‌ها به‌صورت Markdown و JSON در یک ZIP، خواندنی بدون نکس. داده‌های چرخه و ماژول‌ها فقط در پشتیبان‌ها هستند.';

  @override
  String get restoreFromFile => 'بازیابی یا وارد کردن از فایل';

  @override
  String get restoreFromFileSub => 'پشتیبان کامل، پشتیبان، یا خروجی ZIP نکس';

  @override
  String get fullBackupAndroidSub =>
      'ذخیرهٔ نسخهٔ رمزگذاری‌شده روی گوشی یا در گوگل درایو';

  @override
  String get fullBackupAndroidHint =>
      'کتابخانه، تنظیمات، تاریخچهٔ گفتگو با دستیار و کلیدهای سرویس‌ها رمزگذاری می‌شوند. برای بازیابی این فایل، کد بازیابی را جدا نگه دارید. در انتخابگر فایل اندروید پوشه‌ای روی گوشی را انتخاب کنید یا، اگر گوگل درایو در فهرست هست، آن را بزنید.';

  @override
  String get backupChooseLocation => 'انتخاب محل ذخیره';

  @override
  String get backupSavedEncrypted =>
      'پشتیبان رمزگذاری‌شده ذخیره شد. کد بازیابی را در جای امن نگه دارید.';

  @override
  String get backupWrongRecoveryCode =>
      'کد بازیابی اشتباه است یا فایل پشتیبان آسیب دیده است. کد را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get backupRecoveryKeyHint =>
      'کد بازیابی‌ای را که هنگام ساختن این پشتیبان نگه داشتید وارد کنید.';

  @override
  String get backupShowCode => 'نمایش کد';

  @override
  String get backupHideCode => 'پنهان کردن کد';

  @override
  String get backupDisconnectSyncTitle => 'ابتدا همگام‌سازی دستگاه را قطع کنید';

  @override
  String get backupDisconnectSyncBody =>
      'بازیابی، کتابخانهٔ روی این گوشی را جایگزین می‌کند. برای جلوگیری از تداخل کتابخانه‌ها، ابتدا همگام‌سازی دستگاه را قطع کنید.';

  @override
  String get backupOpenDeviceSync => 'باز کردن همگام‌سازی دستگاه‌ها';

  @override
  String get restoreAndroidSub =>
      'انتخاب پشتیبان یا خروجی نکس از گوشی یا گوگل درایو';

  @override
  String get restoreFullBody =>
      'کتابخانه و تنظیمات فعلی با این پشتیبان جایگزین شوند؟ نکس یک نسخهٔ ایمنی از کتابخانهٔ فعلی روی همین دستگاه نگه می‌دارد. اگر فایل شامل خزانهٔ خصوصی باشد، نکس پیش از جایگزینی از شما می‌خواهد قفل خزانه را باز کنید.';

  @override
  String get backupReadFailed =>
      'فایل انتخاب‌شده خوانده نشد. اگر فایل در گوگل درایو است، اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get backupReadStorage =>
      'برای باز کردن پشتیبان، کمی فضا روی گوشی آزاد کنید و دوباره تلاش کنید.';

  @override
  String get exportTitle => 'پشتیبان‌گیری و بازیابی';

  @override
  String importDone(int added, int skipped) {
    final intl.NumberFormat addedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String addedString = addedNumberFormat.format(added);
    final intl.NumberFormat skippedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String skippedString = skippedNumberFormat.format(skipped);

    String _temp0 = intl.Intl.pluralLogic(
      added,
      locale: localeName,
      other: '$addedString یادداشت اضافه شد',
      one: 'یک یادداشت اضافه شد',
      zero: 'چیز تازه‌ای نبود',
    );
    String _temp1 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other: '$skippedString تا از قبل بودند',
      one: 'یکی از قبل بود',
      zero: '',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get importFailed =>
      'این فایل به‌عنوان خروجی Nex خوانده نشد. یادداشت‌های شما تغییری نکردند.';

  @override
  String get backupNow => 'همین حالا پشتیبان بگیر';

  @override
  String get backupDone => 'پشتیبان گرفته شد';

  @override
  String get aiSection => 'هوش مصنوعی Nex';

  @override
  String get aiNoTagSuggestions =>
      'فعلاً برچسب تازه‌ای برای پیشنهاد به این یادداشت پیدا نشد.';

  @override
  String get hide => 'پنهان کردن';

  @override
  String get catchUpTitle => 'تکمیل نمایهٔ جست‌وجو';

  @override
  String get catchUpBody =>
      'از متن‌های موجود در یادداشت‌ها، نمایه‌های معناییِ ساخته‌نشده یا قدیمی را آماده می‌کند؛ هر بار حداکثر ۲۵ یادداشت. ابتدا جست‌وجوی معنایی یا یادداشت‌های مرتبط را فعال کنید. تبدیل صوت، خواندن تصویر، خلاصه‌سازی و پیشنهاد برچسب انجام نمی‌شود.';

  @override
  String get catchUpAction => 'نمایه‌سازی یادداشت‌های موجود';

  @override
  String catchUpDone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت نمایه‌سازی شد',
      one: 'یک یادداشت نمایه‌سازی شد',
      zero: 'در این نوبت یادداشتی نمایه‌سازی نشد',
    );
    return '$_temp0';
  }

  @override
  String noteOfType(String type) {
    return 'یادداشت $type';
  }

  @override
  String tagListLabel(String tags) {
    return 'برچسب‌ها: $tags';
  }

  @override
  String get accentColorLabel => 'رنگ برچسب';

  @override
  String get timeNow => 'الان';

  @override
  String timeMinutesAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString دقیقه قبل';
  }

  @override
  String timeHoursAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ساعت قبل';
  }

  @override
  String timeDaysAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز قبل';
  }

  @override
  String timeWeeksAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString هفته قبل';
  }

  @override
  String timeMonthsAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ماه قبل';
  }

  @override
  String timeYearsAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString سال قبل';
  }

  @override
  String get captureFailedPermission =>
      'به Nex اجازهٔ استفاده از دوربین یا عکس‌ها داده نشده. می‌توانید از تنظیمات دستگاه اجازه بدهید.';

  @override
  String get captureFailedStorage =>
      'روی این دستگاه جایی برای این فایل نمانده. یادداشت‌های قبلی شما تغییری نکردند.';

  @override
  String get captureFailedUnreadable =>
      'این فایل خوانده نشد. اگر در پوشهٔ ابری است، یک بار بازش کنید تا نسخه‌اش روی دستگاه بیاید.';

  @override
  String get photoEditFailed =>
      'ویرایش عکس انجام نشد. چیزی تغییر نکرد — دوباره تلاش کنید.';

  @override
  String get retry => 'تلاش دوباره';

  @override
  String get cropPhotoTitle => 'برش عکس';

  @override
  String get cropConfirm => 'استفاده از عکس';

  @override
  String get cropRotate => 'چرخاندن';

  @override
  String get cropFlip => 'قرینه';

  @override
  String get annotateSize => 'اندازه';

  @override
  String get annotateRedo => 'انجام دوباره';

  @override
  String get annotateEditTextHint =>
      'برای تغییر یا حذف یک نوشته، آن را نگه دارید';

  @override
  String get annotateDelete => 'حذف';

  @override
  String get cropFree => 'آزاد';

  @override
  String get cropReset => 'بازنشانی';

  @override
  String get moreActions => 'بیشتر';

  @override
  String get editPhotoFailed => 'باز کردن یا ذخیرهٔ تصویر ممکن نشد.';

  @override
  String get cropAnnotate => 'طراحی یا متن';

  @override
  String get cropCancel => 'دور ریختن عکس';

  @override
  String get annotateTitle => 'طراحی یا متن';

  @override
  String get annotateDraw => 'طراحی';

  @override
  String get annotateText => 'متن';

  @override
  String get annotateTextHint => 'چیزی بنویسید…';

  @override
  String get annotateUndo => 'برگردان';

  @override
  String get annotateClear => 'پاک کردن همه';

  @override
  String get annotateClearConfirm =>
      'همهٔ خط‌ها و نوشته‌ها از روی این عکس پاک شوند؟ این کار قابل برگشت نیست.';

  @override
  String get annotateDone => 'تمام';

  @override
  String get annotateTapToPlaceText => 'برای گذاشتن متن، روی عکس بزنید';

  @override
  String get tagColor => 'رنگ برچسب';

  @override
  String get customColor => 'دلخواه';

  @override
  String get brightness => 'روشنایی';

  @override
  String get noColor => 'بدون رنگ';

  @override
  String get defaultColor => 'پیش‌فرض';

  @override
  String get recentColors => 'استفاده‌شده‌های اخیر';

  @override
  String get color => 'رنگ';

  @override
  String get aiProvider => 'سرویس هوش مصنوعی';

  @override
  String get aiProviderIntro =>
      'انتخاب کنید درخواست‌های هوش مصنوعی کجا فرستاده شوند. «تست اتصال» همان تنظیمات آزمایش‌شده را ذخیره می‌کند و توانایی‌های مدل را هم پیدا می‌کند. قابلیت‌های روی دستگاه به مدل‌های دانلودشده بستگی دارند.';

  @override
  String get apiKey => 'کلید API';

  @override
  String get baseUrl => 'آدرس سرویس';

  @override
  String get model => 'مدل';

  @override
  String get modelChoiceHint =>
      'کیفیت دستیار، خلاصه و بقیهٔ کارها کاملاً به مدلی بستگی دارد که انتخاب می‌کنید. مدل‌های بزرگ‌تر دقیق‌ترند و مدل‌های کوچک یا رایگان ارزان‌تر و سریع‌تر، ولی ضعیف‌تر — خلاصهٔ ضعیف می‌دهند و دستورها را دقیق دنبال نمی‌کنند.';

  @override
  String get testConnection => 'تست اتصال';

  @override
  String get aiProviderNoneSubtitleLocal =>
      'روی همین گوشی جواب می‌دهد، با مدلی که دانلود کرده‌اید.';

  @override
  String get aiProviderLocalNote =>
      'مدلی که روی گوشی‌تان هست متن می‌خواند و می‌نویسد، پس دستیار، خلاصهٔ روزانه و ترجمه را پوشش می‌دهد. صدا را نمی‌شنود و عکس را نمی‌خواند — آن‌ها هنوز به یک سرویس نیاز دارند.';

  @override
  String get aiProviderNoneSubtitle =>
      'روی همین دستگاه اجرا می‌شود. کلید لازم ندارد.';

  @override
  String get aiProviderSaved => 'سرویس ذخیره شد.';

  @override
  String get aiKeyStorage =>
      'کلید در حافظهٔ امن خود دستگاه نگه داشته می‌شود، نه در تنظیمات معمولی برنامه، و جز به همان سرویسی که انتخاب کرده‌اید جایی فرستاده نمی‌شود.';

  @override
  String connectionOk(String model) {
    return 'وصل شد. مدل $model جواب داد.';
  }

  @override
  String get swipeNone => 'هیچ کاری';

  @override
  String get intelligenceOff => 'خاموش';

  @override
  String get intelligenceMasterSubtitle =>
      'به یک سرویس اجازه بدهید یادداشت‌ها را بخواند تا رونویسی، خلاصه و پیشنهاد برچسب بدهد.';

  @override
  String get intelligenceOffBody =>
      'همه‌چیز روی همین دستگاه می‌ماند. هیچ یادداشتی برای سرویس هوش مصنوعی فرستاده نمی‌شود و از برنامه بیرون نمی‌رود.';

  @override
  String get intelligenceConsentTitle => 'هوش مصنوعی روشن شود؟';

  @override
  String get intelligenceConsentBody =>
      'Nex کامل آفلاین کار می‌کند. روشن کردن این گزینه تنها استثناست: یادداشت‌هایی که به قابلیت‌های فعال‌شده مربوط می‌شوند، برای سرویسی که انتخاب می‌کنید فرستاده می‌شوند تا بتواند پاسخ بدهد.\n\nتا وقتی سرویس و کلیدش را وارد نکنید هیچ چیزی فرستاده نمی‌شود. هر وقت خواستید می‌توانید دوباره خاموشش کنید و چیزی از آنچه ذخیره شده از بین نمی‌رود.';

  @override
  String get intelligenceConsentAccept => 'روشن کردن';

  @override
  String get intelligenceQuietNote =>
      'نتیجه‌ها بی‌سروصدا در پس‌زمینه آماده و کنار یادداشت نگه داشته می‌شوند. چیزی مزاحمتان نمی‌شود — خلاصه یا برچسب پیشنهادی فقط وقتی یادداشت را باز کنید و بخواهید دیده می‌شود.';

  @override
  String get chat => 'چت';

  @override
  String get chatUnavailable => 'چت محلی هنوز روی این نسخه در دسترس نیست.';

  @override
  String get transcriptionSubtitle =>
      'تبدیل صوت به متن قابل جست‌وجو، با درخواست شما';

  @override
  String get ocrSubtitle => 'شرح تصویر و خواندن متن مفید، با درخواست شما';

  @override
  String get summarizationSubtitle => 'فشرده کردن یادداشت بلند در یک خط';

  @override
  String get tagSuggestionsSubtitle =>
      'پیشنهاد برچسب — هیچ‌وقت خودش اعمال نمی‌کند';

  @override
  String get semanticSearchSubtitle =>
      'پیدا کردن یادداشت بر اساس معنا، نه فقط کلمه';

  @override
  String get relatedNotesSubtitle =>
      'نمایش یادداشت‌های دیگری که به همین موضوع مربوط‌اند';

  @override
  String get intelligenceOpen => 'رونویسی، خلاصه، برچسب';

  @override
  String get aiDaySummaryTitle => 'مرور';

  @override
  String get aiDaySummaryByModel => 'نوشتهٔ هوش مصنوعی از روی یادداشت‌های شما';

  @override
  String get aiDaySummarySemanticLabel => 'خلاصه امروز';

  @override
  String get aiDaySummaryEmpty => 'هنوز چیزی برای خلاصه کردن نیست.';

  @override
  String get aiDaySummaryPrevious => 'خلاصهٔ قبلی';

  @override
  String get aiDaySummaryPreparing => 'در حال آماده‌سازی خلاصه…';

  @override
  String get aiDaySummaryCollapse => 'بستن خلاصه';

  @override
  String get aiDaySummaryExpand => 'نمایش خلاصه';

  @override
  String get aiHeadlineRefresh => 'برای خوشامد تازه نگه دارید';

  @override
  String get aiOutputLanguage => 'زبان خروجی هوش مصنوعی';

  @override
  String get aiOutputLanguageAuto => 'هم‌زبان با یادداشت‌هایم';

  @override
  String get aiOutputLanguageEnglish => 'انگلیسی';

  @override
  String get aiOutputLanguagePersian => 'فارسی';

  @override
  String get onboardingNext => 'بعدی';

  @override
  String get onboardingSkip => 'رد کردن';

  @override
  String get onboardingBack => 'قبلی';

  @override
  String get onboardingStart => 'شروع کنیم';

  @override
  String get onboardingWelcomeTitle => 'به نکس خوش آمدید';

  @override
  String get onboardingWelcomeBody =>
      'یک جای آرام برای هر چه در ذهن دارید — نوشته، گفته، عکس، یا چیزی که از هر اپی می‌فرستید. بدون حساب کاربری، و بدون هیچ کاری پیش از شروع.';

  @override
  String get onboardingCaptureTitle => 'دکمهٔ ذخیره‌ای در کار نیست';

  @override
  String get onboardingCaptureBody =>
      'بنویسید، بگویید، عکس بگیرید یا از اپ دیگری بفرستید. یادداشت همان لحظه که چیزی در آن هست وجود دارد و روی خط زمانی می‌نشیند — فهرستی یا شبکه‌ای، به ترتیب زمان، نوع یا برچسب. یادآوری بگذارید تا درست به‌موقع برگردد.';

  @override
  String get onboardingSetupTitle => 'چند انتخاب کوتاه';

  @override
  String get onboardingSetupBody =>
      'همهٔ این‌ها بعداً در تنظیمات هستند و هیچ‌کدام همیشگی نیست.';

  @override
  String get checklist => 'چک‌لیست';

  @override
  String get link => 'لینک';

  @override
  String get checklistHint => 'هر خط یک مورد';

  @override
  String get linkHint => 'لینک را بچسبانید؛ یک خط توضیح هم می‌شود';

  @override
  String get duplicateLinkTitle => 'این پیوند قبلاً ذخیره شده';

  @override
  String get duplicateLinkBody => 'همین پیوند در کتابخانه‌ات هست.';

  @override
  String get duplicateLinkLater => 'بعداً';

  @override
  String get duplicateLinkDetailsBody =>
      'این پیوند قبلاً در کتابخانه ذخیره شده. برای نگه‌داشتن توضیح، عکس‌ها یا یادآور تازه، یک نسخهٔ دیگر ذخیره کنید. با باز کردن یادداشت قبلی، آن یادداشت همان‌طور می‌ماند و این ثبت پاک می‌شود.';

  @override
  String get duplicateLinkDiscardShare => 'دور انداختن اشتراک';

  @override
  String get captureDiscardBody =>
      'پیش‌نویس و پیوست‌های ثبت‌نشده پاک می‌شوند و به صفحهٔ خانه برمی‌گردید.';

  @override
  String get captureDiscardBoth =>
      'صدا و متنی که نوشته‌اید حذف شوند یا فقط صدا؟';

  @override
  String get captureDiscardVoiceOnly => 'فقط صدا';

  @override
  String get duplicateLinkDiscardDraft => 'حذف پیش‌نویس';

  @override
  String get duplicateLinkOpen => 'باز کردن پیوند قبلی';

  @override
  String get duplicateLinkCopy => 'ذخیرهٔ یک نسخهٔ دیگر';

  @override
  String get onlineLinkPreviews => 'پیش‌نمایش آنلاین پیوندها';

  @override
  String get onlineLinkPreviewsHint =>
      'عنوان و تصویر از سایت پیوند دریافت می‌شود. این گزینه به‌طور پیش‌فرض روشن است. خلاصه‌سازی پیوند تابع تنظیمات هوش مصنوعی است.';

  @override
  String get linkNotValid => 'این شبیه لینک نیست.';

  @override
  String get captureKindNote => 'یادداشت';

  @override
  String get captureKinds => 'نوع چیزی که ثبت می‌کنید';

  @override
  String get captureRecording => 'در حال ضبط';

  @override
  String get linkKeptAsNote => 'این لینک نبود، برای همین یادداشت ماند.';

  @override
  String get captureFlickTitle => 'میان‌برهای دکمهٔ +';

  @override
  String get captureFlickSubtitle =>
      'دکمهٔ + را به چپ یا راست بکشید تا بدون باز کردن کادر ثبت، کار دلخواهتان را شروع کنید. یک لمس، ثبت یادداشت را باز می‌کند و لمس طولانی، دستیار را.';

  @override
  String get captureFlickLeft => 'به چپ بکشید';

  @override
  String get captureFlickRight => 'به راست بکشید';

  @override
  String get captureFlickOff => 'هیچ کاری';

  @override
  String get openLink => 'باز کردن لینک';

  @override
  String get copyLink => 'کپی لینک';

  @override
  String checklistProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString از $totalString';
  }

  @override
  String get checklistAllDone => 'همه انجام شد';

  @override
  String get chatGreeting => 'از یادداشت‌هایتان بپرسید';

  @override
  String get chatHint => 'چیزی بنویسید…';

  @override
  String get foreignImportTitle => 'درون‌ریزی یادداشت‌ها';

  @override
  String get foreignImportSubtitle =>
      'از گوگل کیپ، یا هر پوشه‌ای از فایل‌های ‏.md و ‏.txt';

  @override
  String get foreignImportWorking => 'دارم فایلت را می‌خوانم…';

  @override
  String foreignImportDone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '‏$countString یادداشت وارد شد.',
      one: 'یک یادداشت وارد شد.',
      zero: 'در آن فایل یادداشتی پیدا نشد.',
    );
    return '$_temp0';
  }

  @override
  String get foreignImportUnreadable =>
      'آن فایل خوانده نشد. همان ‏.zip دانلودشده، یا یک فایل ‏.json و ‏.md و ‏.txt را انتخاب کنید.';

  @override
  String get localModelPause => 'توقف موقت';

  @override
  String get localModelResume => 'ادامه';

  @override
  String get localModelStop => 'لغو';

  @override
  String localModelPaused(String done, String total) {
    return 'متوقف شده · $done از $total';
  }

  @override
  String localModelBytes(String done, String total) {
    return '$done از $total';
  }

  @override
  String get localModelLoading => 'در حال بالا آوردن مدل…';

  @override
  String get localModelStopTitle => 'دانلود لغو شود؟';

  @override
  String get localModelStopBody =>
      'هرچه تا حالا دانلود شده دور ریخته می‌شود و شروع دوباره از صفر خواهد بود. «توقف موقت» آن را نگه می‌دارد.';

  @override
  String get localModelManageInstalled => 'دانلود شده و روی گوشی آماده است';

  @override
  String get localModelManageMissing =>
      'هنوز دانلود نشده — دستیار برای کار آفلاین به آن نیاز دارد';

  @override
  String get localModelLoadFailed =>
      'مدل دانلود شده، ولی روی این گوشی بالا نیامد.';

  @override
  String get localModelLoadFailedDetail => 'چیزی که رانتایم گزارش کرد:';

  @override
  String get localModelTitle => 'مدل روی دستگاه';

  @override
  String get localModelExplained =>
      'Nex می‌تواند یک مدل زبانی را روی همین گوشی اجرا کند، طوری که چت بدون اینترنت کار کند و هیچ‌چیزی که می‌نویسید از دستگاه بیرون نرود. حجمش زیاد است و تا وقتی خودتان پاکش نکنید روی گوشی می‌ماند.';

  @override
  String get localModelQualityCaveat =>
      'مدل روی گوشی کوچک است و هیچ‌وقت به کیفیت مدل‌های ابری نمی‌رسد: برای کارهای ساده خوب است، ولی در سؤال‌های پیچیده و یادداشت‌های زیاد ممکن است اشتباه کند یا چیزی را جا بیندازد.';

  @override
  String get localModelDeviceCaveat =>
      'روی پردازندهٔ همین گوشی اجرا می‌شود، پس کیفیت کارش به خود گوشی بستگی دارد. روی دستگاه قدیمی‌تر یا کندتر جواب‌ها دیر می‌آیند، و اگر حافظه کم بیاید ممکن است مدل اصلاً بالا نیاید.';

  @override
  String localModelDownload(String size) {
    return 'دانلود · ‏$size گیگابایت';
  }

  @override
  String get localModelDownloading => 'در حال دانلود…';

  @override
  String localModelDownloadingPart(int index, int count) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'دانلود تکهٔ ‏$indexString از ‏$countString';
  }

  @override
  String get localModelJoining => 'در حال چسباندن تکه‌ها و بررسی‌شان…';

  @override
  String get localModelKeepOpen =>
      'می‌توانید از این صفحه بیرون بروید — دانلود ادامه پیدا می‌کند. بستن برنامه متوقفش می‌کند و دفعهٔ بعد از همان‌جا ادامه می‌دهد.';

  @override
  String get localModelReady => 'مدل آماده است. چت حالا آفلاین کار می‌کند.';

  @override
  String get localModelFailed =>
      'دانلود تمام نشد. دوباره بزنید — از همان‌جایی که ماند ادامه می‌دهد.';

  @override
  String localModelInstalled(String size) {
    return 'نصب‌شده · ‏$size گیگابایت روی این گوشی';
  }

  @override
  String get localModelDelete => 'حذف مدل';

  @override
  String get localModelDeleteTitle => 'مدل حذف شود؟';

  @override
  String get localModelDeleteBody =>
      'چت آفلاین تا وقتی دوباره دانلودش نکنید کار نمی‌کند. یادداشت‌هایتان دست‌نخورده می‌مانند.';

  @override
  String get localModelDeleted => 'مدل حذف شد.';

  @override
  String get localModelLicenseTitle => 'قبل از دانلود';

  @override
  String get localModelLicenseRead => 'متن کامل شرایط';

  @override
  String get localModelLicenseAccept => 'این شرایط را خوانده‌ام و می‌پذیرم';

  @override
  String get localModelBlockedPlatform =>
      'چت روی دستگاه فقط روی اندروید و آیفون کار می‌کند. این نسخه نمی‌تواند از آن استفاده کند.';

  @override
  String get localModelBlockedArchitecture =>
      'پردازندهٔ این گوشی از آن‌هایی نیست که مدل رویش اجرا می‌شود. به یک دستگاه ARM شصت‌وچهار بیتی نیاز دارد.';

  @override
  String localModelBlockedStorage(String size) {
    return 'فضای کافی نیست. دانلود موقع نصب حدود ‏$size گیگابایت فضای خالی لازم دارد.';
  }

  @override
  String get localModelBlockedUnpublished =>
      'هنوز مدلی برای دانلود در این نسخه موجود نیست.';

  @override
  String get tourNext => 'بعدی';

  @override
  String get tourDone => 'فهمیدم';

  @override
  String get tourSkip => 'بی‌خیال';

  @override
  String get tourCaptureTitle => 'همه چیز از اینجا شروع می‌شود';

  @override
  String get tourCaptureBody =>
      'بزنید تا بنویسید، یا صدا و عکس و فایل بگذارید. نگهش دارید، به‌جایش با دستیار حرف می‌زنید.';

  @override
  String get tourSearchTitle => 'هر چیزی را پیدا کنید';

  @override
  String get tourSearchBody =>
      'با کلمه بگردید، یا با معنای یادداشت. ‏tag:work یا ‏type:link هم کار می‌کند.';

  @override
  String get tourLibraryTitle => 'برچسب‌ها و پاک‌شده‌ها';

  @override
  String get tourLibraryBody =>
      'برچسب‌هایتان اینجاست، و هر چیزی که پاک کرده‌اید هم — تا مدتی.';

  @override
  String get tourSettingsTitle => 'به سلیقهٔ خودتان';

  @override
  String get tourSettingsBody =>
      'اسم، پوسته، زبان، پشتیبان‌گیری، و سرویس هوشی که خلاصه‌ها را می‌نویسد.';

  @override
  String get translate => 'ترجمه';

  @override
  String get translateSaveAsNote => 'ذخیره به‌عنوان یادداشت';

  @override
  String get translateSaved => 'به‌عنوان یادداشت تازه ذخیره شد.';

  @override
  String get chatSpeak => 'گفتن';

  @override
  String get chatTranscribing => 'دارم صدایت را می‌خوانم…';

  @override
  String get chatVoiceDone => 'تمام';

  @override
  String get chatTranscribeFailed => 'از آن ضبط چیزی درنیامد.';

  @override
  String get chatSend => 'فرستادن';

  @override
  String get chatIncompleteReply =>
      'پاسخ ناتمام ماند. پیام شما حفظ شده؛ دوباره تلاش کنید.';

  @override
  String get chatFailed =>
      'پاسخی دریافت نشد. پیام شما حفظ شده؛ دوباره تلاش کنید.';

  @override
  String get chatPromptSummarise => 'خلاصه کن این هفته چه ثبت کردم';

  @override
  String get chatPromptPlan => 'از یادداشت‌هایم یک فهرست کار بساز';

  @override
  String get chatPromptIdeas => 'بگو چه چیزی را دارم فراموش می‌کنم';

  @override
  String get assistantActionDone => 'به‌انجام رسید.';

  @override
  String assistantActionPartlyDone(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString تغییر از $totalString انجام شد و بعد یکی ناموفق ماند. پیش از درخواست دوباره، یادداشت‌ها را ببینید.';
  }

  @override
  String get assistantActionFailed => 'انجام نشد.';

  @override
  String get assistantConfirmCreate =>
      'این را به‌عنوان یادداشت تازه ذخیره کنم؟';

  @override
  String get assistantConfirmEdit => 'متن این یادداشت را جایگزین کنم؟';

  @override
  String get assistantConfirmDelete =>
      'این یادداشت را به حذف‌شده‌های اخیر ببرم؟';

  @override
  String get assistantConfirmTags => 'برچسب‌های این یادداشت را تغییر بدهم؟';

  @override
  String get assistantApply => 'انجام بده';

  @override
  String chatAboutNote(String note) {
    return 'دربارهٔ: $note';
  }

  @override
  String get chatHistory => 'گفت‌وگوها';

  @override
  String get chatHistoryEmpty => 'هنوز گفت‌وگویی ذخیره نشده.';

  @override
  String get chatNewConversation => 'گفت‌وگوی تازه';

  @override
  String get chatClearHistoryBody =>
      'همهٔ گفتگوها حذف شوند؟ برگرداندنشان ممکن نیست؛ به یادداشت‌هایتان دست زده نمی‌شود.';

  @override
  String get chatClearHistory => 'حذف همه گفت‌وگوها';

  @override
  String get assistant => 'دستیار';

  @override
  String get assistantNeedsIntelligence => 'دستیار به روشن بودن هوش نیاز دارد.';

  @override
  String get assistantTurnOnIntelligence => 'روشن کن';

  @override
  String get assistantSubtitle => 'پروفایل شما، سبک پاسخ و آنچه می‌بیند';

  @override
  String get assistantCreativity => 'خلاقیت';

  @override
  String get assistantCreativityPrecise => 'دقیق';

  @override
  String get assistantCreativityBalanced => 'متعادل';

  @override
  String get assistantCreativityInventive => 'خلاقانه';

  @override
  String get assistantLength => 'طول پاسخ';

  @override
  String get assistantLengthBrief => 'کوتاه';

  @override
  String get assistantLengthStandard => 'معمولی';

  @override
  String get assistantLengthFull => 'کامل';

  @override
  String get assistantUseTools => 'ابزارهایم را ببیند';

  @override
  String get assistantUseToolsSubtitle =>
      'کارهای پیشِ روی ابزارهایتان در دو هفتهٔ آینده همراه هر سؤال فرستاده می‌شود تا بتواند بگوید «این هفته چه چیزهایی سررسید دارد؟». از ابزارهای مالی و سلامت فقط تعدادشان.';

  @override
  String get assistantScope => 'فقط درباره یادداشت‌هایم';

  @override
  String get assistantScopeSubtitle =>
      'خاموش باشد به هر چیزی جواب می‌دهد، از جمله چیزهایی که در آن‌ها ضعیف است.';

  @override
  String get assistantInstructionHint => 'کمی طنز در جواب‌ها باشد';

  @override
  String get assistantInstructionSubtitle =>
      'یادداشت خودتان به دستیار، که همراه هر سؤال فرستاده می‌شود. لحن را عوض می‌کند، نه اینکه چه کارهایی مجاز است.';

  @override
  String get assistantContext => 'یادداشت‌هایی که می‌بیند';

  @override
  String get assistantContextSlow =>
      'فرستادن ۱۰۰ یادداشت یا بیشتر هر سؤال را کندتر می‌کند — مدل قبل از جواب دادن همه‌شان را می‌خواند. روی مدل روی گوشی خیلی محسوس است.';

  @override
  String get assistantContextNone => 'هیچ‌کدام';

  @override
  String assistantContextCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '‏$countString تای آخر';
  }

  @override
  String get askAboutNote => 'بپرس';

  @override
  String get saveSearch => 'ذخیره این جست‌وجو';

  @override
  String get savedSearches => 'ذخیره‌شده';

  @override
  String get savedViews => 'نماهای ذخیره‌شده';

  @override
  String get saveView => 'ذخیرهٔ نما';

  @override
  String get saveViewNameHint => 'نام نما';

  @override
  String get renameViewTitle => 'تغییر نام نما';

  @override
  String viewSaved(String name) {
    return '«$name» ذخیره شد';
  }

  @override
  String viewDeleted(String name) {
    return '«$name» حذف شد';
  }

  @override
  String get viewOptions => 'گزینه‌های نما';

  @override
  String savedViewsLimitReached(String limit) {
    return 'تا $limit نمای ذخیره‌شده می‌توانید داشته باشید. برای ذخیرهٔ نمای جدید، یکی را حذف کنید.';
  }

  @override
  String get recentSearches => 'اخیر';

  @override
  String get clearRecentSearches => 'پاک کردن جست‌وجوهای اخیر';

  @override
  String get pinToHome => 'سنجاق به صفحهٔ اصلی';

  @override
  String get unpinFromHome => 'برداشتن از صفحهٔ اصلی';

  @override
  String get toolPinned => 'به صفحهٔ اصلی سنجاق شد';

  @override
  String get toolUnpinned => 'از صفحهٔ اصلی برداشته شد';

  @override
  String get toolsPinHint => 'ابزاری را نگه دارید تا به صفحهٔ اصلی سنجاق شود.';

  @override
  String get toolsMessages => 'پیام‌های ذخیره‌شدهٔ خصوصی';

  @override
  String get toolsMessagesHint => 'فضایی خصوصی برای متن‌های شما';

  @override
  String get assistantConfirmMerge => 'این یادداشت‌ها را یکی کنم؟';

  @override
  String get assistantConfirmThread =>
      'این یادداشت‌ها را به یک رشته اضافه کنم؟';

  @override
  String get assistantConfirmChecklist => 'این را به چک‌لیست تبدیل کنم؟';

  @override
  String get assistantConfirmCheck => 'این آیتم را تیک بزنم؟';

  @override
  String get assistantConfirmUncheck => 'تیک این آیتم را بردارم؟';

  @override
  String get assistantConfirmCommitment => 'این مورد تکرارشونده را بگذارم؟';

  @override
  String get assistantConfirmCommitmentMet =>
      'این را انجام‌شده بزنم و ببرم به دفعهٔ بعد؟';

  @override
  String get assistantConfirmCommitmentDelete =>
      'این مورد تکرارشونده را بردارم؟';

  @override
  String get commitmentNotify => 'یادم بینداز';

  @override
  String get commitmentNotifyOn => 'وقتی سررسید شد یک اعلان';

  @override
  String get commitmentNotifyOff => 'فقط در خلاصه و همین صفحه';

  @override
  String get commitmentsTitle => 'موارد تکرارشونده';

  @override
  String get commitmentsEmpty =>
      'هنوز چیزی نیست.\nبیمه، اجاره، قرص هر هشت ساعت.';

  @override
  String get commitmentAdd => 'افزودن مورد تکرارشونده';

  @override
  String get commitmentEdit => 'ویرایش مورد تکرارشونده';

  @override
  String get commitmentDeleteTitle => 'این مورد تکرارشونده حذف شود؟';

  @override
  String get commitmentPaused => 'متوقف';

  @override
  String get commitmentTitleLabel => 'چه کاری';

  @override
  String get commitmentTitleHint => 'بیمهٔ ماشین';

  @override
  String get commitmentEvery => 'هر چند وقت';

  @override
  String get commitmentCount => 'هر';

  @override
  String get commitmentNextDue => 'دفعهٔ بعد';

  @override
  String get commitmentLead => 'چقدر زودتر یادم بیاور';

  @override
  String get commitmentAuto => 'خودکار';

  @override
  String get commitmentLeadNone => 'وقتی سررسید شد';

  @override
  String get commitmentWindow => 'فقط در این ساعت‌ها';

  @override
  String get commitmentWindowOff => 'هر ساعتی، حتی وقتی خوابی';

  @override
  String get commitmentWindowFrom => 'از';

  @override
  String get commitmentWindowTo => 'تا';

  @override
  String commitmentTally(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString از $totalString امروز';
  }

  @override
  String commitmentDueIn(String span) {
    return '$span دیگر';
  }

  @override
  String get commitmentDueNow => 'وقت انجامش رسیده';

  @override
  String get commitmentSnoozed => 'یادآوری به تعویق افتاده';

  @override
  String commitmentOverdue(String span) {
    return '$span عقب افتاده';
  }

  @override
  String commitmentLeadAuto(String span) {
    return 'خودکار ($span)';
  }

  @override
  String cadenceHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'هر $countString ساعت',
      one: 'هر ساعت',
    );
    return '$_temp0';
  }

  @override
  String cadenceDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'هر $countString روز',
      one: 'هر روز',
    );
    return '$_temp0';
  }

  @override
  String cadenceWeeks(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'هر $countString هفته',
      one: 'هر هفته',
    );
    return '$_temp0';
  }

  @override
  String cadenceMonths(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'هر $countString ماه',
      one: 'هر ماه',
    );
    return '$_temp0';
  }

  @override
  String cadenceYears(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'هر $countString سال',
      one: 'هر سال',
    );
    return '$_temp0';
  }

  @override
  String spanMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString دقیقه',
    );
    return '$_temp0';
  }

  @override
  String spanHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ساعت',
    );
    return '$_temp0';
  }

  @override
  String spanDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز',
    );
    return '$_temp0';
  }

  @override
  String get assistantConfirmSetting => 'این تنظیم را عوض کنم؟';

  @override
  String get briefEnabled => 'نمایش مرور';

  @override
  String get briefEnabledOn => 'هر روز بالای خط زمانی برایتان نوشته می‌شود.';

  @override
  String get briefEnabledOff =>
      'خاموش: خلاصه‌ای نوشته نمی‌شود و چیزی برای آن به سرویس فرستاده نمی‌شود.';

  @override
  String get briefTitle => 'مرور';

  @override
  String get briefSubtitle =>
      'کارتی که بالای یادداشت‌هاست. خودتان تعیین می‌کنید به چه درد بخورد.';

  @override
  String get briefStyleLabel => 'چه چیزی بنویسد';

  @override
  String get briefStyleAssistant => 'دستیار';

  @override
  String get briefStyleAssistantAbout =>
      'مدل یادداشت‌ها را می‌خواند و خلاصه را می‌نویسد.';

  @override
  String get briefStyleBlended => 'حقایق، به‌علاوهٔ یک نکته';

  @override
  String get briefStyleBlendedAbout =>
      'نکس دقیقاً می‌گوید چه چیزی سررسید دارد. مدل فقط آن یک چیزی را اضافه می‌کند که از کنار هم دیدن همه پیداست.';

  @override
  String get briefStyleReport => 'گزارش ساده';

  @override
  String get briefStyleReportAbout =>
      'چه چیزی عقب افتاده، چه چیزی سررسید دارد، چه چیزی نیمه‌کاره است. هیچ‌چیز جایی فرستاده نمی‌شود.';

  @override
  String get briefStylePlanner => 'برنامه‌ریز';

  @override
  String get briefStylePlannerAbout =>
      'همان حقایق، به‌علاوهٔ یک پیشنهاد برای قدم بعدی — فقط پیشنهاد؛ هیچ‌چیز تغییر نمی‌کند.';

  @override
  String get briefStyleCustom => 'خلاصهٔ دلخواه من';

  @override
  String get briefStyleCustomAbout =>
      'خودتان توضیح می‌دهید چه چیزی برایتان بگوید.';

  @override
  String get briefOffline =>
      'بدون ارائه‌دهنده، بدون کلید و بدون اینترنت کار می‌کند.';

  @override
  String get briefNeedsAi =>
      'این یکی به هوش مصنوعی روشن نیاز دارد. گزارش ساده تنها گزینه‌ای است که بدون آن کار می‌کند.';

  @override
  String get briefInstructionLabel => 'می‌خواهید چه بگوید';

  @override
  String get briefInstructionHint =>
      'فقط کارهای عقب‌افتاده. بدون سلام و احوال‌پرسی.';

  @override
  String get briefLanguageShared =>
      'یک تنظیم مشترک: دستیار هم با همین زبان جواب می‌دهد و رونویسی و خلاصه‌ها هم با همین برمی‌گردند.';

  @override
  String get briefLengthLabel => 'چقدر باشد';

  @override
  String briefLineOverdue(String title, String span) {
    return '$title — $span عقب افتاده';
  }

  @override
  String briefLineDue(String title, String span) {
    return '$title — تا $span دیگر';
  }

  @override
  String briefLineAt(String title, String when) {
    return '$title — $when';
  }

  @override
  String briefWhenToday(String time) {
    return 'امروز ساعت $time';
  }

  @override
  String briefWhenTomorrow(String time) {
    return 'فردا ساعت $time';
  }

  @override
  String briefWhenOn(String day, String time) {
    return '$day ساعت $time';
  }

  @override
  String briefLineChecklist(String title, int remaining, int total) {
    final intl.NumberFormat remainingNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String remainingString = remainingNumberFormat.format(remaining);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$title — $remainingString از $totalString باقی مانده';
  }

  @override
  String get commitmentsAbout =>
      'نکس تاریخ بعدی هر کدام را نگه می‌دارد، در خلاصهٔ روز می‌آوردشان، و می‌تواند پیش از رسیدن موعد اعلان بفرستد.';

  @override
  String get commitmentsOverdue => 'عقب‌افتاده';

  @override
  String get commitmentsComingUp => 'در پیش';

  @override
  String get commitmentsRested => 'متوقف';

  @override
  String commitmentsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString مورد تکرارشونده',
      one: '۱ مورد تکرارشونده',
    );
    return '$_temp0';
  }

  @override
  String get assistantConfirmRemind => 'این یادآور را بگذارم؟';

  @override
  String get assistantConfirmRemindClear => 'یادآور این یادداشت را بردارم؟';

  @override
  String get assistantConfirmPin => 'این یادداشت را بالا سنجاق کنم؟';

  @override
  String get assistantConfirmUnpin => 'سنجاق این یادداشت را بردارم؟';

  @override
  String get assistantConfirmTitle => 'برای این یادداشت عنوان بگذارم؟';

  @override
  String get assistantConfirmTitleClear => 'عنوان این یادداشت را بردارم؟';

  @override
  String get assistantConfirmRestore =>
      'این یادداشت را از حذف‌شده‌ها برگردانم؟';

  @override
  String get assistantConfirmRenameTag => 'نام این تگ را همه‌جا عوض کنم؟';

  @override
  String get assistantConfirmTagColor => 'رنگ این تگ را عوض کنم؟';

  @override
  String get remind => 'یادآوری';

  @override
  String get remindLater => 'یک ساعت دیگر';

  @override
  String get remindEvening => 'امشب';

  @override
  String get remindTomorrow => 'فردا صبح';

  @override
  String get remindNextWeek => 'هفته بعد';

  @override
  String get remindPick => 'انتخاب زمان…';

  @override
  String get remindClear => 'حذف یادآوری';

  @override
  String get scheduleTitle => 'زمان‌بندی یادداشت';

  @override
  String get scheduleInMonth => 'یک ماه بعد';

  @override
  String get scheduleInYear => 'یک سال بعد';

  @override
  String scheduleActionToday(String time) {
    return 'امروز ساعت $time می‌رسد';
  }

  @override
  String scheduleActionTomorrow(String time) {
    return 'فردا ساعت $time می‌رسد';
  }

  @override
  String scheduleActionOn(String date, String time) {
    return '$date ساعت $time می‌رسد';
  }

  @override
  String scheduleSet(String when) {
    return 'زمان‌بندی شد؛ $when می‌رسد';
  }

  @override
  String get scheduleFailed => 'این یادداشت زمان‌بندی نشد';

  @override
  String get scheduleHint => 'برای فرستادن در زمانی دیگر، ↑ را نگه دارید';

  @override
  String scheduledInDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز دیگر',
      one: 'فردا',
    );
    return '$_temp0';
  }

  @override
  String libraryScheduledCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت در راه',
      one: 'یک یادداشت در راه',
      zero: 'یادداشت‌های در راه',
    );
    return '$_temp0';
  }

  @override
  String get scheduledTitle => 'زمان‌بندی‌شده‌ها';

  @override
  String get scheduledSubtitle => 'یادداشت‌هایی که در راه‌اند';

  @override
  String get scheduledEmpty =>
      'چیزی زمان‌بندی نشده است. هنگام نوشتن یادداشت، دکمهٔ ارسال را نگه دارید تا بعداً برسد.';

  @override
  String scheduledArrives(String when) {
    return 'می‌رسد: $when';
  }

  @override
  String scheduledWritten(String when) {
    return 'نوشته‌شده: $when';
  }

  @override
  String get scheduledSendNow => 'همین حالا برسد';

  @override
  String get scheduledChangeTime => 'تغییر زمان';

  @override
  String get scheduledDiscard => 'دور انداختن';

  @override
  String get scheduledDiscardConfirm =>
      'این یادداشتِ منتظر دور انداخته شود؟ به «اخیراً حذف‌شده» می‌رود و تا خالی شدن سطل بازیافت همان‌جا می‌ماند.';

  @override
  String get cycleStagePeriod => 'پریود';

  @override
  String get cycleStageFollicular => 'فاز فولیکولار';

  @override
  String get cycleStageFertile => 'دورهٔ باروری';

  @override
  String get cycleStageLuteal => 'فاز لوتئال';

  @override
  String cycleStageAbout(String stage, String day) {
    return '$stage · روز $day';
  }

  @override
  String get cycleRingHint =>
      'برای دیدن هر روز، حلقه را لمس کنید؛ با لمس وسط به امروز برمی‌گردید.';

  @override
  String get cycleRingBack => 'برگشت به امروز';

  @override
  String get cycleTipTitle => 'برای امروز';

  @override
  String get cycleTipPeriod1 =>
      'گرما کمک می‌کند: کیسهٔ آب گرم روی زیر شکم یا کمر، دل‌درد را آرام‌تر می‌کند.';

  @override
  String get cycleTipPeriod2 =>
      'کمی بیشتر از همیشه آب بنوشید و نمک کمتری بخورید؛ به نفخ کمک می‌کند.';

  @override
  String get cycleTipPeriod3 =>
      'غذاهای آهن‌دار — عدس، اسفناج، خرما — کمبودی را که پریود ایجاد می‌کند جبران می‌کنند.';

  @override
  String get cycleTipPeriod4 =>
      'استراحت در این روزها تجمل نیست. یک روز آرام‌تر هم روز خوبی است.';

  @override
  String get cycleTipFollicular1 =>
      'انرژی معمولاً حالا بالا می‌رود؛ زمان خوبی برای شروع یک کار تازه است.';

  @override
  String get cycleTipFollicular2 =>
      'خیلی‌ها در این روزها ذهن روشن‌تر و حال اجتماعی‌تری دارند. کارهای شلوغ را برای حالا بگذارید.';

  @override
  String get cycleTipFollicular3 =>
      'ورزش سنگین‌تر معمولاً در این فاز راحت‌تر است.';

  @override
  String get cycleTipFollicular4 =>
      'سبزیجات تازه و پروتئین به بدن کمک می‌کند بعد از پریود دوباره جان بگیرد.';

  @override
  String get cycleTipFertile1 => 'طبق تخمین، این بارورترین بخش چرخه است.';

  @override
  String get cycleTipFertile2 =>
      'بعضی‌ها ترشحات شفاف و کشسان یا دردی خفیف در یک سمت حس می‌کنند؛ هر دو در این روزها رایج است.';

  @override
  String get cycleTipFertile3 =>
      'اعتمادبه‌نفس و انرژی معمولاً حوالی تخمک‌گذاری به اوج می‌رسد. از آن لذت ببرید.';

  @override
  String get cycleTipFertile4 =>
      'اگر قصد بارداری دارید، این روزها مهم‌ترین روزها هستند.';

  @override
  String get cycleTipLuteal1 =>
      'هوس خوراکی در این روزها رایج است. کربوهیدرات‌های کامل و کمی شکلات تلخ دوستان خوبی‌اند.';

  @override
  String get cycleTipLuteal2 =>
      'حساس‌تر بودن در این روزها طبیعی است. با خودتان مهربان باشید.';

  @override
  String get cycleTipLuteal3 =>
      'غذاهای پرمنیزیم — مغزها، دانه‌ها، موز — ممکن است تنش پیش از پریود را کم کند.';

  @override
  String get cycleTipLuteal4 =>
      'ورزش سبک‌تر — پیاده‌روی، کشش، یوگا — معمولاً حالا بهتر است.';

  @override
  String cycleEndCheck(String days) {
    return 'پریودتان تمام شده؟ $days روز پیش شروع شد.';
  }

  @override
  String get cycleEndCheckYes => 'بله، تمام شد';

  @override
  String get cycleEndCheckNo => 'هنوز ادامه دارد';

  @override
  String get cycleQuickMood => 'امروز حالتان چطور است؟';

  @override
  String get cycleTitle => 'چرخه';

  @override
  String get cycleSubtitle => 'چرخهٔ شما، فقط روی همین گوشی';

  @override
  String get cycleWelcome => 'چند سؤال برای شروع';

  @override
  String get cycleWelcomeBody =>
      'هرچه را می‌دانید جواب دهید؛ بقیه را Nex از ثبت‌هایتان یاد می‌گیرد. همه‌چیز فقط روی همین گوشی می‌ماند.';

  @override
  String get cycleAskLastStart => 'آخرین پریود کِی شروع شد؟';

  @override
  String get cycleAskPeriodLength => 'معمولاً چند روز طول می‌کشد؟';

  @override
  String get cycleAskCycleLength => 'فاصلهٔ شروع دو پریود معمولاً چند روز است؟';

  @override
  String get cycleDontKnow => 'نمی‌دانم';

  @override
  String get cyclePickDate => 'انتخاب تاریخ';

  @override
  String cycleDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز';
  }

  @override
  String get cycleBegin => 'شروع';

  @override
  String cycleDayOfPeriod(String day) {
    return 'پریود، روز $day';
  }

  @override
  String cyclePeriodDay(String day) {
    return 'روز $day از این پریود';
  }

  @override
  String cycleDaysUntil(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز تا پریود بعدی';
  }

  @override
  String get cycleDueToday => 'پریود ممکن است امروز شروع شود';

  @override
  String cycleLate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز تأخیر';
  }

  @override
  String cycleDayOfCycle(String day) {
    return 'روز $day از چرخه';
  }

  @override
  String cycleLikelyBetween(String from, String to) {
    return 'احتمالاً بین $from تا $to';
  }

  @override
  String get cycleForecastPaused =>
      'بازهٔ تخمینی گذشته است. با ثبت شروع پریود بعدی، پیش‌بینی تقویم دوباره محاسبه می‌شود.';

  @override
  String get cycleStageUnknown => 'زمان‌بندی نامشخص';

  @override
  String get cycleConfidenceLow => 'هنوز در حال شناختن چرخهٔ شما';

  @override
  String get cycleConfidenceMedium => 'چرخه‌تان کم‌کم شناخته می‌شود';

  @override
  String get cycleConfidenceHigh => 'بر اساس چرخه‌های منظم شما';

  @override
  String get cycleFertileNow => 'روزهای احتمالی باروری';

  @override
  String get cyclePeriodStarted => 'پریود شروع شد';

  @override
  String get cyclePeriodEnded => 'پریود تمام شد';

  @override
  String get cycleAnotherDay => 'روز دیگری؟';

  @override
  String get cycleLogToday => 'ثبت امروز';

  @override
  String get cycleNothingLogged => 'هنوز چیزی ثبت نشده';

  @override
  String get cycleDayToday => 'امروز';

  @override
  String get cycleDayOvulation => 'احتمال تخمک‌گذاری';

  @override
  String get cycleDayLogged => 'ثبت‌شده';

  @override
  String get cycleWriteFailed => 'تغییرات ذخیره نشد. دوباره امتحان کنید.';

  @override
  String get cyclePeriodOverlap =>
      'این تاریخ‌ها با دورهٔ دیگری هم‌پوشانی دارند. تاریخ‌ها را تغییر دهید یا اول آن دوره را حذف کنید.';

  @override
  String get cycleLegendOvulation => 'احتمال تخمک‌گذاری';

  @override
  String get cycleLegendPeriod => 'پریود';

  @override
  String get cycleLegendPredicted => 'پیش‌بینی';

  @override
  String get cycleLegendFertile => 'پنجرهٔ باروری';

  @override
  String get cycleInsights => 'میانگین‌های شما';

  @override
  String get cycleLengthHistory => 'طول چرخه‌های اخیر';

  @override
  String get cycleAverageCycle => 'چرخه';

  @override
  String get cycleCyclesCounted => 'چرخه‌های شمرده‌شده';

  @override
  String get cycleHistory => 'پریودهای گذشته';

  @override
  String get cycleOngoing => 'ادامه دارد';

  @override
  String get cycleEditPeriod => 'ویرایش پریود';

  @override
  String get cycleStart => 'شروع';

  @override
  String get cycleEnd => 'پایان';

  @override
  String get cycleDeletePeriod => 'حذف این پریود';

  @override
  String get cycleDeletePeriodConfirm =>
      'این پریود از سابقه‌تان حذف می‌شود و برگشت‌پذیر نیست. اگر فقط اشتباه ثبت شده، بهتر است تاریخ‌هایش را اصلاح کنید.';

  @override
  String get cycleDisclaimer =>
      'پیش‌بینی‌ها تخمینی از سابقهٔ خود شماست. «چرخه» روش پیشگیری از بارداری نیست و جای پزشک را نمی‌گیرد.';

  @override
  String get cyclePrivacy =>
      'فقط روی همین گوشی و در بکاپ‌هایتان نگه داشته می‌شود و فقط اگر اجازه دهید دستیار آن را ببیند، برای سرویس هوش مصنوعی فرستاده می‌شود.';

  @override
  String get cycleAlertLate =>
      'پریود دیرتر از همیشه است. استرس، سفر و بیماری همه می‌توانند باعثش شوند؛ اگر ادامه پیدا کرد یا احتمال بارداری هست، بهتر است بررسی کنید.';

  @override
  String get cycleAlertLongPeriod =>
      'این پریود بیش از هشت روز طول کشیده است. اگر ادامه دارد یا خیلی شدید است، با پزشک صحبت کنید.';

  @override
  String get cycleAlertShortCycle =>
      'چرخهٔ آخر کوتاه‌تر از ۲۱ روز بود. یک چرخهٔ کوتاه رایج است؛ اگر زیاد تکرار شد، به پزشک بگویید.';

  @override
  String get cycleAlertLongCycle =>
      'چرخهٔ آخر بیشتر از ۳۸ روز طول کشید. اگر چرخه‌ها همین‌قدر طولانی ماندند، به پزشک بگویید.';

  @override
  String get cycleAlertIrregular =>
      'طول چرخه‌هایتان بیش از یک هفته فرق می‌کند، پس پیش‌بینی‌ها بازهٔ پهنی دارند. اگر این برایتان تازه است، پزشک می‌تواند کمک کند.';

  @override
  String get cycleNotAdvice => 'این توصیهٔ پزشکی نیست.';

  @override
  String get cycleFlow => 'خونریزی';

  @override
  String get cycleFlowNone => 'ندارد';

  @override
  String get cycleFlowSpotting => 'لکه‌بینی';

  @override
  String get cycleFlowLight => 'کم';

  @override
  String get cycleFlowMedium => 'متوسط';

  @override
  String get cycleFlowHeavy => 'زیاد';

  @override
  String get cycleMood => 'حال';

  @override
  String get cycleMoodLow => 'بی‌حوصله';

  @override
  String get cycleMoodSensitive => 'حساس';

  @override
  String get cycleMoodCalm => 'آرام';

  @override
  String get cycleMoodGood => 'خوب';

  @override
  String get cycleMoodGreat => 'عالی';

  @override
  String get cycleEnergy => 'انرژی';

  @override
  String get cycleSymptoms => 'علائم';

  @override
  String get cycleSymptomCramps => 'دل‌درد';

  @override
  String get cycleSymptomHeadache => 'سردرد';

  @override
  String get cycleSymptomBackPain => 'کمردرد';

  @override
  String get cycleSymptomBloating => 'نفخ';

  @override
  String get cycleSymptomBreastTenderness => 'حساسیت سینه';

  @override
  String get cycleSymptomAcne => 'جوش';

  @override
  String get cycleSymptomNausea => 'حالت تهوع';

  @override
  String get cycleSymptomFatigue => 'خستگی';

  @override
  String get cycleSymptomCravings => 'هوس خوردن';

  @override
  String get cycleSymptomInsomnia => 'بدخوابی';

  @override
  String get cycleSymptomDizziness => 'سرگیجه';

  @override
  String get cycleSymptomDischarge => 'ترشحات';

  @override
  String get cyclePainRelief => 'مسکن خوردم';

  @override
  String get cycleIntimacy => 'رابطه';

  @override
  String get cyclePillTaken => 'قرص را خوردم';

  @override
  String get cycleNote => 'یادداشت';

  @override
  String get cycleStartHere => 'پریود در این روز شروع شد';

  @override
  String get cycleEndHere => 'پریود در این روز تمام شد';

  @override
  String get cycleSettings => 'تنظیمات چرخه';

  @override
  String get cycleReminders => 'یادآورها';

  @override
  String get cycleRemindSoon => 'دو روز قبل از پریود';

  @override
  String get cycleRemindLog => 'هر شب در روزهای پریود، برای ثبت';

  @override
  String get cycleRemindPill => 'قرص روزانه';

  @override
  String get cycleRemindersHint =>
      'اعلان‌ها فقط «یادآور Nex» می‌گویند، نه اینکه درباره چیست.';

  @override
  String get cycleTypicalLengths => 'طول‌های معمول';

  @override
  String get cycleDeleteAll => 'حذف همهٔ داده‌های چرخه';

  @override
  String get cycleDeleteAllConfirm =>
      'همهٔ پریودها، روزهای ثبت‌شده و این تنظیمات از این گوشی حذف می‌شوند و بکاپ‌های روی این گوشی با بکاپی جایگزین می‌شوند که آن‌ها را ندارد. به یادداشت‌هایتان دست زده نمی‌شود. نسخه‌هایی که در پوشه‌ای ذخیره یا جایی فرستاده‌اید تغییر نمی‌کنند. این کار برگشت‌پذیر نیست.';

  @override
  String get cycleDeleted => 'داده‌های چرخه حذف شد';

  @override
  String get cycleNotifyTitle => 'یادآور Nex';

  @override
  String get cycleNotifySoon => 'یادآوری برای روزهای پیش رو';

  @override
  String get cycleNotifyLog => 'وقت ثبت امروز است';

  @override
  String get cycleNotifyPill => 'یادآور روزانهٔ شما';

  @override
  String get cycleTurnOffTitle => '«چرخه» خاموش شود؟';

  @override
  String get cycleTurnOffBody =>
      'صفحه و یادآورهایش حذف می‌شوند. داده‌های چرخه برای وقتی که دوباره روشنش کردید بمانند، یا همین حالا حذف شوند؟';

  @override
  String get cycleTurnOffKeep => 'داده‌ها بمانند';

  @override
  String get cycleTurnOffDelete => 'حذف داده‌ها';

  @override
  String get cycleMode => 'حالت';

  @override
  String get cycleModeNormal => 'ثبت چرخه';

  @override
  String get cycleModeConceive => 'اقدام به بارداری';

  @override
  String get cycleModePregnant => 'باردار';

  @override
  String get cycleModeBreastfeeding => 'شیردهی';

  @override
  String get cycleModeMenopause => 'پیش‌یائسگی یا یائسگی';

  @override
  String get cycleModeNormalHint => 'پیش‌بینی، پنجرهٔ باروری و هشدارهای ملایم.';

  @override
  String get cycleModeConceiveHint =>
      'پنجرهٔ باروری و تخمک‌گذاری احتمالی، در صدر صفحه.';

  @override
  String get cycleModePregnantHint =>
      'به‌جای پیش‌بینی، هفته‌های بارداری و زمان احتمالی زایمان.';

  @override
  String get cycleModeOffHint =>
      'پیش‌بینی خاموش است؛ ثبت پریود و روزها ادامه دارد.';

  @override
  String get cyclePredictionsOff =>
      'در این حالت پیش‌بینی خاموش است. ثبت مثل همیشه کار می‌کند.';

  @override
  String get cycleFertileToday => 'روز احتمالی باروری';

  @override
  String cycleUntilFertile(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز تا پنجرهٔ باروری';
  }

  @override
  String cycleOvulationOn(String date) {
    return 'تخمک‌گذاری احتمالی: $date';
  }

  @override
  String cyclePregnancyWeek(String weeks, String days) {
    return 'هفتهٔ $weeks، روز $days';
  }

  @override
  String cycleDueDate(String date) {
    return 'زمان احتمالی زایمان: $date';
  }

  @override
  String cycleTrimester(String n) {
    return 'سه‌ماههٔ $n';
  }

  @override
  String cycleDaysToGo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز مانده';
  }

  @override
  String get cyclePregnancyStart => 'اولین روز آخرین پریود';

  @override
  String get cycleKnowDueDate => 'تاریخ زایمان را می‌دانم';

  @override
  String get cyclePregnancyNote =>
      'هفته‌ها از اولین روز آخرین پریود شمرده می‌شوند، همان‌طور که پزشک‌ها می‌شمارند.';

  @override
  String get cyclePatterns => 'الگوها';

  @override
  String get cyclePatternsEmpty =>
      'بعد از چند چرخه که علائم ثبت شده باشد، الگوها اینجا پیدا می‌شوند.';

  @override
  String cyclePatternBefore(String symptom, String days) {
    return '$symptom: معمولاً حدود $days قبل از پریود';
  }

  @override
  String cyclePatternDuring(String symptom) {
    return '$symptom: معمولاً در روزهای پریود';
  }

  @override
  String cyclePatternOvulation(String symptom) {
    return '$symptom: معمولاً حوالی تخمک‌گذاری';
  }

  @override
  String get cycleReport => 'گزارش برای پزشک';

  @override
  String get cycleReportTitle => 'گزارش چرخه';

  @override
  String cycleReportMade(String date) {
    return 'تهیه‌شده با Nex در $date';
  }

  @override
  String get cycleReportLmp => 'آخرین پریود';

  @override
  String get cycleReportNext => 'پریود بعدی (احتمالی)';

  @override
  String get cycleReportPeriods => 'پریودهای اخیر';

  @override
  String get cycleReportCycleLength => 'طول چرخه';

  @override
  String get cycleReportVariation => 'نوسان';

  @override
  String get cycleReportSymptoms => 'علائم در شش ماه اخیر';

  @override
  String get cycleReportSave => 'ذخیرهٔ PDF';

  @override
  String get cycleReportSaved => 'گزارش ذخیره شد';

  @override
  String get cycleAssistantAccess => 'دستیار بتواند «چرخه» را ببیند';

  @override
  String get cycleAssistantAccessHint =>
      'اگر روشن باشد، فقط وقتی از دستیار دربارهٔ چرخه بپرسید، خلاصه‌ای از آن برای سرویس هوش مصنوعی‌تان فرستاده می‌شود. به‌طور پیش‌فرض خاموش است.';

  @override
  String get cycleFertilitySigns => 'نشانه‌های باروری';

  @override
  String get cycleTemperature => 'دمای بدن هنگام بیدار شدن (°C)';

  @override
  String get cycleTemperatureHint => 'هنگام بیدار شدن، بین ۳۴ تا ۴۳ درجه';

  @override
  String get cycleTemperatureInvalid => 'دمایی بین ۳۴ و ۴۳ درجه وارد کنید.';

  @override
  String get cycleOvulationTest => 'تست تخمک‌گذاری';

  @override
  String get cycleTestNegative => 'منفی';

  @override
  String get cycleTestPositive => 'مثبت';

  @override
  String get cycleMucus => 'ترشحات دهانهٔ رحم';

  @override
  String get cycleMucusDry => 'خشک';

  @override
  String get cycleMucusSticky => 'چسبنده';

  @override
  String get cycleMucusCreamy => 'کرمی';

  @override
  String get cycleMucusWatery => 'آبکی';

  @override
  String get cycleMucusEggWhite => 'شبیه سفیدهٔ تخم‌مرغ';

  @override
  String cyclePositiveTest(String date) {
    return 'تست تخمک‌گذاری $date مثبت بود: تخمک‌گذاری احتمالاً تا یکی دو روز بعد است.';
  }

  @override
  String get cycleBabyArrived => 'فرزندتان به دنیا آمده؟';

  @override
  String get cycleBabyArrivedBody =>
      'مبارک باشد. با «شیردهی» ثبت بدون پیش‌بینی ادامه پیدا می‌کند؛ یا به ثبت چرخه برگردید.';

  @override
  String get cycleGreetingMorning => 'صبحت بخیر';

  @override
  String get cycleGreetingAfternoon => 'روزت بخیر';

  @override
  String get cycleGreetingEvening => 'عصرت بخیر';

  @override
  String get cycleGreetingNight => 'شبت آرام';

  @override
  String get cycleWhisperPeriod => 'امروز با خودت مهربان‌تر باش.';

  @override
  String get cycleWhisperSoon =>
      'پریودت نزدیکه؛ کمی استراحت بیشتر، مهربانی با خودته.';

  @override
  String get cycleWhisperFertile => 'این روزها معمولاً انرژی‌ات در اوج است.';

  @override
  String get cycleWhisperCalm => 'هر روز از چرخه، بخشی از ریتم خود توست.';

  @override
  String get cycleWhisperPregnant => 'دو ضربان، یک ریتم آرام.';

  @override
  String get cycleGentle => 'همراهی مهربان';

  @override
  String get cycleGentleHint =>
      'در روزهایی که معمولاً سخت‌ترند — کمی پیش از پریود و روزهای اول آن، یا وقتی حالِ گرفته، حساس یا درد ثبت کرده‌اید — دستیار نرم‌تر و صبورتر جواب می‌دهد و هرگز حرفی از چرخه‌تان نمی‌زند. فقط یک جمله دربارهٔ لحن برای سرویس هوش مصنوعی فرستاده می‌شود، نه داده‌های چرخه. پیش‌فرض خاموش است.';

  @override
  String get cycleProfileAbout =>
      'چرخهٔ قاعدگی‌ات را دنبال می‌کند و پریود بعدی و روزهای باروری را از روی سابقهٔ خودت پیش‌بینی می‌کند.\nبا ثبت حال و علائم، الگوهای بدنت را نشانت می‌دهد و اگر بخواهی دستیار هم در روزهای سخت‌تر همراه مهربان‌تری می‌شود.\nهمه‌چیز فقط روی همین گوشی می‌ماند.';

  @override
  String get localModelChoose => 'مدل';

  @override
  String get localModelOnPhone => 'روی این گوشی';

  @override
  String localModelPartial(String size) {
    return '$size دانلود شده';
  }

  @override
  String localModelNoticeTitle(String model) {
    return 'در حال دانلود $model';
  }

  @override
  String get chatLookedSearch => 'در یادداشت‌ها جست‌وجو کرد';

  @override
  String get chatLookedCycle => 'خلاصهٔ «چرخه» را خواند';

  @override
  String get chatLookedThreads => 'رشته‌ها را نگاه کرد';

  @override
  String get chatLookedNotes => 'یادداشت‌های مرتبط را خواند';

  @override
  String get chatLookedTags => 'برچسب‌ها را نگاه کرد';

  @override
  String get chatLookedCommitments => 'موارد تکرارشونده را نگاه کرد';

  @override
  String get chatLookedDeleted => 'در حذف‌شده‌های اخیر نگاه کرد';

  @override
  String get searchModelTitle => 'جست‌وجوی روی دستگاه';

  @override
  String get searchModelExplained =>
      'EmbeddingGemma 2 کاری می‌کند Nex یادداشت‌ها را بر اساس معنایشان، روی همین گوشی، پیدا کند — در جست‌وجو، در یادداشت‌های مرتبط و وقتی دستیار دنبال چیزی می‌گردد. چت نمی‌کند و چیزی نمی‌نویسد؛ فقط پیدا می‌کند. هیچ‌چیزی که می‌نویسید برای آن جایی فرستاده نمی‌شود و بدون اینترنت هم کار می‌کند.';

  @override
  String get searchModelReady =>
      'جست‌وجوی روی دستگاه آماده است. یادداشت‌هایتان در پس‌زمینه برایش آماده می‌شوند.';

  @override
  String get searchModelDeleteBody =>
      'جست‌وجوی معنایی به سرویس هوش مصنوعی‌تان برمی‌گردد، اگر آن را داشته باشد. یادداشت‌هایتان دست‌نخورده می‌مانند.';

  @override
  String get searchModelRowOn =>
      'روشن — یادداشت‌ها را روی همین گوشی بر اساس معنا پیدا می‌کند';

  @override
  String get searchModelRowOff =>
      'پیدا کردن یادداشت بر اساس معنا، بدون اینترنت';

  @override
  String get localModelRetry => 'دوباره بالا آوردن مدل';

  @override
  String get remindTitle => 'تنظیم یادآور';

  @override
  String get remindDayToday => 'امروز';

  @override
  String get remindDayTomorrow => 'فردا';

  @override
  String remindActionToday(String time) {
    return 'امروز ساعت $time یادآوری کن';
  }

  @override
  String remindActionTomorrow(String time) {
    return 'فردا ساعت $time یادآوری کن';
  }

  @override
  String remindActionOn(String date, String time) {
    return '$date ساعت $time یادآوری کن';
  }

  @override
  String get remindPast => 'آن لحظه گذشته است';

  @override
  String get nudgeTitle => 'یادآوری روزانه';

  @override
  String get nudgeSubtitle =>
      'روزی یک اعلان، سر ساعتی که خودتان انتخاب می‌کنید';

  @override
  String get nudgeMemoriesTitle => 'در چنین روزی';

  @override
  String get nudgeMemoriesSubtitle =>
      'روزی که چیزی سررسید ندارد، یادداشتی را که سال‌های پیش در همین تاریخ نوشته‌اید دوباره نشانتان می‌دهد';

  @override
  String get nudgeTime => 'ساعت';

  @override
  String nudgeGreetingMorning(String name) {
    return 'صبح بخیر، $name';
  }

  @override
  String nudgeGreetingDay(String name) {
    return 'سلام، $name';
  }

  @override
  String get nudgeGreetingPlain => 'Nex';

  @override
  String get localModelLicenseGloss =>
      'خلاصه‌اش: مدل مال سازنده‌اش است، شرایط خودش را دارد، و دانلودش یعنی پذیرفتن آن شرایط.';

  @override
  String timeMinutesShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString دقیقه';
  }

  @override
  String timeHoursShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ساعت';
  }

  @override
  String timeDaysShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز';
  }

  @override
  String get remindOverdue => 'عقب‌افتاده';

  @override
  String remindWhenToday(String time) {
    return 'امروز ساعت $time';
  }

  @override
  String remindWhenTomorrow(String time) {
    return 'فردا ساعت $time';
  }

  @override
  String remindWhenOn(String date, String time) {
    return '$date ساعت $time';
  }

  @override
  String remindCurrent(String when) {
    return 'تنظیم‌شده برای $when';
  }

  @override
  String get swipeNoneHint => 'این لبه کاری نمی‌کند';

  @override
  String get swipeDeleteHint => 'یادداشت را به حذف‌شده‌های اخیر می‌برد';

  @override
  String get swipeAddTagHint => 'انتخاب برچسب برای یادداشت';

  @override
  String get swipePinHint => 'یادداشت را بالای تایم‌لاین نگه می‌دارد';

  @override
  String get swipeRemindHint => 'انتخاب اینکه کِی برگردد';

  @override
  String get swipeShareHint => 'یادداشت را به برنامهٔ دیگری بفرستید';

  @override
  String get swipeAskHint => 'دستیار را روی همین یادداشت باز می‌کند';

  @override
  String get filePreviewTooLarge =>
      'برای نمایش اینجا بزرگ است — با برنامهٔ دیگری بازش کنید.';

  @override
  String filePreviewUnreadable(String error) {
    return 'این فایل خوانده نشد — $error';
  }

  @override
  String tableTruncated(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'فقط $countString سطر اول نشان داده شده است.';
  }

  @override
  String get formatBold => 'پررنگ';

  @override
  String get formatItalic => 'کج';

  @override
  String get formatMono => 'مونو';

  @override
  String get formatStrikethrough => 'خط‌خورده';

  @override
  String get formatQuote => 'نقل‌قول';

  @override
  String get formatLink => 'پیوند';

  @override
  String get formatClear => 'ساده';

  @override
  String get documentTruncated =>
      'فقط ابتدای این سند نشان داده شده است — برای بقیه با برنامهٔ دیگری بازش کنید.';

  @override
  String get documentUnreadable => 'این سند اینجا نمایش داده نشد.';

  @override
  String get downloadStopped => 'دانلود قطع شد';

  @override
  String get resumeDownload => 'ادامه';

  @override
  String get updateDownloadingTitle => 'در حال دانلود به‌روزرسانی';

  @override
  String get updateReadyTitle => 'به‌روزرسانی آماده است';

  @override
  String get updateReadyBody => 'برای نصب ضربه بزنید';

  @override
  String get expandCard => 'نمایش کامل';

  @override
  String get collapseCard => 'نمایش دو خطی';

  @override
  String get guideTitle => 'نکس چطور کار می‌کند';

  @override
  String get guideSubtitle => 'هرچه اپ انجام می‌دهد، یک‌جا';

  @override
  String get guideUnavailable => 'راهنما باز نشد.';

  @override
  String get onboardingYoursTitle => 'مال خودتان می‌ماند';

  @override
  String get onboardingYoursBody =>
      'نه حساب کاربری، نه سرور: یادداشت‌ها روی همین گوشی می‌مانند و بی‌اینترنت هم کار می‌کنند. اپ را با اثر انگشت قفل کنید، رمزها و کارت‌ها را در خزانهٔ خصوصی نگه دارید و در پوشه‌ای که خودتان انتخاب می‌کنید پشتیبان بگیرید — کلیدها و تنظیمات رمزگذاری‌شده، یادداشت‌ها در فایل‌هایی که همیشه باز می‌شوند. بدون امتیاز و یادآوری‌های مزاحم.';

  @override
  String get onboardingGuideTitle => 'نمی‌دانید چیزی کجاست؟';

  @override
  String get onboardingGuideBody =>
      'راهنما همه‌چیز را قدم‌به‌قدم می‌گوید، و همیشه در تنظیمات هست.';

  @override
  String get onboardingGuideOpen => 'راهنما را بخوان';

  @override
  String get onboardingFindTitle => 'دوباره پیدایش کنید';

  @override
  String get onboardingFindBody =>
      'جست‌وجو فارسی را همان‌طور که نوشته می‌شود می‌خواند — ی یا ي، نیم‌فاصله، عدد فارسی یا لاتین — و وقتی چیزی دقیقاً پیدا نشود، نزدیک‌ترین یادداشت را پیشنهاد می‌دهد. برچسب، رشته و سنجاق هم برای بعد هست، اگر خواستید.';

  @override
  String get onboardingFindQuery => 'كتاب';

  @override
  String get onboardingFindMatch => 'کتاب';

  @override
  String get onboardingFindResultA =>
      'کتاب «صد سال تنهایی» را از کتابخانه بگیرم';

  @override
  String get onboardingFindResultB => 'فهرست کتاب‌های امسال';

  @override
  String get onboardingFindAi => 'هوش مصنوعی اختیاری و خاموش است';

  @override
  String get onboardingYoursOffline => 'بی‌اینترنت';

  @override
  String get onboardingYoursLock => 'قفل اثر انگشت';

  @override
  String get onboardingYoursVault => 'خزانهٔ خصوصی';

  @override
  String get onboardingYoursBackup => 'پشتیبان شخصی';

  @override
  String get onboardingSetupPreview => 'نکس این‌طور به شما سلام می‌کند';

  @override
  String onboardingStep(int step, int total) {
    final intl.NumberFormat stepNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String stepString = stepNumberFormat.format(step);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'قدم $stepString از $totalString';
  }

  @override
  String get modulesSearchHint => 'جست‌وجوی ماژول‌ها…';

  @override
  String get modulesSearchEmpty =>
      'ماژولی پیدا نشد. نام یا واژهٔ دیگری را جست‌وجو کنید.';

  @override
  String get modulesTitle => 'ماژول‌ها';

  @override
  String get modulesIntro =>
      'برای جزئیات، کارت ماژول را لمس کنید. فقط آنچه نیاز دارید اضافه کنید.';

  @override
  String get modulesWorkspace => 'فضای کاری نکس';

  @override
  String get modulesTagline =>
      'چیزهایی که هر روز استفاده می‌کنی، دم دستت باشند.';

  @override
  String get modulesMine => 'ماژول‌های من';

  @override
  String get modulesExplore => 'کشف ماژول‌ها';

  @override
  String get modulesShelfTitle => 'قفسهٔ من';

  @override
  String get modulesDetailMode => 'جزئیات من';

  @override
  String get modulesCompactMode => 'جمع‌وجور';

  @override
  String get modulesDetailIntro => 'چیزی که توی ماژول‌ها داری، در یک نگاه.';

  @override
  String get modulesShelfHint => 'برای دیدن پیش‌نمایش، روی ماژول بزن.';

  @override
  String get modulesLocalFacts => 'این جزئیات از داده‌های روی دستگاهت می‌آیند.';

  @override
  String get modulesMoreTools => 'ماژول‌های بیشتر';

  @override
  String get modulesBrowse => 'مرور مجموعه';

  @override
  String get modulesDiscover => 'ابزار تازه پیدا کن';

  @override
  String get modulesDiscoverHint => 'فقط ماژول‌هایی که نیاز داری را اضافه کن.';

  @override
  String get chatDeleteOne => 'این گفت‌وگو حذف شود؟';

  @override
  String get chatDeleteWarning => 'این کار قابل واگرد نیست.';

  @override
  String get modulesResults => 'نتایج جست‌وجو در همهٔ ماژول‌ها';

  @override
  String get replaceValuesTitle => 'مقدارهای فعلی جایگزین شوند؟';

  @override
  String get replaceValuesAction => 'جایگزینی';

  @override
  String get enterName => 'نام را وارد کنید.';

  @override
  String removePendingTag(String name) {
    return 'برداشتن $name از انتخاب‌ها';
  }

  @override
  String get modulesSettingsIntro =>
      'ترتیب قفسه و میان‌برهای بالای یادداشت‌ها را تنظیم کن.';

  @override
  String get modulesSettingsLabel => 'تنظیمات ماژول‌ها';

  @override
  String get modulesArrangePin => 'چیدمان و پین‌ها';

  @override
  String get modulesNoPins => 'هنوز هیچ ماژولی روی صفحهٔ اصلی پین نشده است.';

  @override
  String modulesRecordLabel(String module) {
    String _temp0 = intl.Intl.selectLogic(module, {
      'parking': 'دفعات ثبت پارک',
      'maintenance': 'دارایی‌های ثبت‌شده',
      'occasions': 'مناسبت‌های ثبت‌شده',
      'warranty': 'ضمانت‌نامه‌های ثبت‌شده',
      'expenses': 'تراکنش‌های ثبت‌شده',
      'cycle': 'دوره‌های ثبت‌شده',
      'other': 'موارد ثبت‌شده',
    });
    return '$_temp0';
  }

  @override
  String get modulesGripHelp =>
      'از دستگیره بکش؛ با کیبورد از کلیدهای بالا و پایین استفاده کن.';

  @override
  String get modulesAdded => 'اضافه‌شده';

  @override
  String get modulesAvailable => 'قابل افزودن';

  @override
  String get moduleAdd => 'افزودن';

  @override
  String get moduleOpen => 'باز کردن';

  @override
  String get moduleRemove => 'حذف';

  @override
  String get modulesManage => 'افزودن ماژول';

  @override
  String get modulesManageHint => 'امکانات اضافه، فقط اگر بخواهید';

  @override
  String get modulesMore =>
      'هر کدام تا وقتی اضافه‌اش نکنید بیرون از اپ می‌ماند و با حذفش می‌رود.';

  @override
  String get modulesEmpty => 'هنوز چیزی اضافه نشده';

  @override
  String get moduleCyclePointPredict => 'پیش‌بینی پریود بعدی';

  @override
  String get moduleCyclePointLog => 'ثبت روزانه و الگوها';

  @override
  String get moduleCyclePointModes => 'بارداری و حالت‌های دیگر';

  @override
  String get moduleCyclePointPrivate => 'فقط روی همین گوشی';

  @override
  String get cycleInModules => 'در ماژول‌ها';

  @override
  String moduleRemoveTitle(String name) {
    return '$name حذف شود؟';
  }

  @override
  String get moduleRemoveBody =>
      'داده‌هایش می‌تواند روی همین گوشی بماند تا اگر دوباره اضافه‌اش کردید سر جایش باشد، یا همین حالا پاک شود.';

  @override
  String get moduleRemoveKeep => 'حذف، داده بماند';

  @override
  String get moduleRemoveDelete => 'حذف و پاک کردن';

  @override
  String get moduleStepPrepare => 'آماده‌سازی';

  @override
  String get moduleStepSetUp => 'راه‌اندازی';

  @override
  String get moduleStepAddToTools => 'افزودن به ماژول‌ها';

  @override
  String get moduleStepRemoveFromTools => 'برداشتن از ماژول‌ها';

  @override
  String get moduleStepTidy => 'جمع‌وجور کردن';

  @override
  String moduleAddedBanner(String name) {
    return '$name حالا در ماژول‌هاست';
  }

  @override
  String get moduleNotificationUnavailable =>
      'این ماژول در حال حاضر غیرفعال یا در دسترس نیست.';

  @override
  String get moduleNotificationItemMissing =>
      'این آیتم حذف یا بایگانی شده؛ صفحهٔ ماژول باز می‌شود.';

  @override
  String moduleRemovedBanner(String name) {
    return '$name حذف شد';
  }

  @override
  String get modulesComing => 'در راه';

  @override
  String get moduleStageSoon => 'به‌زودی';

  @override
  String get moduleStagePlanned => 'در برنامه';

  @override
  String get modulesSuggest => 'ایده‌ای برای یک ماژول دارید؟ به ما بگویید';

  @override
  String get moduleIdeaTitle => 'ایده‌ای برای یک ماژول';

  @override
  String get moduleIdeaLead =>
      'دوست دارید چه چیزی به Nex اضافه شود؟ یکی دو جمله کافی است: به چه کاری می‌آید و به چه کسی کمک می‌کند.';

  @override
  String get moduleIdeaHint =>
      'مثلاً: قفسه‌ای برای کارت‌های گارانتی، با یادآوری یک ماه پیش از تمام شدن هر کدام';

  @override
  String get moduleIdeaSend => 'فرستادن ایده';

  @override
  String get planSmokeFreeTitle => 'بدون سیگار';

  @override
  String get planSmokeFreeAbout =>
      'روزها، سیگارهایی که نکشیدید و پولی که ماند را می‌شمارد. هوس را با یک لمس ثبت کنید و ببینید چه چیزی آن را راه می‌اندازد، و بدنتان در این مسیر چه چیزهایی را پس می‌گیرد.';

  @override
  String get planGoldTitle => 'طلاسنج';

  @override
  String get planGoldAbout =>
      'پیش از پرداخت، قیمت درست تکه را ببینید: وزن، عیار و نرخ روز، با اجرت، سود فروشنده و مالیات، همان‌طور که باید در فاکتور بیاید. رسید هر تکه هم برای روز فروش نگه داشته می‌شود.';

  @override
  String get planParkingTitle => 'جای پارک';

  @override
  String get planParkingAbout =>
      'با یک لمس جای ماشین ذخیره می‌شود: نقطه روی نقشه، طبقه و ستون، یک عکس و یک توضیح. پیش از تمام شدن زمان پارک هم یادآوری می‌کند.';

  @override
  String get planTelegramTitle => 'پل تلگرام';

  @override
  String get planDeviceInfoTitle => 'دستگاه من';

  @override
  String get planDeviceInfoAbout =>
      'مدل گوشی، نسخهٔ اندروید، وضعیت باتری و فضای خالی دستگاه را یک‌جا ببینید.';

  @override
  String get planExerciseAbout =>
      'حرکت‌های سبک پشت میز برای کارمندان، مثل کشش ملایم شانه و مچ، همراه با قدم‌زدن‌های کوتاه.';

  @override
  String get planExerciseTitle => 'ورزش';

  @override
  String get planMeditationAbout =>
      'جلسه‌های کوتاه مدیتیشن برای چند دقیقه مکث یا تمرکز دوباره.';

  @override
  String get planMeditationTitle => 'مدیتیشن';

  @override
  String get planTelegramAbout =>
      'پیامی را به ربات تلگرام خودتان بفرستید تا به‌صورت یادداشت در Nex بنشیند. ربات و توکن مال خودتان است و مستقیم از همین گوشی خوانده می‌شود، بدون هیچ سروری از ما در میان.';

  @override
  String get planChequeManagerTitle => 'مدیریت چک';

  @override
  String get planChequeManagerAbout =>
      'ثبت و پیگیری چک‌های دریافتی و پرداختی، سررسیدها و وضعیت وصول، با تاریخ شمسی و یادآوری؛ متناسب با نیاز بازار ایران.';

  @override
  String get planLanguageLearningTitle => 'آموزش زبان';

  @override
  String get planLanguageLearningAbout =>
      'یادگیری و مرور زبان با درس‌ها و تمرین‌های کوتاه، کارت آموزشی در صفحهٔ اصلی و یادآوری‌های تعاملی در اعلان‌ها.';

  @override
  String get planPromptStudioTitle => 'کارگاه پرامپت';

  @override
  String get planPromptStudioAbout =>
      'آنچه می‌خواهید را ساده بنویسید تا نکس با هوش مصنوعی آن را به پرامپتی روشن و کامل برای هر هوش مصنوعی تبدیل کند: نقش، زمینه، مراحل و شکل پاسخ. پرامپت‌هایی که جواب می‌دهند را به‌صورت یادداشت نگه دارید. با ارائه‌دهندهٔ هوش مصنوعی خودتان کار می‌کند.';

  @override
  String get planWordsTitle => 'واژه به واژه';

  @override
  String get planWordsAbout =>
      'واژه‌ها و عبارت‌ها را از هر چه می‌خوانید ذخیره کنید و هر بار چندتایی را مرور کنید، با فاصله‌هایی که در ذهن بمانند. یادداشت‌های خودتان درس می‌شوند.';

  @override
  String get planMedicineTitle => 'جعبه دارو';

  @override
  String get planMedicineAbout =>
      'چه دارویی و کِی، یادآوری آرام برای هر نوبت، و جعبه‌های توی کابینت با تاریخ انقضایشان.';

  @override
  String get planWarrantyTitle => 'ضمانت‌نامه‌ها';

  @override
  String get planWarrantyAbout =>
      'رسید و کارت گارانتی هر چه می‌خرید، در یک عکس، و یادآوری پیش از تمام شدن گارانتی، وقتی هنوز تماس گرفتن هزینه‌ای ندارد.';

  @override
  String get planLentTitle => 'قرض و طلب';

  @override
  String get planLentAbout =>
      'چه کسی از شما طلب دارد و شما به چه کسی بدهکارید، پول یا وسیله، با یادآوری آرام در روزی که باید برگردد.';

  @override
  String get planHabitsTitle => 'عادت‌ها';

  @override
  String get planHabitsAbout =>
      'کارهای کوچکی که می‌خواهید ادامه بدهید، با یک لمس تیک بخورند، با زنجیره‌هایی که یک روز جاافتاده را می‌بخشند.';

  @override
  String get addLink => 'افزودن پیوند';

  @override
  String get linkAddress => 'نشانی';

  @override
  String remindSetIn(String when) {
    return 'یادآور تنظیم شد — $when دیگر';
  }

  @override
  String remindInDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز',
      one: '۱ روز',
    );
    return '$_temp0';
  }

  @override
  String remindInHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ساعت',
      one: '۱ ساعت',
    );
    return '$_temp0';
  }

  @override
  String remindInMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString دقیقه',
      one: '۱ دقیقه',
    );
    return '$_temp0';
  }

  @override
  String get remindNotScheduled =>
      'آن زمان روی یادداشت ذخیره شد، ولی این گوشی آلارمش را قبول نکرد.';

  @override
  String get remindDenied => 'برای ارسال اعلان، اجازه لازم است.';

  @override
  String get micDenied =>
      'برای ضبط صدا، اجازه دسترسی به میکروفون لازم است. می‌توانید آن را در تنظیمات برنامه در دستگاهتان بدهید.';

  @override
  String get searchFailed => 'این جست‌وجو انجام نشد.';

  @override
  String get cycleStepFewer => 'یک روز کمتر';

  @override
  String get cycleStepMore => 'یک روز بیشتر';

  @override
  String get assistantHoldHint => 'برای دستیار + را نگه دارید';

  @override
  String get gotIt => 'فهمیدم';

  @override
  String get aiAnalyzeVideo => 'تحلیل ویدئو';

  @override
  String get aiVideoFailed =>
      'برای تحلیل این ویدئو به Gemini دسترسی نشد. اتصال را بررسی کنید و دوباره امتحان کنید.';

  @override
  String get summarizeFailed => 'برای این یادداشت خلاصه‌ای برنگشت.';

  @override
  String get unsavedChanges => 'تغییرات ذخیره‌نشده کنار گذاشته شوند؟';

  @override
  String get keepEditing => 'ادامهٔ ویرایش';

  @override
  String checklistItemCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString مورد';
  }

  @override
  String annotateColor(String color) {
    String _temp0 = intl.Intl.selectLogic(color, {
      'white': 'سفید',
      'black': 'سیاه',
      'red': 'قرمز',
      'yellow': 'زرد',
      'green': 'سبز',
      'blue': 'آبی',
      'other': 'رنگ',
    });
    return '$_temp0';
  }

  @override
  String get annotateStrokeWidth => 'ضخامت قلم';

  @override
  String get playAudio => 'پخش صدا';

  @override
  String get pauseAudio => 'توقف صدا';

  @override
  String get convertToMarkdown => 'تبدیل به MD';

  @override
  String get convertToNote => 'تبدیل به یادداشت';

  @override
  String get markdownConvertFailed =>
      'تبدیل انجام نشد؛ اصل محفوظ است. فایل Markdown باید UTF-8 و حداکثر ۱۶ مگابایت باشد.';

  @override
  String get fullBackupTitle => 'پشتیبان کامل برنامه';

  @override
  String get fullBackupPrivateHint =>
      'کتابخانه، تنظیمات و کلیدهای سرویس‌ها با این کد بازیابی رمزگذاری می‌شوند. کد را جدا نگه دارید؛ بدون آن این پشتیبان قابل بازیابی نیست. این بکاپ می‌تواند جایگزین کتابخانه فعلی شود.';

  @override
  String get backupKeySaved => 'کد بازیابی را در جای امن ذخیره کردم';

  @override
  String get backupIncludeModel =>
      'مدل آفلاین دانلودشده هم ذخیره شود (حدود ۲٫۶ گیگابایت)';

  @override
  String get backupRecoveryKey => 'کد بازیابی را وارد کنید';

  @override
  String get toolsTitle => 'صندوق خصوصی';

  @override
  String get vaultDockLabel => 'صندوق';

  @override
  String get toolsPrivateHint => 'جدا از یادداشت‌ها، جست‌وجو و هوش مصنوعی.';

  @override
  String get vaultPasswords => 'رمزها';

  @override
  String get vaultPasswordsHint => 'حساب‌ها، رمزها و ورود از فایل Chrome.';

  @override
  String get vaultCards => 'کارت‌های بانکی';

  @override
  String get vaultCardsHint => 'اطلاعات کارت و شبا، آمادهٔ کپی.';

  @override
  String get vaultLocked => 'خزانه قفل است';

  @override
  String get vaultUnlockHint =>
      'با اثر انگشت یا قفل دستگاه، این فضای خصوصی را باز کنید.';

  @override
  String get vaultUnlock => 'بازکردن خزانه';

  @override
  String get vaultAuthReason =>
      'برای بازکردن خزانهٔ نکس هویت خود را تأیید کنید';

  @override
  String get vaultUnavailable =>
      'قفل باز نشد. در صورت نیاز قفل صفحهٔ دستگاه را تنظیم کنید و دوباره تلاش کنید.';

  @override
  String get vaultError =>
      'دسترسی به خزانه ممکن نشد. اطلاعات ذخیره‌شده بازنشانی نشده است.';

  @override
  String get vaultLock => 'قفل‌کردن خزانه';

  @override
  String get vaultSearch => 'جست‌وجو در این خزانه';

  @override
  String get vaultEmpty => 'اولین مورد را اینجا نگه دارید';

  @override
  String get vaultEmptyHint =>
      'موردی اضافه کنید تا اطلاعاتش خصوصی و برای کپی در دسترس باشد.';

  @override
  String get vaultAddPassword => 'افزودن رمز';

  @override
  String get vaultAddCard => 'افزودن کارت بانکی';

  @override
  String get vaultFavorites => 'منتخب‌ها';

  @override
  String get vaultFavorite => 'منتخب';

  @override
  String get vaultNoResults => 'موردی پیدا نشد';

  @override
  String get vaultTitleField => 'نام';

  @override
  String get vaultLogin => 'نام کاربری یا ایمیل';

  @override
  String get vaultPassword => 'رمز عبور';

  @override
  String get vaultWebsite => 'وب‌سایت';

  @override
  String get vaultNotes => 'توضیحات خصوصی';

  @override
  String get vaultBank => 'بانک';

  @override
  String get vaultHolder => 'نام صاحب کارت';

  @override
  String get vaultNumber => 'شمارهٔ کارت';

  @override
  String get vaultExpiry => 'انقضای درج‌شده روی کارت (ماه/سال)';

  @override
  String get vaultCvv2 => 'CVV2';

  @override
  String get vaultInvalidCvv2 => 'CVV2 سه یا چهار رقم است';

  @override
  String get vaultIban => 'شمارهٔ شبا';

  @override
  String get vaultAccount => 'شمارهٔ حساب';

  @override
  String get vaultRequired => 'این فیلد ضروری است';

  @override
  String get vaultInvalidCard => 'شمارهٔ کارت باید ۱۲ تا ۱۹ رقم باشد';

  @override
  String get vaultInvalidIban => 'شمارهٔ شبا را بررسی کنید';

  @override
  String get vaultInvalidExpiry =>
      'ماه ۰۱ تا ۱۲ و سال دو یا چهار رقمی وارد کنید';

  @override
  String get vaultShow => 'نمایش';

  @override
  String get vaultHide => 'پنهان‌کردن';

  @override
  String get vaultCopied => 'کپی شد';

  @override
  String get vaultCopyFailed => 'کپی انجام نشد. دوباره تلاش کنید.';

  @override
  String get vaultGenerate => 'تولید رمز تازه';

  @override
  String get vaultSymbols => 'استفاده از نمادها';

  @override
  String get vaultLength => 'طول';

  @override
  String get vaultEdit => 'ویرایش';

  @override
  String get vaultSave => 'ذخیرهٔ امن';

  @override
  String get vaultDiscard => 'کنارگذاشتن پیش‌نویس';

  @override
  String get vaultResume => 'ادامهٔ ویرایش نیمه‌تمام';

  @override
  String get vaultDelete => 'حذف مورد';

  @override
  String get vaultDeleteHint => 'این مورد از خزانه حذف می‌شود.';

  @override
  String get vaultDeleteConfirm => 'حذف نهایی';

  @override
  String get vaultBackupHint =>
      'برای نسخهٔ قابل انتقال، در پشتیبان کامل برنامه «خزانه هم ذخیره شود» را انتخاب کنید و کد بازیابی را جدا نگه دارید.';

  @override
  String get vaultPinShortcutHint =>
      'برای افزودن میان‌بر به صفحهٔ اصلی نکس، یکی از کارت‌ها را لمس کنید و نگه دارید.';

  @override
  String get vaultPrivacyHint =>
      'خزانه‌ها روی این دستگاه رمزگذاری می‌شوند. با یک بار بازکردن، همهٔ ابزارهای خصوصی باز می‌شوند و پس از ۲ دقیقه بی‌استفاده‌ماندن، حتی وقتی در برنامهٔ دیگری هستید، قفل می‌شوند. با خروج از برنامه محتوا همیشه پنهان می‌شود.';

  @override
  String get vaultEditHint =>
      'ویرایش نیمه‌تمام به‌صورت پیش‌نویس رمزگذاری‌شده نگهداری می‌شود.';

  @override
  String get backupIncludeVault =>
      'خزانه هم ذخیره شود (نیازمند تأیید هویت دستگاه)';

  @override
  String get vaultRestoreAuth =>
      'پیش از بازیابی پشتیبان کامل، هویت خود را تأیید کنید';

  @override
  String get assistantGeneralKnowledge => 'از دانش عمومی، نه یادداشت‌های شما';

  @override
  String get assistantOpenSource => 'بازکردن این یادداشت';

  @override
  String get threads => 'رشته‌ها';

  @override
  String get threadsSubtitle =>
      'یادداشت‌های یک موضوع، کنار هم و بدون جابه‌جایی';

  @override
  String get threadsEmpty =>
      'هنوز رشته‌ای نیست. وقتی یادداشت تازه آشکارا ادامهٔ یادداشت قبلی باشد، Nex پیشنهاد می‌کند کنار هم بیایند؛ یا از جزئیات یادداشت آن را به رشته‌ای اضافه کنید.';

  @override
  String get threadNew => 'رشتهٔ تازه';

  @override
  String get threadName => 'نام رشته';

  @override
  String get threadRename => 'تغییر نام';

  @override
  String get threadDelete => 'حذف رشته';

  @override
  String get threadDeleteBody =>
      'رشته حذف می‌شود؛ یادداشت‌هایش همان‌جا که هستند می‌مانند.';

  @override
  String get threadRemoveNote => 'برداشتن از رشته';

  @override
  String threadNoteCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت';
  }

  @override
  String get threadEmpty => 'دیگر یادداشتی در این رشته نیست.';

  @override
  String threadSuggestJoin(String name) {
    return 'ادامهٔ «$name»؟';
  }

  @override
  String threadSuggestStart(String name) {
    return 'رشتهٔ «$name» شروع شود؟';
  }

  @override
  String get threadSuggestAdd => 'افزودن';

  @override
  String get threadSuggestStartAction => 'شروع';

  @override
  String threadAdded(String name) {
    return 'به «$name» اضافه شد';
  }

  @override
  String get threadSuggestions => 'پیشنهاد رشته پس از ثبت';

  @override
  String get threadSuggestionsSubtitle =>
      'فقط وقتی یادداشت تازه آشکارا ادامهٔ یادداشت قبلی باشد. بدون لمس شما چیزی اضافه نمی‌شود.';

  @override
  String get searchByMeaning => 'یافته بر اساس معنا';

  @override
  String get splashTagline => 'یک ذهن. هزار اتصال.';

  @override
  String get cameraClose => 'بستن دوربین';

  @override
  String get cameraShutter => 'گرفتن عکس';

  @override
  String get cameraOptions => 'گزینه‌های دوربین';

  @override
  String get cameraSwitch => 'چرخش دوربین';

  @override
  String get cameraFlashOff => 'فلاش خاموش';

  @override
  String get cameraFlashAuto => 'فلاش خودکار';

  @override
  String get cameraFlashOn => 'فلاش روشن';

  @override
  String get cameraUnavailable =>
      'نکس نمی‌تواند دوربین را باز کند. در تنظیمات اندروید دسترسی دوربین را به نکس بدهید، یا از برنامهٔ دوربین گوشی استفاده کنید.';

  @override
  String get cameraUseSystem => 'استفاده از برنامهٔ دوربین';

  @override
  String get cameraStarting => 'در حال روشن کردن دوربین…';

  @override
  String get cameraHoldForVideo => 'برای ضبط ویدئو، شاتر را نگه دارید';

  @override
  String get cameraRecordVideo => 'ضبط ویدئو';

  @override
  String get cameraGallery => 'عکس و ویدئو';

  @override
  String get cameraStopRecording => 'پایان ضبط';

  @override
  String cameraRecordingElapsed(Object elapsed) {
    return 'در حال ضبط، $elapsed';
  }

  @override
  String get cameraSilentVideo => 'ضبط بدون صدا — میکروفون بسته است';

  @override
  String get cameraVideoTooShort => 'برای ضبط، کمی بیشتر نگه دارید';

  @override
  String get cameraVideoTooLarge => 'این ویدئو برای نگه داشتن خیلی بزرگ است';

  @override
  String get disclosuresTitle => 'آنچه از این گوشی خارج شد';

  @override
  String get disclosuresRow =>
      'همهٔ درخواست‌هایی که نکس به ارائه‌دهندهٔ هوش مصنوعی فرستاد';

  @override
  String get disclosuresIntro =>
      'هر بار که نکس چیزی برای یک ارائه‌دهندهٔ هوش مصنوعی فرستاد: کدام ارائه‌دهنده، برای چه کاری، چه نوع محتوایی و از کدام یادداشت‌ها. این فهرست فقط روی همین گوشی می‌ماند، هیچ‌جا ارسال نمی‌شود و در هیچ پشتیبانی نیست. مدل آفلاین چیزی نمی‌فرستد و هرگز اینجا دیده نمی‌شود.';

  @override
  String get disclosuresEmpty => 'چیزی از این گوشی خارج نشده است.';

  @override
  String get disclosuresClear => 'پاک کردن فهرست';

  @override
  String get disclosuresClearBody =>
      'این فهرست پاک شود؟ آنچه قبلاً فرستاده شده تغییری نمی‌کند.';

  @override
  String disclosuresFromNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'از $countString یادداشت',
      one: 'از ۱ یادداشت',
    );
    return '$_temp0';
  }

  @override
  String disclosuresNotesGone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت از آن زمان حذف شده‌اند.',
      one: '۱ یادداشت از آن زمان حذف شده است.',
    );
    return '$_temp0';
  }

  @override
  String get disclosureChat => 'پرسش از دستیار';

  @override
  String get disclosureTags => 'پیشنهاد برچسب';

  @override
  String get disclosureSummary => 'خلاصهٔ یادداشت';

  @override
  String get disclosureDailySummary => 'مرور';

  @override
  String get disclosureGreeting => 'خوشامدگویی';

  @override
  String get disclosureTranslation => 'ترجمه';

  @override
  String get disclosureRewrite => 'بازنویسی';

  @override
  String get disclosureTranscription => 'رونویسی صدا';

  @override
  String get disclosurePhotoText => 'متن داخل عکس';

  @override
  String get disclosureSearchIndex => 'جست‌وجوی معنایی';

  @override
  String get disclosureConnectionTest => 'آزمایش اتصال';

  @override
  String get disclosureOther => 'درخواست دیگر';

  @override
  String get disclosureText => 'متن';

  @override
  String get disclosureFileText => 'فایل';

  @override
  String get disclosureImage => 'تصویر';

  @override
  String get disclosureAudio => 'صدا';

  @override
  String get backupFolderTitle => 'کپی خودکار در یک پوشه';

  @override
  String get backupFolderExplained =>
      'روزی یک بار، وقتی نکس باز است، یک پشتیبان کامل و رمزگذاری‌شده — یادداشت‌ها، رسانه‌ها، تنظیمات و کلیدهای سرویس، ولی هرگز خزانهٔ خصوصی — در پوشه‌ای که انتخاب می‌کنید قرار می‌گیرد: روی همین گوشی، یا پوشه‌ای که Google Drive، Nextcloud یا Syncthing در انتخابگر نشان می‌دهد. سه نسخهٔ آخر نگه داشته می‌شود. همه‌چیز در آن با کد بازیابی شما قفل می‌شود.';

  @override
  String get backupFolderChoose => 'انتخاب پوشه';

  @override
  String get backupFolderKeyHint =>
      'همهٔ کپی‌های خودکار با این کد بازیابی رمزگذاری می‌شوند. آن را جایی غیر از همین گوشی نگه دارید: بدون آن، کپی قابل بازیابی نیست.';

  @override
  String backupFolderStatus(String folder, String when) {
    return '$folder · آخرین کپی $when';
  }

  @override
  String backupFolderNever(String folder) {
    return '$folder · هنوز کپی‌ای نشده';
  }

  @override
  String get backupFolderFailed =>
      'آخرین کپی به پوشه نرسید. بررسی کنید پوشه هنوز در دسترس است، یا دوباره انتخابش کنید.';

  @override
  String get backupFolderCopyNow => 'کپی الان';

  @override
  String get backupFolderShowKey => 'کد بازیابی';

  @override
  String get backupFolderStop => 'توقف کپی';

  @override
  String get backupFolderStopBody =>
      'کپی خودکار متوقف شود؟ کپی‌هایی که الان در پوشه هستند می‌مانند.';

  @override
  String get backupFolderCopied => 'در پوشه کپی شد';

  @override
  String get backupFolderCopyFailed => 'کپی در پوشه انجام نشد';

  @override
  String get metricsTitle => 'سرعت و پایداری';

  @override
  String get metricsRowOn => 'در حال اندازه‌گیری روی همین دستگاه';

  @override
  String get metricsRowOff => 'خاموش';

  @override
  String get metricsSwitch => 'اندازه‌گیری روی همین دستگاه';

  @override
  String get metricsIntro =>
      'Nex می‌تواند زمان باز شدنش، زمان ثبت از باز کردن تا ذخیره، و زمان جست‌وجو تا باز کردن یادداشت را اندازه بگیرد. این اعداد فقط روی همین گوشی می‌مانند: هرگز فرستاده نمی‌شوند، در پشتیبان نمی‌روند و چیزی از یادداشت‌ها یا جست‌وجوهایتان در آن‌ها نیست. با خاموش کردن، پاک می‌شوند.';

  @override
  String get metricsEmpty =>
      'هنوز چیزی اندازه‌گیری نشده. مثل همیشه از Nex استفاده کنید و بعداً سر بزنید.';

  @override
  String get metricsLaunch => 'باز شدن تا آماده شدن کتابخانه';

  @override
  String get metricsTimeline => 'باز شدن تا نمایش یادداشت‌ها';

  @override
  String get metricsTimelineHint =>
      'شامل انیمیشن آغاز، که فقط اولین بار پس از هر به‌روزرسانی پخش می‌شود';

  @override
  String get metricsCapture => 'ثبت، از باز کردن تا ذخیره';

  @override
  String get metricsSearch => 'جست‌وجو تا باز کردن یادداشت';

  @override
  String metricsValue(String median, String slow) {
    return 'معمولاً $median · کندترین $slow';
  }

  @override
  String metricsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString بار',
      one: '۱ بار',
    );
    return '$_temp0';
  }

  @override
  String get metricsNoData => 'هنوز اندازه‌گیری نشده';

  @override
  String get metricsSessions => 'ثبت‌های بدون خطا';

  @override
  String metricsSessionsValue(String clean, String total) {
    return '$clean از $total نوبتِ همراه با ثبت';
  }

  @override
  String metricsMs(String value) {
    return '$value میلی‌ثانیه';
  }

  @override
  String metricsSeconds(String value) {
    return '$value ثانیه';
  }

  @override
  String get metricsFootnote =>
      'از لحظهٔ شروع کد خود Nex و فقط در شروع سرد اندازه‌گیری می‌شود. «کندترین» یعنی کندترین از هر ده بار.';

  @override
  String get feedbackAttachMetrics => 'پیوست اندازه‌گیری‌های سرعت';

  @override
  String get feedbackAttachMetricsHint =>
      'فقط زمان‌ها و شمارش‌ها، بدون هیچ چیزی از یادداشت‌ها. پیش از ارسال در زیر نمایش داده می‌شود.';

  @override
  String get backupFolderFailedCode =>
      'کد بازیابی این پوشه پیدا نشد. برای ساخت کد تازه، پوشه را دوباره انتخاب کنید.';

  @override
  String get backupFolderFailedAccess =>
      'نکس دیگر به این پوشه دسترسی ندارد. آن را دوباره انتخاب کنید.';

  @override
  String backupFolderFailedBackup(String detail) {
    return 'پشتیبان ساخته نشد ($detail).';
  }

  @override
  String backupFolderFailedWrite(String detail) {
    return 'برنامهٔ این پوشه فایل را نپذیرفت ($detail). دوباره امتحان کنید یا پوشه‌ای روی همین گوشی انتخاب کنید.';
  }

  @override
  String get cardDensity => 'اندازهٔ کارت‌ها';

  @override
  String get timelineView => 'نمایش';

  @override
  String get timelineViewList => 'فهرستی';

  @override
  String get timelineViewGrid => 'شبکه‌ای';

  @override
  String get cardDensityCompact => 'فشرده';

  @override
  String get cardDensityStandard => 'معمولی';

  @override
  String get cardDensityReadable => 'خواناتر';

  @override
  String get selectNotes => 'انتخاب';

  @override
  String selectionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString انتخاب‌شده';
  }

  @override
  String get selectionClose => 'بستن انتخاب';

  @override
  String selectionCopied(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت کپی شد';
  }

  @override
  String selectionTagged(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'برچسب به $countString یادداشت اضافه شد';
  }

  @override
  String selectionPinned(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت پین شد';
  }

  @override
  String selectionUnpinned(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'پین $countString یادداشت برداشته شد';
  }

  @override
  String get recoveryCodeCopy => 'کپی کد بازیابی';

  @override
  String get assistantSettingPalette => 'پالت رنگ';

  @override
  String get assistantValueOn => 'روشن';

  @override
  String get assistantValueOff => 'خاموش';

  @override
  String get assistantReminderPast =>
      'این زمان گذشته است و یادآوری به صدا درنمی‌آید';

  @override
  String get assistantReminderPastFailed =>
      'آن زمان گذشته بود، پس یادآوری تنظیم نشد. با زمانی در پیش رو دوباره بخواهید.';

  @override
  String assistantMoreNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'و $countString مورد دیگر',
      one: 'و ۱ مورد دیگر',
    );
    return '$_temp0';
  }

  @override
  String get assistantConfirmSearch =>
      'یادداشت‌هایتان را برای این جست‌وجو کنم؟';

  @override
  String get assistantConfirmDeleted =>
      'برای این پاسخ، حداکثر ۳۰ یادداشتِ اخیراً حذف‌شده را بخوانم؟';

  @override
  String get assistantConfirmCommitments =>
      'برای این پاسخ، موارد تکرارشونده‌تان را بخوانم؟';

  @override
  String get settingsLanguageAndCalendar => 'زبان و تقویم';

  @override
  String get settingsGesturesAndMenus => 'اشاره‌ها و منوها';

  @override
  String get settingsSecurityAndPrivacy => 'امنیت و حریم خصوصی';

  @override
  String get settingsRemindersAndNotifications => 'یادآورها و اعلان‌ها';

  @override
  String get vaultMessagesEmpty =>
      'این‌ها را فقط خودتان می‌بینید. برای خودتان یادداشتی بنویسید، یا با + یک پیام صوتی، عکس یا فایل نگه دارید.';

  @override
  String get vaultMessageHint => 'پیام خصوصی بنویسید';

  @override
  String get vaultShareLeaves =>
      'یک نسخه از بخش خصوصی بیرون می‌رود، برای برنامه‌ای که انتخاب می‌کنید';

  @override
  String get vaultOpenPhoto => 'باز کردن عکس';

  @override
  String get vaultAttach => 'پیوست';

  @override
  String get vaultAttachVoice => 'پیام صوتی';

  @override
  String get vaultAttachCamera => 'گرفتن عکس با دوربین';

  @override
  String get vaultAttachPhoto => 'عکس از گالری';

  @override
  String get vaultAttachFile => 'فایل';

  @override
  String get vaultAttachTooLarge =>
      'حجم این مورد بیشتر از ۲۵ مگابایت است و برای پیام‌های خصوصی زیاد است.';

  @override
  String get vaultAttachUnreadable => 'این پیوست روی این گوشی باز نشد.';

  @override
  String get vaultAttachPlay => 'پخش';

  @override
  String get vaultAttachPause => 'توقف';

  @override
  String get assistantVoiceReview => 'بررسی گفته‌ها پیش از ارسال';

  @override
  String get assistantVoiceReviewSubtitle =>
      'درخواستی که با صدا می‌گویید، به جای ارسال فوری، برای ویرایش در کادر نوشتن قرار می‌گیرد.';

  @override
  String get editPhotoBeforeCapture => 'ویرایش تصویر پیش از ثبت';

  @override
  String get editPhotoBeforeCaptureSubtitle =>
      'پس از گرفتن یا انتخاب عکس، پیش‌نمایش و ابزارهای ویرایش باز شوند. در حالت خاموش، عکس مستقیم ثبت می‌شود.';

  @override
  String get pauseTitle => 'وقفهٔ تنفس';

  @override
  String get pauseTagline => 'یکی دو دقیقه تنفس هدایت‌شده';

  @override
  String get pausePointModes => 'آرامش، تمرکز و آسودگی';

  @override
  String get pausePointMotion => 'حرکتی هماهنگ با هر نفس';

  @override
  String get pausePointSound =>
      'صدایی که روی خود گوشی ساخته می‌شود، بی هیچ دانلود';

  @override
  String get pausePointHaptics =>
      'ضربه‌هایی که با چشم بسته هم می‌شود دنبالشان کرد';

  @override
  String get pauseModeCalm => 'آرامش';

  @override
  String get pauseModeFocus => 'تمرکز';

  @override
  String get pauseModeRelax => 'آسودگی';

  @override
  String get pauseForCalm => 'برای آرامش';

  @override
  String get pauseForFocus => 'برای تمرکز';

  @override
  String get pauseForRelax => 'برای آسودگی';

  @override
  String get pauseAboutCalm => 'ذهن را آرام کنید و به تعادل برسید.';

  @override
  String get pauseAboutFocus => 'فشار را کم کنید و تمرکز را بالا ببرید.';

  @override
  String get pauseAboutRelax => 'آرام بگیرید و بهتر بخوابید.';

  @override
  String pauseRhythm(String rhythm, String breaths, String length) {
    return '$rhythm ثانیه · $breaths نفس · $length';
  }

  @override
  String get pauseStart => 'شروع';

  @override
  String get pauseLengthShort => 'کوتاه';

  @override
  String get pauseLengthStandard => 'استاندارد';

  @override
  String get pauseLengthLong => 'بلند';

  @override
  String get pauseCardAction => 'برای مکث یا ادامه دوبار بزنید';

  @override
  String get pauseSound => 'صدا';

  @override
  String get pauseSoundAbout => 'آکورد و زنگی آرام که با نفس همراه می‌شود';

  @override
  String get pauseHaptics => 'لرزش';

  @override
  String get pauseHapticsAbout =>
      'ضربه‌هایی که با دم تندتر و با بازدم آرام‌تر می‌شوند';

  @override
  String get pauseInhale => 'دم';

  @override
  String get pauseExhale => 'بازدم';

  @override
  String get pauseHold => 'نگه دارید';

  @override
  String get pausePaused => 'مکث';

  @override
  String get pauseTapToResume => 'برای ادامه بزنید';

  @override
  String get pauseDoneTitle => 'عالی بود';

  @override
  String pauseDoneBody(String breaths, String length) {
    return '$breaths نفس · $length';
  }

  @override
  String get pauseAgain => 'دوباره';

  @override
  String pauseBreathsLeft(String count) {
    return '$count نفس مانده';
  }

  @override
  String get pauseSoundOn => 'صدا روشن';

  @override
  String get pauseSoundOff => 'صدا خاموش';

  @override
  String get pauseHapticsOn => 'لرزش روشن';

  @override
  String get pauseHapticsOff => 'لرزش خاموش';

  @override
  String get pauseEnd => 'پایان جلسه';

  @override
  String get planPauseAbout =>
      'وقفه‌ای کوتاه برای تنفس با حالت‌های آرامش، تمرکز و ریلکس؛ حرکت ظریف هماهنگ با نفس، ویبرهٔ اختیاری و استفادهٔ آفلاین.';

  @override
  String get aiDescribeImage => 'شرح و خواندن تصویر';

  @override
  String get aiTranscribeAudio => 'تبدیل صدا به متن';

  @override
  String get aiImageResult => 'شرح و متن تصویر';

  @override
  String get aiAddToCaption => 'افزودن به توضیح';

  @override
  String get aiAppendCaptionTitle => 'این آیتم از قبل توضیح دارد';

  @override
  String get aiAppendCaptionBody =>
      'نتیجه به انتهای توضیح فعلی اضافه شود یا کاملاً جایگزین آن شود؟';

  @override
  String get aiAppendCaption => 'افزودن به انتها';

  @override
  String get aiCaptionAdded => 'به توضیح اضافه شد';

  @override
  String get aiCaptionFailed => 'افزودن این متن به توضیح انجام نشد.';

  @override
  String get aiReplaceCaption => 'جایگزینی کامل';

  @override
  String get aiCaptionReplaced => 'توضیح جایگزین شد';

  @override
  String get aiCaptionChanged =>
      'توضیح هنگام باز بودن این پنجره تغییر کرده است؛ چیزی جایگزین نشد. دوباره تلاش کنید.';

  @override
  String get aiProcessing => 'در حال پردازش…';

  @override
  String get aiNoResult =>
      'یک عملیات را انتخاب کنید؛ نتیجه همین‌جا نمایش داده می‌شود.';

  @override
  String get aiTagsAction => 'پیشنهاد برچسب';

  @override
  String get relatedNotesPaused => 'موقتاً غیرفعال است';

  @override
  String get aiResultExpand => 'نمایش کامل نتیجه';

  @override
  String get aiResultCollapse => 'جمع‌کردن نتیجه';

  @override
  String get aiRunAgain => 'اجرای دوباره';

  @override
  String get aiShowResults => 'نمایش نتیجه‌ها';

  @override
  String get aiExtractedText => 'متن استخراج‌شده';

  @override
  String get chatThinking => 'دارم فکر می‌کنم…';

  @override
  String get planPersianCalendarTitle => 'تقویم شمسی و اوقات شرعی';

  @override
  String get planPersianCalendarAbout =>
      'تقویم شمسی همراه مناسبت‌ها و تبدیل تاریخ. اوقات شرعی بر اساس شهر انتخابی، با اعلان اختیاری اذان و تنظیم جداگانه برای هر وعده.';

  @override
  String get aiProviderSaveFailed =>
      'ذخیرهٔ سرویس انجام نشد. دوباره تلاش کنید.';

  @override
  String get planSecurityToolsTitle => 'جعبه‌ابزار امنیت';

  @override
  String get planSecurityToolsAbout =>
      'رمزگذاری و رمزگشایی متن (AES-256-GCM)، هش، کدگذاری و رمزگشایی، ساخت گذرواژه و عبارت عبور، همراه با نگهداری محلی و رمزگذاری‌شدهٔ اطلاعات محرمانه.';

  @override
  String get aiResultImageTab => 'تصویر';

  @override
  String get aiResultTextTab => 'متن';

  @override
  String get aiModelsCapabilities => 'مدل‌های گفتار و جستجو';

  @override
  String get aiAdvancedHelp =>
      'فقط اگر حساب شما برای این‌ها مدل دیگری دارد. خالی بماند، همان پیش‌فرضِ نوشته‌شده به کار می‌رود؛ تست بعدی همین‌ها را بررسی می‌کند.';

  @override
  String get aiSpeechModel => 'مدل تبدیل صدا به متن';

  @override
  String get aiEmbeddingModel => 'مدل بردارسازی';

  @override
  String get aiSpeechEndpoint => 'آدرس کامل تبدیل صدا (اختیاری)';

  @override
  String get aiEmbeddingEndpoint => 'آدرس کامل بردارسازی (اختیاری)';

  @override
  String get aiIncompleteReply =>
      'پاسخ کامل دریافت نشد. متن اصلی حفظ شده است. متن کوتاه‌تر یا مدلی با ظرفیت بیشتر را امتحان کنید.';

  @override
  String get chatStop => 'توقف پاسخ';

  @override
  String get chatStopped =>
      'پاسخ متوقف شد. پرسش شما ذخیره شده و می‌توانید دوباره تلاش کنید.';

  @override
  String get chatContextLimit =>
      'این پرسش برای یک درخواست بیش از حد طولانی است. آن را کوتاه‌تر کنید یا گفت‌وگوی تازه‌ای بسازید.';

  @override
  String get searchMore => 'نمایش نتایج بیشتر';

  @override
  String get playVideo => 'پخش ویدئو';

  @override
  String get pauseVideo => 'مکث ویدئو';

  @override
  String get muteVideo => 'قطع صدای ویدئو';

  @override
  String get unmuteVideo => 'وصل صدای ویدئو';

  @override
  String get openInOtherApp => 'باز کردن با برنامه‌ای دیگر';

  @override
  String get openOnYouTube => 'باز کردن در یوتیوب';

  @override
  String get youtubePlaybackUnavailable =>
      'پخش این ویدئو در نکس ممکن نشد. آن را در یوتیوب باز کنید.';

  @override
  String get inlineMediaUnavailable =>
      'نمایش این فایل در اینجا ممکن نیست. آن را با برنامه‌ای دیگر باز کنید.';

  @override
  String get previousPdfPage => 'صفحهٔ قبل';

  @override
  String get nextPdfPage => 'صفحهٔ بعد';

  @override
  String get zoomIn => 'بزرگ‌نمایی';

  @override
  String get resetZoom => 'اندازهٔ اصلی';

  @override
  String pdfPageShort(String page, String total) {
    return '$page از $total';
  }

  @override
  String get pdfGoToPage => 'رفتن به صفحه';

  @override
  String pdfPageCount(String page, String total) {
    return 'صفحهٔ $page از $total';
  }

  @override
  String get aiProviderNoneLabel => 'فقط روی دستگاه';

  @override
  String get aiProviderCustomLabel => 'سفارشی (سازگار با OpenAI)';

  @override
  String aiModelDefault(String model) {
    return 'اگر خالی بماند، $model به کار می‌رود.';
  }

  @override
  String get aiModelBrowse => 'انتخاب از فهرست سرویس';

  @override
  String aiModelBrowseTitle(String provider) {
    return 'مدل‌های $provider';
  }

  @override
  String get aiModelBrowseSearch => 'جستجوی مدل';

  @override
  String get aiModelBrowseEmpty => 'مدلی با این نام نیست.';

  @override
  String get aiModelBrowseNeedsKey => 'اول کلید API را وارد کنید.';

  @override
  String get aiModelBrowseFailed => 'فهرست مدل‌ها دریافت نشد.';

  @override
  String get aiModelBrowseDefault => 'وقتی فیلد خالی است';

  @override
  String get aiCanDoTitle => 'این مدل چه کارهایی می‌کند';

  @override
  String get aiCanDoChecking => 'در حال بررسی با چند درخواست آزمایشی کوچک…';

  @override
  String aiCanDoCheckedAt(String date) {
    return 'بررسی‌شده در $date';
  }

  @override
  String get aiCanDoUnchecked =>
      'هنوز بررسی نشده. «تست اتصال» توانایی‌های مدل را هم پیدا می‌کند.';

  @override
  String get aiCanDoStale =>
      'از بررسی قبلی، فیلدها تغییر کرده‌اند. برای بررسی همین مدل دوباره تست کنید.';

  @override
  String get aiCanDoPrivacy =>
      'بررسی فقط نمونه‌های آزمایشیِ خود Nex را می‌فرستد — تصویر یک عدد، یک ثانیه صدای بوق، یک جمله و یک ویدئوی عمومی یوتیوب — و هیچ‌وقت یادداشت‌های شما را نه.';

  @override
  String get aiCheckAgain => 'بررسی دوباره';

  @override
  String get aiSearchHeld =>
      'این مدل جستجوی معنایی هم دارد. چون برای نمایه‌سازی متن یادداشت‌ها فرستاده می‌شود، تا خودتان در «هوش مصنوعی» روشنش نکنید خاموش می‌ماند.';

  @override
  String get aiCanImages => 'خواندن تصویر';

  @override
  String get aiCanImagesUse => 'متن و شرح عکس، پرسش دربارهٔ تصویر';

  @override
  String get aiCanAudio => 'شنیدن صدا';

  @override
  String get aiCanAudioUse => 'تبدیل یادداشت صوتی به متن، پرسش با صدا';

  @override
  String get aiCanSearch => 'جستجوی معنایی';

  @override
  String get aiCanSearchUse => 'پیدا کردن یادداشت از روی معنا';

  @override
  String get aiCanVideo => 'دیدن ویدئوی یوتیوب';

  @override
  String get aiCanVideoUse => 'محتوای ویدئوی ذخیره‌شده در چند خط';

  @override
  String get aiCanWorks => 'کار می‌کند';

  @override
  String aiCanWorksWith(String model) {
    return 'کار می‌کند · $model';
  }

  @override
  String get aiCanChecking => 'در حال بررسی…';

  @override
  String get aiCanExpected => 'احتمالاً کار می‌کند · هنوز بررسی نشده';

  @override
  String get aiCanUncheckedOff => 'تا بررسی پیدایش نکند خاموش است';

  @override
  String get aiCanRefusedImages => 'این مدل تصویر آزمایشی را نخواند';

  @override
  String aiCanRefusedAudio(String model) {
    return 'مدل گفتار $model پذیرفته نشد';
  }

  @override
  String aiCanRefusedSearch(String model) {
    return 'مدل بردارسازی $model پذیرفته نشد';
  }

  @override
  String get aiCanRefusedVideo => 'این مدل ویدئو نمی‌بیند';

  @override
  String get aiCanFailedBefore => 'در بررسی قبلی رد شد';

  @override
  String aiCanAbsentAudio(String provider) {
    return '$provider سرویس تبدیل گفتار به متن ندارد';
  }

  @override
  String aiCanAbsentSearch(String provider) {
    return '$provider سرویس بردارسازی برای جستجو ندارد';
  }

  @override
  String get aiCanAbsentAddress =>
      'آدرسش را در «مدل‌های گفتار و جستجو» وارد کنید';

  @override
  String get aiCanAbsentVideo => 'فقط Google Gemini ویدئوی یوتیوب را می‌بیند';

  @override
  String get aiCanUnknown => 'الان بررسی نشد — بعداً دوباره امتحان کنید';

  @override
  String get aiCanNeedsCloud => 'به یک سرویس ابری هوش مصنوعی نیاز دارد';

  @override
  String get intelligenceAbilities => 'توانایی‌ها';

  @override
  String get intelligenceUnchecked =>
      'توانایی‌های این مدل هنوز بررسی نشده — برای تست باز کنید';

  @override
  String get aiGatewayAddress => 'آدرس سرویس (اختیاری)';

  @override
  String get aiGatewayHelp =>
      'فقط برای سرویس واسطی که قالب خود Gemini را دارد: آدرسش، با v1beta در انتها یا بدون آن. کلید و همهٔ درخواست‌ها به همین آدرس فرستاده می‌شوند. خالی بماند، آدرس خود گوگل به کار می‌رود.';

  @override
  String get aiGatewayInvalid => 'آدرس کامل را با https وارد کنید';

  @override
  String get aiVideoFailedLimit =>
      'به سقف مصرف Gemini رسیدید. در پلن رایگان معمولاً یعنی ویدئو طولانی است — یک دقیقه صبر کنید و دوباره امتحان کنید، یا ویدئوی کوتاه‌تری را امتحان کنید.';

  @override
  String get aiVideoFailedSlow =>
      'دیدن این ویدئو بیش از حد طول کشید. دوباره امتحان کنید یا ویدئوی کوتاه‌تری را امتحان کنید.';

  @override
  String aiVideoFailedRefused(String code, String reason) {
    return 'Gemini این ویدئو را ندید ($code): $reason';
  }

  @override
  String get aiVideoRefusedReason =>
      'ممکن است خصوصی، دارای محدودیت سنی یا برای این مدل خیلی طولانی باشد';

  @override
  String get aiVideoFailedSilent =>
      'Gemini چیزی دربارهٔ ویدئو نگفت. دوباره امتحان کنید.';

  @override
  String get aiVideoFailedChanged =>
      'یادداشت هنگام دیدن ویدئو حذف شد یا لینکش عوض شد و چیزی نگه داشته نشد.';

  @override
  String get setAside => 'بایگانی';

  @override
  String get setAsideSheetTitle => 'تا کِی بایگانی شود؟';

  @override
  String get setAsideSheetHint =>
      'از صفحه‌ی اصلی می‌رود ولی در کتابخانه می‌ماند و با جستجو پیدا می‌شود. اگر زمانی انتخاب کنید، خودش برمی‌گردد.';

  @override
  String get setAsideUntilBack => 'تا خودم برش گردانم';

  @override
  String get setAsideThisEvening => 'امروز عصر';

  @override
  String get setAsideTomorrow => 'فردا صبح';

  @override
  String get setAsideNextWeek => 'هفته‌ی بعد';

  @override
  String get setAsidePickDate => 'انتخاب تاریخ…';

  @override
  String get setAsideDone => 'بایگانی شد';

  @override
  String setAsideDoneUntil(String when) {
    return 'تا $when بایگانی شد';
  }

  @override
  String setAsideGroupDone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت بایگانی شد';
  }

  @override
  String setAsideBackBanner(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString یادداشت از بایگانی برگشت';
  }

  @override
  String get setAsideBringBack => 'خروج از بایگانی';

  @override
  String get setAsideSection => 'بایگانی';

  @override
  String get setAsideSectionHint => 'از صفحه‌ی اصلی کنار رفته‌اند، نه حذف';

  @override
  String get setAsidePageTitle => 'بایگانی';

  @override
  String get setAsideEmptyTitle => 'بایگانی خالی است';

  @override
  String get setAsideEmptyBody =>
      'یادداشتی را نگه دارید و «بایگانی» را بزنید تا فعلاً از سر راه برود. با جستجو پیدا می‌شود و می‌تواند خودش برگردد.';

  @override
  String setAsideBackOn(String when) {
    return 'برمی‌گردد $when';
  }

  @override
  String get setAsideMark => 'بایگانی‌شده';

  @override
  String setAsideCountLabel(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت بایگانی‌شده',
    );
    return '$_temp0';
  }

  @override
  String get setAsideAllClear => 'همه‌چیز مرتب است';

  @override
  String get setAsideView => 'دیدن بایگانی';

  @override
  String get archiveReadOnly =>
      'بایگانی‌شده — تا از بایگانی بیرونش نیاورید فقط خواندنی است.';

  @override
  String get archiveComingBack => 'خودشان برمی‌گردند';

  @override
  String get archiveWaiting => 'منتظر شما';

  @override
  String archiveBackIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز دیگر برمی‌گردد',
      one: 'فردا برمی‌گردد',
      zero: 'امروز برمی‌گردد',
    );
    return '$_temp0';
  }

  @override
  String get trashRestored => 'یادداشت بازیابی شد';

  @override
  String get trashPurgeWaitingForSync =>
      'برای حذف دائمی، اول یادداشت‌های حذف‌شده را همگام کنید.';

  @override
  String get trashDeletionPending => 'در انتظار حذف دائمی';

  @override
  String get archiveUnarchived => 'به صفحهٔ اصلی برگشت';

  @override
  String get archiveDeleteAll => 'حذف همه';

  @override
  String archiveDeleteAllBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString یادداشت بایگانی‌شده به سطل زباله می‌روند و ۳۰ روز آنجا می‌مانند.',
      one: 'یک یادداشت بایگانی‌شده به سطل زباله می‌رود و ۳۰ روز آنجا می‌ماند.',
    );
    return '$_temp0';
  }

  @override
  String archiveBringBackAllBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString یادداشت به صفحهٔ اصلی برمی‌گردند.',
      one: 'یک یادداشت به صفحهٔ اصلی برمی‌گردد.',
    );
    return '$_temp0';
  }

  @override
  String get archiveBringBackAll => 'خروج همه از بایگانی';

  @override
  String archivedAgo(String when) {
    return 'بایگانی‌شده $when';
  }

  @override
  String trashGoneIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز دیگر برای همیشه پاک می‌شود',
      one: 'فردا برای همیشه پاک می‌شود',
      zero: 'امروز برای همیشه پاک می‌شود',
    );
    return '$_temp0';
  }

  @override
  String get tagsHint =>
      'هر برچسب با رنگ خودش و سهمی که از کتابخانه‌تان دارد. از منوی هر برچسب می‌توانید رنگ، نام، ادغام یا حذفش را تغییر دهید.';

  @override
  String get threadsHint =>
      'یادداشت‌هایی که به هم پیوسته‌اند و از قدیمی به جدید یک داستان می‌سازند. یک رشته را باز کنید تا دنبالش کنید.';

  @override
  String threadLastActive(String when) {
    return 'آخرین افزودن $when';
  }

  @override
  String get vaultCardChecksum =>
      'رقم آخر با بقیهٔ شماره نمی‌خواند. شاید باز هم درست باشد — با خود کارت مقایسه کنید.';

  @override
  String vaultBankGuess(String bank) {
    return 'شبیه $bank است';
  }

  @override
  String get desktopNotes => 'یادداشت‌ها';

  @override
  String get translationAutoDetect => 'تشخیص خودکار';

  @override
  String get translationDetecting => 'در حال تشخیص زبان‌های متن…';

  @override
  String get translationChooseLanguage => 'زبان ترجمه';

  @override
  String get translationMoreLanguages => 'زبان‌های بیشتر';

  @override
  String get translationContinue => 'ادامه ترجمه';

  @override
  String get translationLongWarning =>
      'این متن خیلی طولانیه! ترجمه کاملش ممکنه زمان‌بر باشه و نکس بهترین گزینه برای چنین حجم بزرگی نباشه. بااین‌حال، اگر مایل باشی می‌تونیم ادامه بدیم.';

  @override
  String get translationTooLarge =>
      'این متن از محدودیت فعلی نکس، یعنی ۱۰۰٬۰۰۰ کاراکتر، بزرگ‌تر است. برای ترجمه کامل، آن را به چند یادداشت کوچک‌تر تقسیم کنید.';

  @override
  String translationProgress(String done, String total) {
    return '$done بخش از $total بخش ترجمه شده است. بخش‌های تکمیل‌شده در همین نشست حفظ می‌شوند.';
  }

  @override
  String get aiFailureNetwork =>
      'ارتباط با سرویس هوش مصنوعی برقرار نشد. اتصال را بررسی و دوباره تلاش کنید.';

  @override
  String get aiFailureTimeout =>
      'پردازش سرویس هوش مصنوعی در زمان مجاز تمام نشد. دوباره تلاش کنید؛ بخش‌های ترجمه‌شده حفظ شده‌اند.';

  @override
  String get aiFailureRateLimit =>
      'محدودیت استفاده سرویس هوش مصنوعی رسیده است. کمی بعد تلاش کنید یا سهمیه سرویس را بررسی کنید.';

  @override
  String get aiFailureCredentials =>
      'سرویس هوش مصنوعی دسترسی را نپذیرفت. کلید و دسترسی به مدل انتخابی را بررسی کنید.';

  @override
  String get aiFailureUnsupported =>
      'سرویس هوش مصنوعی این فرمت فایل را نمی‌پذیرد. از فرمت پشتیبانی‌شده استفاده کنید.';

  @override
  String get aiFailureTooLarge =>
      'این فایل از سقف امن ارسال نکس یا محدودیت حجم درخواست سرویس بزرگ‌تر است. فایل کوچک‌تری انتخاب کنید یا صوت را تقسیم کنید.';

  @override
  String get aiFailureMissingFile =>
      'فایل اصلی پیدا نشد یا خالی است. فایل را بررسی کنید.';

  @override
  String get aiFailureUnknown =>
      'سرویس هوش مصنوعی نتوانست این درخواست را کامل کند. علت دقیق مشخص نیست؛ می‌توانید دوباره تلاش کنید.';

  @override
  String get aiImageUnreadable =>
      'تصویر پردازش شد، اما محتوای قابل‌تشخیصی برای توصیف به دست نیامد. تصویر واضح‌تری امتحان کنید.';

  @override
  String get aiAudioNoSpeech =>
      'صوت پردازش شد، اما گفتار قابل‌تشخیصی برنگشت. ضبط واضح‌تری امتحان کنید.';

  @override
  String get translationSuggestedLanguage =>
      'چون متن به زبان مقصد پیش‌فرض بود، زبان متفاوتی پیشنهاد شد.';

  @override
  String get aiEditTooLong =>
      'این متن برای ویرایش کامل در یک درخواست طولانی است. متن کوتاه‌تری را امتحان کنید؛ متن اصلی شما حفظ شده است.';

  @override
  String briefUpdatedMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString دقیقه قبل';
  }

  @override
  String briefUpdatedHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ساعت قبل';
  }

  @override
  String briefUpdatedHoursMinutes(int hours, int minutes) {
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '$hoursString ساعت و $minutesString دقیقه قبل';
  }

  @override
  String briefUpdatedDaysHours(int days, int hours) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return '$daysString روز و $hoursString ساعت قبل';
  }

  @override
  String briefLastUpdated(String when) {
    return 'آخرین به‌روزرسانی: $when';
  }

  @override
  String get pinModuleLoading => 'در حال خواندن…';

  @override
  String get pinModuleUnavailable => 'برای مشاهده باز کنید';

  @override
  String pinHabitsProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString از $totalString انجام شد';
  }

  @override
  String pinHabitsLeft(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString عادت مانده';
  }

  @override
  String get pinHabitsRest => 'امروز عادتی نمانده';

  @override
  String get pinHabitsEmpty => 'اولین عادت را اضافه کنید';

  @override
  String pinWordsDue(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString واژه برای مرور';
  }

  @override
  String pinWordsNew(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString واژهٔ جدید امروز';
  }

  @override
  String get pinWordsEmpty => 'اولین واژه را اضافه کنید';

  @override
  String get pinOccasionsEmpty => 'یک مناسبت اضافه کنید';

  @override
  String pinOccasionInDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString روز دیگر';
  }

  @override
  String pinPauseDuration(String time) {
    return '$time تنفس';
  }

  @override
  String get pinCycleSetup => 'چرخه را تنظیم کنید';

  @override
  String get pinCycleLog => 'حال امروزتان را ثبت کنید';

  @override
  String get filterUntagged => 'بدون تگ';

  @override
  String get noteEmoji => 'نشان';

  @override
  String get noteEmojiMore => 'نشان‌های بیشتر';

  @override
  String get noteEmojiRemove => 'حذف نشان';

  @override
  String get commitmentMarkOccurrence => 'ثبت انجام این نوبت';

  @override
  String get memoryTitle => 'حافظه';

  @override
  String get memorySubtitle => 'معرفی کوتاه برای دستیار.';

  @override
  String get memorySwitchSubtitle =>
      'استفاده از معرفی شما در درخواست‌های دستیار؛ با خاموش‌کردن، متن محفوظ می‌ماند.';

  @override
  String get memoryConsentBody =>
      'با روشن‌بودن حافظه، معرفی شما همراه درخواست‌های دستیار به سرویس هوش مصنوعی انتخابی ارسال می‌شود. با مدل آفلاین، متن روی همین دستگاه می‌ماند. هیچ یادگیری خودکاری انجام نمی‌شود و خاموش‌کردن حافظه متن را حذف نمی‌کند.';

  @override
  String get memoryEnable => 'فعال‌کردن حافظه';

  @override
  String get rescueBackupTitle => 'بکاپ نجات کتابخانه';

  @override
  String get rescueBackupHint =>
      'ذخیرهٔ اطلاعات قابل بازیابی، حتی با وجود فایل‌های مفقود.';

  @override
  String get rescueBackupWarning =>
      'این نسخه ممکن است کامل نباشد. فایل‌های مفقود مشخص می‌شوند و پس از بازیابی هم در دسترس نخواهند بود. تنظیمات و خزانهٔ خصوصی در این نسخه نیستند.';

  @override
  String rescueBackupMissing(int count) {
    return 'فایل‌های مفقود: $count';
  }

  @override
  String spanMonths(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ماه',
    );
    return '$_temp0';
  }

  @override
  String get timelineArrange => 'دسته‌بندی';

  @override
  String get timelineArrangeTime => 'زمان';

  @override
  String get timelineArrangeType => 'نوع';

  @override
  String get timelineArrangeTag => 'تگ';

  @override
  String timelineArrangeHint(String by) {
    String _temp0 = intl.Intl.selectLogic(by, {
      'type': 'یادداشت‌ها در قفسه‌های هر نوع، با چند تای تازه‌ترِ هر کدام. سنجاق‌شده‌ها بالا می‌مانند.',
      'tag': 'یادداشت‌ها در قفسه‌های هر تگ؛ یادداشتی با دو تگ در هر دو هست. سنجاق‌شده‌ها بالا می‌مانند.',
      'other': 'جدیدترین‌ها بالا هستند. یادداشت‌های قدیمی‌تر بر اساس ماه دسته‌بندی می‌شوند.',
    });
    return '$_temp0';
  }

  @override
  String timelineShelfType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'text': 'نوشته‌ها',
      'voice': 'صداها',
      'photo': 'رسانه',
      'file': 'فایل‌ها',
      'checklist': 'چک‌لیست‌ها',
      'link': 'لینک‌ها',
      'other': 'یادداشت‌ها',
    });
    return '$_temp0';
  }

  @override
  String shelfSeeAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'دیدن همهٔ $countString تا',
    );
    return '$_temp0';
  }

  @override
  String get shelfSeeAllUncounted => 'دیدن همه';

  @override
  String get groupMoveUp => 'بالاتر ببر';

  @override
  String get groupMoveDown => 'پایین‌تر ببر';

  @override
  String moduleRemoveFailed(String name) {
    return 'رکوردهای $name پاک نشد، پس چیزی برداشته نشد. دوباره امتحان کنید.';
  }

  @override
  String aiDaySummaryMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString مورد دیگر';
  }

  @override
  String get homeViewAsGrid => 'نمایش شبکه‌ای';

  @override
  String get homeViewAsList => 'نمایش فهرستی';

  @override
  String get cardPlay => 'پخش';

  @override
  String get cardPause => 'مکث';

  @override
  String tilePdfPages(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString صفحه',
    );
    return '$_temp0';
  }

  @override
  String tileMorePhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '+$countString';
  }

  @override
  String tileLinkKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'video': 'ویدئو',
      'post': 'پست',
      'profile': 'پروفایل',
      'repo': 'مخزن کد',
      'article': 'مطلب',
      'place': 'مکان',
      'file': 'فایل',
      'other': 'صفحه',
    });
    return '$_temp0';
  }

  @override
  String get moduleSettingsTitle => 'چیدمان ابزارها و ماژول‌ها';

  @override
  String get moduleSettingsTip => 'چیدمان';

  @override
  String get moduleSettingsHome => 'روی صفحهٔ اصلی';

  @override
  String get moduleSettingsHomeHint =>
      'بالای یادداشت‌هایتان می‌نشینند. بکشید تا ترتیبشان عوض شود.';

  @override
  String get moduleSettingsHomeEmpty =>
      'هنوز چیزی سنجاق نشده. سنجاق کنار هر ابزار را در پایین بزنید تا بالای یادداشت‌هایتان بیاید.';

  @override
  String get moduleSettingsYours => 'ماژول‌های شما';

  @override
  String get moduleSettingsYoursHint =>
      'برای تغییر ترتیب در صفحهٔ ماژول‌ها، آن‌ها را بکشید.';

  @override
  String get moduleSettingsNoModules => 'هنوز ماژولی اضافه نکرده‌اید.';

  @override
  String get moduleDragTip => 'برای جابه‌جایی بکشید';

  @override
  String modulesSummary(int added, int available) {
    final intl.NumberFormat addedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String addedString = addedNumberFormat.format(added);
    final intl.NumberFormat availableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String availableString = availableNumberFormat.format(available);

    String _temp0 = intl.Intl.pluralLogic(
      added,
      locale: localeName,
      other: '$addedString اضافه‌شده',
      zero: 'هیچ‌کدام اضافه نشده',
    );
    String _temp1 = intl.Intl.pluralLogic(
      available,
      locale: localeName,
      other: '$availableString برای افزودن',
      zero: 'چیزی برای افزودن نمانده',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String moduleCategory(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'money': 'پول',
      'health': 'سلامت و عادت',
      'everyday': 'روزمره',
      'work': 'نوشتن و کار',
      'security': 'امنیت',
      'other': 'همه',
    });
    return '$_temp0';
  }

  @override
  String get moduleWant => 'این را می‌خواهم';

  @override
  String get moduleWanted => 'می‌خواهمش';

  @override
  String get moduleWantBanner =>
      'علامت خورد. به سازنده هم بگویید تا زودتر بیاید؟';

  @override
  String get moduleWantTell => 'بگویید';

  @override
  String moduleWantIdea(String name) {
    return 'دوست دارم «$name» به نکس اضافه شود.';
  }

  @override
  String get remindClears => 'پس از انجام، یادداشت حذف شود';

  @override
  String get remindClearsHint =>
      'پس از انجام، یادداشت به «اخیراً حذف‌شده» می‌رود';

  @override
  String remindClearedNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'انجام شد؛ $countString یادداشت به «اخیراً حذف‌شده» رفت',
      one: 'انجام شد؛ یادداشت به «اخیراً حذف‌شده» رفت',
    );
    return '$_temp0';
  }

  @override
  String get remindClearsOnCard => 'پس از انجام حذف می‌شود';

  @override
  String get onboardingModulesTitle => 'ابزارهای کوچک، هر وقت خواستید';

  @override
  String get onboardingModulesBody =>
      'نکس پیش از هر چیز جای یادداشت است. کنارش می‌توانید ابزارهای کوچکی اضافه کنید — عادت‌ها، تولدها، داروها، چک و اقساط، پارک خودرو، طلا و چیزهای دیگر. هر کدام تا اضافه‌اش نکنید خاموش می‌ماند و داده‌اش را جدا نگه می‌دارد. همین حالا هر کدام را بزنید تا اضافه شود، یا بعداً از «ماژول‌ها».';

  @override
  String get tipLabel => 'نکته';

  @override
  String get tipClose => 'بستن این نکته';

  @override
  String get tipTurnOff => 'دیگر نکته نشان نده';

  @override
  String get tipOpenTools => 'باز کردن ابزارها';

  @override
  String get layoutTips => 'نکته‌ها';

  @override
  String get tipReminderClearsTitle => 'یادآوری‌ای که خودش جمع می‌کند';

  @override
  String get tipReminderClearsBody =>
      'یادآوری یک‌باره می‌تواند پس از انجام، یادداشتش را هم بردارد: کنار «تکرار»، «پس از انجام، یادداشت حذف شود» را بزنید. با «انجام شد» در اعلان، یا باز و بسته کردن یادداشت پس از به صدا درآمدن، یادداشت به «اخیراً حذف‌شده» می‌رود — با امکان برگرداندن.';

  @override
  String get tipModulesTitle => 'ابزارهای کوچک کنار یادداشت‌ها';

  @override
  String get tipModulesBody =>
      'عادت‌ها، تولدها، داروها، چک و اقساط، پارک خودرو و چیزهای دیگر در «ماژول‌ها» هستند. فقط همان‌هایی را که می‌خواهید اضافه کنید.';

  @override
  String get tipPinToolsTitle => 'ابزارهایتان روی صفحهٔ خانه';

  @override
  String get tipPinToolsBody =>
      'در صفحهٔ ماژول‌ها، دکمهٔ چیدمان را بزنید و ابزار دلخواهتان را بالای یادداشت‌ها سنجاق کنید.';

  @override
  String get tipFlickPlusTitle => 'با کشیدن + یک قدم جلوتر';

  @override
  String get tipFlickPlusBody =>
      '+ را به چپ یا راست بکشید تا میان‌بُر همان سمت اجرا شود. کار هر طرف را در تنظیمات ← اشاره‌ها و منوها انتخاب کنید.';

  @override
  String get tipSendLaterTitle => 'یادداشتی برای آینده';

  @override
  String get tipSendLaterBody =>
      'دکمهٔ ارسال را به‌جای زدن نگه دارید تا یادداشت هر وقت خواستید برسد — فردا صبح، ماه بعد، سال بعد.';

  @override
  String get tipGridTitle => 'یادداشت‌ها به شکل کاشی';

  @override
  String get tipGridBody =>
      'در «چیدمان خانه»، نمای «شبکه‌ای» را انتخاب کنید تا یادداشت‌ها به‌شکل کاشی دیده شوند. یادداشت صوتی را می‌توانید از همان کاشی پخش کنید.';

  @override
  String get tipGroupByTitle => 'دسته‌بندی بر اساس چه، نه کی';

  @override
  String get tipGroupByBody =>
      'در «چیدمان خانه» می‌توانید یادداشت‌ها را به‌جای روز، بر اساس نوع یا برچسب در قفسه‌های جدا ببینید.';

  @override
  String get tipPinchTitle => 'بستن همهٔ روزها با هم';

  @override
  String get tipPinchBody =>
      'دو انگشت را روی خط زمانی به هم نزدیک کنید تا همهٔ روزها یا قفسه‌ها جمع شوند. برای باز کردن دوباره، انگشت‌ها را از هم دور کنید.';

  @override
  String get tipPinNoteTitle => 'یادداشتی همیشه بالا';

  @override
  String get tipPinNoteBody =>
      'یادداشتی را نگه دارید و «پین کردن» را بزنید. تا پنج یادداشت بالای خط زمانی می‌مانند.';

  @override
  String get tipSelectTitle => 'چند یادداشت با هم';

  @override
  String get tipSelectBody =>
      'دایرهٔ کنار یک کارت را بزنید تا انتخاب شروع شود؛ بعد همه را با هم برچسب بزنید، پین یا بایگانی کنید یا حذف کنید.';

  @override
  String get tipArchiveTitle => 'دور از چشم، نه حذف';

  @override
  String get tipArchiveBody =>
      '«بایگانی» یادداشت را تا زمانی که می‌گویید — امشب، هفتهٔ بعد — از صفحهٔ خانه برمی‌دارد و بعد خودش برمی‌گرداند.';

  @override
  String get tipLockTitle => 'قفل نکس با اثر انگشت';

  @override
  String get tipLockBody =>
      '«قفل برنامه» را در تنظیمات روشن کنید تا نکس فقط برای خودتان باز شود.';

  @override
  String get tipBackupTitle => 'یک نسخه در جای امن';

  @override
  String get tipBackupBody =>
      'در تنظیمات ← داده و پشتیبان ← پشتیبان‌گیری و بازیابی، «کپی خودکار در یک پوشه» را روشن کنید. برای دسترسی به نسخهٔ پشتیبان در صورت گم‌شدن گوشی، پوشه‌ای همگام‌شده مثل گوگل‌درایو را در صورت دسترسی انتخاب کنید.';

  @override
  String get tipWidgetTitle => 'نکس روی صفحهٔ اصلی گوشی';

  @override
  String get tipWidgetBody =>
      'ابزارک «خط زمانی Nex» را از لانچر اضافه کنید تا یادداشت، صدا یا عکس را با یک لمس شروع کنید.';

  @override
  String get tipShareInTitle => 'ذخیره از هر اپی';

  @override
  String get tipShareInBody =>
      'هر چیزی را به نکس بفرستید، یا در اپ دیگری متنی را انتخاب کنید و از منو «ذخیره در Nex» را بزنید.';

  @override
  String get tipTrashTitle => 'حذف‌شده، از دست‌رفته نیست';

  @override
  String get tipTrashBody =>
      'یادداشت‌های حذف‌شده ۳۰ روز در کتابخانه ← سطل زباله می‌مانند و هر کدام را می‌شود برگرداند.';

  @override
  String get tipRecapWidgetTitle => 'مرور نکس روی صفحهٔ اصلی گوشی';

  @override
  String get tipRecapWidgetBody =>
      'ابزارک «خلاصه هوشمند» را از لانچر اندروید اضافه کنید. تا آماده شدن مرور جدید، آخرین خلاصهٔ موفق را همان‌جا می‌بینید.';

  @override
  String get tipNightPreviewTitle => 'تم را در حالت شب ببینید';

  @override
  String get tipNightPreviewBody =>
      'به تنظیمات ← ظاهر ← تم بروید. پیش از انتخاب تم، ظاهر آن را در حالت روشن، تیره و شب امتحان کنید.';

  @override
  String get tipEditorUndoTitle => 'یک قدم به عقب در ویرایش یادداشت';

  @override
  String get tipEditorUndoBody =>
      'با «برگرداندن» و «تکرار» در ویرایشگر، تغییرات را قدم‌به‌قدم برگردانید یا دوباره اعمال کنید. قالب‌بندی را هم می‌توانید برگردانید.';

  @override
  String get tipGuideTitle => 'هر کاری که نکس می‌کند';

  @override
  String get tipGuideBody =>
      'راهنما همهٔ بخش‌های برنامه را توضیح می‌دهد و همیشه در تنظیمات هست.';

  @override
  String get toolDatesTitle => 'تاریخ‌های ابزارها';

  @override
  String get toolDatesToday => 'امروز';

  @override
  String get toolDatesTomorrow => 'فردا';

  @override
  String toolDatesIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز دیگر',
    );
    return '$_temp0';
  }

  @override
  String toolDatesLate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString روز عقب افتاده',
    );
    return '$_temp0';
  }

  @override
  String toolDatesMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString مورد دیگر',
    );
    return '$_temp0';
  }

  @override
  String toolDatesCount(String title, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$title ($countString مورد)';
  }

  @override
  String get layoutToolDates => 'تاریخ ابزارها';

  @override
  String get tipToolDatesTitle => 'تاریخ‌های ابزارها، روی صفحهٔ اصلی';

  @override
  String get tipToolPeekTitle => 'نگاهی سریع به ابزار';

  @override
  String get tipToolPeekBody =>
      'ماژول سنجاق‌شده را بزنید تا نمای سریعش همین‌جا باز شود: چه در خود دارد و چه پیش رو دارد. فقط وقتی می‌خواهید چیزی را تغییر دهید، خودش را باز کنید.';

  @override
  String get tipToolDatesBody =>
      'سررسیدهای عقب‌افتاده و پیشِ روی ابزارها بالای یادداشت‌ها دیده می‌شوند. موارد خصوصی با نام ابزار و تعدادشان نمایش داده می‌شوند. این بخش را از «چیدمان خانه» تنظیم کنید.';

  @override
  String toolDatesWhat(String title, String what) {
    return '$title، $what';
  }

  @override
  String get toolsPinSettings => 'میان‌برهای صندوق خصوصی';

  @override
  String get toolsUnpinned => 'ابزارهای خصوصی دیگر';

  @override
  String get peekFacts => 'جزئیات';

  @override
  String get peekFewerFacts => 'جزئیات کمتر';

  @override
  String peekPrivateDates(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString موعد خصوصی',
      one: 'یک موعد خصوصی',
    );
    return '$_temp0';
  }

  @override
  String get peekNothing => 'هنوز چیزی اینجا نیست؛ برای شروع بازش کنید.';

  @override
  String get peekComing => 'پیش رو';

  @override
  String peekOpen(String module) {
    return 'باز کردن «$module»';
  }

  @override
  String moneyToman(String amount) {
    return '$amount تومان';
  }

  @override
  String get code => 'کد';

  @override
  String get codeIndent => 'افزایش تورفتگی خط‌ها';

  @override
  String get codeOutdent => 'کاهش تورفتگی خط‌ها';

  @override
  String get askAboutCode => 'دربارهٔ این کد بپرس';

  @override
  String get chatCodeExplain => 'توضیح بده این کد چه کار می‌کند';

  @override
  String get chatCodeReview => 'این کد را از نظر خطا بررسی کن';

  @override
  String get chatCodeTests => 'برای این کد چند مورد تست پیشنهاد بده';

  @override
  String get codeSuggestedLanguage => 'انتخاب زبان پیشنهادی';

  @override
  String bannerPending(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString پیام در صف';
  }

  @override
  String get codeShowMore => 'نمایش کد بیشتر';

  @override
  String get codeShowLess => 'نمایش کد کمتر';

  @override
  String get codeLineNumbers => 'شمارهٔ خط';

  @override
  String get codeShareFile => 'اشتراک‌گذاری کد به‌صورت فایل';

  @override
  String get codeShareFailed => 'اشتراک‌گذاری فایل کد انجام نشد';

  @override
  String get codeFind => 'جست‌وجو در کد';

  @override
  String get codeNoMatches => 'عبارت در این کد پیدا نشد';

  @override
  String codeFirstMatches(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'نمایش $countString نتیجهٔ اول';
  }

  @override
  String get codeWrap => 'شکستن خط‌های بلند';

  @override
  String get codeHint => 'Paste or type code';

  @override
  String get codeLanguage => 'زبان';

  @override
  String get codeLanguagePlainText => 'متن ساده';

  @override
  String get codeLanguageDart => 'دارت';

  @override
  String get codeLanguageJavaScript => 'جاوااسکریپت';

  @override
  String get codeLanguagePython => 'پایتون';

  @override
  String get codeLanguageJson => 'جیسون';

  @override
  String get codeLanguageHtml => 'HTML';

  @override
  String get codeLanguageCss => 'CSS';

  @override
  String get codeLanguagePhp => 'PHP';

  @override
  String get copyCode => 'کپی کد';

  @override
  String get editCode => 'ویرایش کد';

  @override
  String get formatMenu => 'قالب‌بندی';

  @override
  String get textSyncTitle => 'همگام‌سازی آزمایشی دستگاه‌ها';

  @override
  String get textSyncInvalidServer =>
      'یک نشانی معتبر HTTPS برای سرور وارد کنید (مثلاً https://sync.example.com).';

  @override
  String get textSyncInvalidCode =>
      'کد جفت‌سازی نامعتبر، مصرف‌شده یا منقضی است. کد تازه‌ای بسازید و دوباره تلاش کنید.';

  @override
  String get textSyncDisabled =>
      'همگام‌سازی آزمایشی دستگاه‌ها روی این سرور خاموش است.';

  @override
  String textSyncServerError(String code) {
    return 'سرور با خطا پاسخ داد ($code). کمی بعد دوباره تلاش کنید.';
  }

  @override
  String get textSyncInvalidResponse =>
      'پاسخ سرور برای جفت‌سازی معتبر نبود. نشانی سرور را بررسی کنید.';

  @override
  String get textSyncUnreachable =>
      'اتصال به سرور برقرار نشد. اینترنت و نشانی سرور را بررسی کنید.';

  @override
  String get textSyncDifferentServer =>
      'این کتابخانه به سرور دیگری متصل بوده است. برای تغییر، «استفاده از سرور دیگر» را بزنید.';

  @override
  String get textSyncDifferentLibrary =>
      'این کد جفت‌سازی متعلق به کتابخانهٔ دیگری است، نه کتابخانه‌ای که به این گوشی وصل بوده.';

  @override
  String get textSyncRequestFailed =>
      'درخواست انجام نشد. سرور و کد جفت‌سازی را بررسی کنید.';

  @override
  String get textSyncInvite => 'جفت‌سازی گوشی دیگر';

  @override
  String textSyncInviteInstructions(String expiry) {
    return 'نشانی سرور و این کد یک‌بارمصرف را در گوشی دیگر وارد کنید. اعتبار تا $expiry.';
  }

  @override
  String get textSyncServer => 'سرور HTTPS';

  @override
  String get textSyncCopyServer => 'کپی نشانی سرور';

  @override
  String get textSyncOneUseCode => 'کد جفت‌سازی یک‌بارمصرف';

  @override
  String get textSyncCopyCode => 'کپی کد جفت‌سازی';

  @override
  String get textSyncDisconnectTitle => 'اتصال این گوشی قطع شود؟';

  @override
  String get textSyncDisconnectBody =>
      'همگام‌سازی این گوشی متوقف می‌شود و یادداشت‌هایش همین‌جا می‌مانند.';

  @override
  String get textSyncDisconnect => 'قطع اتصال';

  @override
  String get textSyncFreshCode =>
      'یک کد جفت‌سازی تازه از گوشی جفت‌شدهٔ دیگر یا مدیر سرور وارد کنید.';

  @override
  String get textSyncDisconnected => 'اتصال گوشی قطع شد';

  @override
  String get textSyncRevocationUnconfirmed =>
      'اتصال در گوشی قطع شد. لغو دسترسی در سرور تأیید نشد.';

  @override
  String get textSyncSwitchTitle => 'استفاده از سرور همگام‌سازی دیگر؟';

  @override
  String get textSyncSwitchBody =>
      'یادداشت‌های روی این گوشی می‌مانند. جفت‌سازی با یک کتابخانهٔ دیگر ممکن است یادداشت‌های متنی آن را با این گوشی ترکیب کند.';

  @override
  String get textSyncSwitch => 'تغییر سرور';

  @override
  String get textSyncOfflineOnly => 'فقط آفلاین · بدون همگام‌سازی';

  @override
  String get textSyncOfflineOnlyDetail =>
      'نکس کاملاً آفلاین کار می‌کند. تا وقتی این گوشی را جفت نکنید، هیچ داده‌ای آپلود نمی‌شود.';

  @override
  String get textSyncConnected => 'متصل';

  @override
  String get textSyncPending => 'تغییرات در انتظار همگام‌سازی';

  @override
  String get textSyncSynced => 'همهٔ یادداشت‌های متنیِ واجد شرایط همگام هستند';

  @override
  String get textSyncSyncing => 'در حال همگام‌سازی…';

  @override
  String get textSyncSyncingDetail =>
      'در حال تبادل یادداشت‌های متنی و برچسب‌ها';

  @override
  String get textSyncOffline => 'آفلاین · تغییرات روی همین گوشی می‌مانند';

  @override
  String get textSyncOfflineDetail =>
      'ویرایش‌های در انتظار پس از اتصال دوباره به‌صورت خودکار همگام می‌شوند.';

  @override
  String get textSyncExpired => 'دسترسی منقضی یا لغو شده است';

  @override
  String get textSyncExpiredDetail =>
      'برای ادامهٔ همگام‌سازی، اتصال را قطع و با یک کد تازه دوباره جفت کنید.';

  @override
  String get textSyncFailed => 'همگام‌سازی نیازمند توجه است';

  @override
  String get textSyncFailedDetail =>
      'یادداشت‌های شما روی همین گوشی امن هستند. برای تلاش دوباره «همگام‌سازی اکنون» را بزنید.';

  @override
  String textSyncLastSuccess(String date) {
    return 'آخرین همگام‌سازی موفق $date';
  }

  @override
  String get textSyncConflict =>
      'برای ویرایش هم‌زمانِ آفلاین یک کپی ذخیره شد تا هیچ متنی بی‌صدا جایگزین نشود.';

  @override
  String get textSyncOk => 'باشه';

  @override
  String get textSyncReconnect => 'اتصال دوباره';

  @override
  String get textSyncNow => 'همگام‌سازی اکنون';

  @override
  String get textSyncDevices => 'دستگاه‌ها و دسترسی';

  @override
  String get textSyncInviteHint => 'ساخت کد یک‌بارمصرف برای گوشی دوم';

  @override
  String get textSyncDisconnectHint =>
      'توقف همگام‌سازی و نگه داشتن همهٔ یادداشت‌ها روی گوشی';

  @override
  String get textSyncPair => 'جفت‌سازی این گوشی';

  @override
  String get textSyncPairHint =>
      'کد یک‌بارمصرف را از مدیر سرور آزمایشی یا گوشی جفت‌شده با آن بگیرید.';

  @override
  String get textSyncPreviousServer =>
      'این کتابخانه پیش‌تر به این سرور وصل بوده تا یادداشت‌های کتابخانه‌های متفاوت با هم مخلوط نشوند.';

  @override
  String get textSyncChangeServer => 'استفاده از سرور دیگر';

  @override
  String get textSyncCode => 'کد جفت‌سازی';

  @override
  String get textSyncEnable => 'جفت‌سازی و فعال کردن همگام‌سازی';

  @override
  String get textSyncIncluded =>
      'چه چیزهایی بین گوشی‌های جفت‌شده همگام می‌شوند';

  @override
  String get textSyncText => 'یادداشت‌های متنی و ویرایش‌ها';

  @override
  String get textSyncTextDetail =>
      'هنگام باز بودن نکس همگام می‌شوند. در ویرایش هم‌زمانِ آفلاین یک کپی ذخیره می‌شود تا متنی پاک نشود.';

  @override
  String get textSyncTags => 'برچسب‌ها و تغییر برچسب‌های هر یادداشت';

  @override
  String get textSyncDeletions => 'حذف یادداشت‌ها';

  @override
  String get textSyncDeletionsDetail =>
      'یادداشتی که در گوشی دیگر هم هست، به سطل زبالهٔ آن گوشی می‌رود. پس از همگام‌شدن حذف، برگرداندن یادداشت فقط روی همین گوشی انجام می‌شود.';

  @override
  String get textSyncExcluded => 'چه چیزهایی فقط روی همین گوشی می‌مانند';

  @override
  String get textSyncMedia =>
      'عکس‌ها، یادداشت‌های صوتی، فایل‌ها و یادداشت‌های دارای پیوست';

  @override
  String get textSyncReminders => 'یادداشت‌های دارای یادآور یا زمان‌بندی';

  @override
  String get textSyncModules => 'دفترچه‌ها و ماژول‌ها';

  @override
  String get textSyncModulesDetail =>
      'چرخه، عادت‌ها، اقساط، گارانتی‌ها و سایر داده‌های ماژول‌ها.';

  @override
  String get textSyncPrivate =>
      'خزانهٔ خصوصی، تنظیمات، کلیدهای هوش مصنوعی و مدل آفلاین';

  @override
  String get textSyncLocalChanges =>
      'حذف برچسب‌ها و یادداشت‌های برگردانده‌شده از سطل زباله پس از همگام‌سازی';

  @override
  String get textSyncTransfer => 'پشتیبان رمزگذاری‌شده و انتقال به گوشی جدید';

  @override
  String get textSyncTransferDetail =>
      'همگام‌سازی آزمایشی متن ساده را از طریق HTTPS به سروری که انتخاب می‌کنید می‌فرستد (سرور می‌تواند آن را بخواند). برای نسخهٔ رمزگذاری‌شده از همه‌چیز، از جمله در گوگل درایو، به بخش «پشتیبان‌گیری و بازیابی» بروید.';

  @override
  String get textSyncOff => 'خاموش';

  @override
  String get textSyncSyncingShort => 'در حال همگام‌سازی';

  @override
  String get textSyncOfflineShort => 'آفلاین';

  @override
  String get textSyncExpiredShort => 'نیازمند اتصال دوباره';

  @override
  String get textSyncFailedShort => 'نیازمند بررسی';

  @override
  String get textSyncPendingShort => 'تغییرات در انتظار';

  @override
  String get syncServerHint => 'https://sync.example.com';

  @override
  String get readArticle => 'خواندن در نکس';

  @override
  String get readArticleOfflineBadge => 'آفلاین';

  @override
  String get readerTitle => 'خواندن مطلب';

  @override
  String get readerLoading => 'در حال دریافت مطلب…';

  @override
  String readerReadingTime(int minutes) {
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '$minutesString دقیقه خواندن';
  }

  @override
  String get readerSaveOffline => 'ذخیرهٔ آفلاین';

  @override
  String get readerSavedOffline => 'ذخیره‌شده آفلاین';

  @override
  String get readerSavedOfflineBanner => 'برای خواندن آفلاین ذخیره شد';

  @override
  String get readerSaveFailed => 'ذخیرهٔ نسخهٔ آفلاین انجام نشد.';

  @override
  String get readerRemoveOffline => 'حذف نسخهٔ آفلاین';

  @override
  String get readerRemoveOfflineTitle => 'حذف نسخهٔ آفلاین؟';

  @override
  String get readerRemoveOfflineBody =>
      'فقط متن ذخیره‌شده برای خواندن آفلاین پاک می‌شود. یادداشت و پیوند شما دست‌نخورده در نکس می‌مانند.';

  @override
  String get readerRemovedOfflineBanner => 'نسخهٔ آفلاین حذف شد';

  @override
  String get readerRefreshFromWeb => 'به‌روزرسانی از وب';

  @override
  String get readerRefreshedBanner => 'مطلب به‌روزرسانی شد';

  @override
  String get readerRefreshFailed =>
      'به‌روزرسانی الان ممکن نشد. نسخهٔ ذخیره‌شدهٔ شما حفظ شد.';

  @override
  String get readerCopyText => 'کپی متن مطلب';

  @override
  String get readerOpenInBrowser => 'باز کردن در مرورگر';

  @override
  String get readerTextOnlyNote => 'فقط متن و تیترها · ذخیره‌شده روی همین گوشی';

  @override
  String get readerStyleTooltip => 'تنظیمات خواندن';

  @override
  String get readerStyleTitle => 'تنظیمات خواندن';

  @override
  String get readerTextSize => 'اندازهٔ متن';

  @override
  String get readerDecreaseTextSize => 'کوچک‌تر کردن متن';

  @override
  String get readerIncreaseTextSize => 'بزرگ‌تر کردن متن';

  @override
  String get readerTypeface => 'قلم';

  @override
  String get readerTypefaceSans => 'ساده';

  @override
  String get readerTypefaceSerif => 'کتابی';

  @override
  String get readerLineSpacing => 'فاصلهٔ خطوط';

  @override
  String get readerSpacingCompact => 'فشرده';

  @override
  String get readerSpacingBalanced => 'متعادل';

  @override
  String get readerSpacingAiry => 'باز';

  @override
  String get readerErrorNetworkTitle => 'دسترسی به این صفحه ممکن نشد';

  @override
  String get readerErrorNetworkBody =>
      'اتصال اینترنت را بررسی کنید و دوباره تلاش کنید، یا پیوند اصلی را در مرورگر باز کنید. یادداشت شما تغییری نکرده است.';

  @override
  String get readerErrorRestrictedTitle => 'این صفحه را در مرورگر باز کنید';

  @override
  String get readerErrorRestrictedBody =>
      'این صفحه نیاز به ورود به حساب یا دسترسی مستقیم دارد. نکس صفحات ورود یا اشتراک را دور نمی‌زند و یادداشت شما تغییری نکرده است.';

  @override
  String get readerErrorUnreadableTitle => 'نمایش متنی این صفحه ممکن نشد';

  @override
  String get readerErrorUnreadableBody =>
      'این صفحه متن مقالهٔ مشخصی برای نمایش ساده ندارد. یادداشت شما تغییری نکرده است و می‌توانید صفحهٔ اصلی را در مرورگر باز کنید.';

  @override
  String get readerRetry => 'تلاش دوباره';

  @override
  String get readerProgressLabel => 'پیشرفت مطالعه';

  @override
  String get followingTitle => 'دنبال‌شده‌ها';

  @override
  String get followingSubtitle => 'مقاله‌های فیدهایی که دنبال می‌کنید';

  @override
  String get followingAdd => 'دنبال کردن فید';

  @override
  String get followingEmpty =>
      'یک فید RSS یا Atom اضافه کنید تا تازه‌ترین مقاله‌هایش را اینجا ببینید.';

  @override
  String get followingUrl => 'نشانی فید';

  @override
  String get followingInvalidUrl =>
      'نشانی عمومی HTTPS یک فید RSS یا Atom را وارد کنید.';

  @override
  String get followingAdding => 'در حال باز کردن فید';

  @override
  String get followingAddFailed =>
      'فید خوانده نشد. نشانی را بررسی کنید یا دوباره تلاش کنید.';

  @override
  String get followingLimit => 'می‌توانید تا ۱۲ فید را دنبال کنید.';

  @override
  String get followingRefresh => 'به‌روزرسانی فید';

  @override
  String get followingRefreshing => 'در حال به‌روزرسانی فید';

  @override
  String get followingRefreshFailed =>
      'فید به‌روز نشد. آخرین مقاله‌های دریافت‌شده هنوز اینجا هستند.';

  @override
  String get followingNoArticles => 'این فید هنوز مقاله‌ای ندارد.';

  @override
  String followingUpdated(String date) {
    return 'آخرین به‌روزرسانی $date';
  }

  @override
  String followingSourceActions(String name) {
    return 'گزینه‌های $name';
  }

  @override
  String get followingRemove => 'حذف فید';

  @override
  String followingRemoveBody(String name) {
    return 'دیگر $name را دنبال نکنید؟ مقاله‌هایی که ذخیره کرده‌اید در کتابخانه می‌مانند.';
  }

  @override
  String get followingSave => 'ذخیرهٔ مقاله';

  @override
  String get followingSaved => 'مقاله ذخیره شد';

  @override
  String get followingOpenSaved => 'باز کردن یادداشت ذخیره‌شده';

  @override
  String get followingRelated => 'از یادداشت‌های شما';

  @override
  String get followingRefreshAll => 'به‌روزرسانی همهٔ فیدها';

  @override
  String followingAlreadyFollowing(String name) {
    return 'هم‌اکنون $name را دنبال می‌کنید';
  }

  @override
  String libraryFollowingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString فید',
      zero: 'مقاله‌های فیدهایی که دنبال می‌کنید',
    );
    return '$_temp0';
  }

  @override
  String get captureDailyPlanTemplate => 'الگوی برنامهٔ روزانه';

  @override
  String get captureSavedHiddenByFilter =>
      'ذخیره شد — پشت فیلتر فعال پنهان است';

  @override
  String get captureShowInTimeline => 'نمایش';

  @override
  String get smoothnessLabBlurStrength => 'شدت بلور';

  @override
  String get smoothnessLabScrimStrength => 'تیرگی پس‌زمینه';

  @override
  String get smoothnessLabScrimHint => 'مستقل از بلور؛ پیش‌فرض: ۴۵٪';

  @override
  String get motionAppearanceTitle => 'حرکت و افکت‌ها';

  @override
  String get motionAppearanceSubtitle =>
      'نحوه و سرعت باز و بسته‌شدن کارت‌ها و افکت‌های پس‌زمینه را تنظیم کنید.';

  @override
  String get smoothnessLabEffects => 'افکت‌های پس‌زمینه';

  @override
  String get smoothnessLabBlurEngine => 'نوع بلور';

  @override
  String get smoothnessLabLiveBlurHint =>
      'پس‌زمینه را در هر فریم محو می‌کند؛ ممکن است روی دستگاه‌های ضعیف سنگین‌تر باشد.';

  @override
  String get smoothnessLabOptimizedBlurHint =>
      'برای کاهش فشار پردازش، از تصویر محوشده استفاده می‌کند.';

  @override
  String get smoothnessLabOptimizedBlur => 'بهینه';

  @override
  String get smoothnessLabLiveBlur => 'زنده';

  @override
  String get smoothnessLabBlurTransition => 'نحوه اعمال بلور';

  @override
  String get smoothnessLabGradualBlur => 'تدریجی';

  @override
  String get smoothnessLabInstantBlur => 'فوری';

  @override
  String get smoothnessLabTiming => 'باز و بسته‌شدن کارت‌ها';

  @override
  String get smoothnessLabDetailLoading => 'بارگذاری جزئیات';

  @override
  String get smoothnessLabMeasurements => 'اندازه‌گیری‌ها';

  @override
  String get smoothnessLabTitle => 'آزمایشگاه توسعه';

  @override
  String get smoothnessLabTemporary => 'موقت';

  @override
  String get smoothnessLabDefault => 'پیش‌فرض';

  @override
  String get smoothnessLabCustom => 'سفارشی';

  @override
  String get smoothnessLabInfo =>
      'ابزارهای توسعه برای آزمایش نمایش جزئیات، اسکرول و انتقال صفحات.';

  @override
  String get smoothnessLabDepthTitle => 'افکت عمق صفحهٔ زیرین';

  @override
  String get smoothnessLabDepthSubtitle =>
      'عقب‌نشینی و گردشدن گوشه‌های صفحهٔ پشت پنل جزئیات';

  @override
  String get smoothnessLabBlurTitle => 'بلور صفحهٔ زیرین';

  @override
  String get smoothnessLabBlurSubtitle => 'محوکردن بخش قابل‌مشاهدهٔ بالای پنل';

  @override
  String get smoothnessLabOpenDuration => 'مدت بازشدن کارت';

  @override
  String get smoothnessLabCloseDuration => 'مدت بسته‌شدن کارت';

  @override
  String smoothnessLabDurationMs(String ms) {
    return '$ms میلی‌ثانیه';
  }

  @override
  String smoothnessLabDefaultValue(String value) {
    return 'پیش‌فرض: $value';
  }

  @override
  String get smoothnessLabCurveTitle => 'نحوه حرکت کارت';

  @override
  String get smoothnessLabCurveCurrent => 'پیش‌فرض';

  @override
  String get smoothnessLabCurveFasterStart => 'سریع‌تر در شروع';

  @override
  String get smoothnessLabCurveSofterEnd => 'نرم‌تر در پایان';

  @override
  String get smoothnessLabCurveCurrentDesc =>
      'حرکت متعادل که در انتها به‌آرامی متوقف می‌شود.';

  @override
  String get smoothnessLabCurveFasterStartDesc =>
      'کارت بلافاصله پس از لمس، سریع‌تر شروع به حرکت می‌کند.';

  @override
  String get smoothnessLabCurveSofterEndDesc =>
      'کارت در انتهای حرکت نرم‌تر و آرام‌تر متوقف می‌شود.';

  @override
  String get smoothnessLabLoadTitle => 'بارگذاری جزئیات';

  @override
  String get smoothnessLabLoadImmediate => 'حالت فعلی';

  @override
  String get smoothnessLabLoadDeferred => 'پس از پایان انیمیشن';

  @override
  String get smoothnessLabLoadImmediateDesc =>
      'رفتار فعلی: ساخت کامل محتوای یادداشت در همان فریم اول.';

  @override
  String get smoothnessLabLoadDeferredDesc =>
      'نمایش فوری قاب و دکمه‌ها و به‌تعویق‌انداختن ساخت محتوای سنگین تا پایان انیمیشن بازشدن.';

  @override
  String get smoothnessLabReset => 'بازنشانی تنظیمات حرکت';

  @override
  String get smoothnessLabResetDone => 'تنظیمات حرکت به پیش‌فرض بازگشت';

  @override
  String get cardLabTitle => 'ظاهر کارت‌ها';

  @override
  String get cardLabDescription =>
      'ظاهر کارت‌ها را در نمای فهرستی و شبکه‌ای دلخواه کنید. تغییرها همان لحظه در پیش‌نمایش دیده می‌شوند.';

  @override
  String get cardLabBorder => 'حاشیهٔ کارت';

  @override
  String get cardLabGradient => 'گرادیانت رنگ';

  @override
  String get cardLabIntensity => 'شدت رنگ';

  @override
  String get cardLabRadius => 'گردی گوشه‌ها';

  @override
  String get cardLabReset => 'بازنشانی ظاهر کارت‌ها';

  @override
  String get cardLabDefaultRadius => 'پیش‌فرض هر نما';

  @override
  String get cardLabGridMedia =>
      'رنگ اصلی تصاویر و حاشیهٔ انتخاب کارت حفظ می‌شوند.';

  @override
  String get smoothnessLabMeasure => 'اندازه‌گیری لگ';

  @override
  String get smoothnessLabMeasureHint =>
      'ابتدا ترکیب انتخابی عمق و تاری سنجیده می‌شود. برای سنجش اولین بار، نکس را از تنظیمات گوشی به‌اجبار متوقف کنید و دوباره اجرا کنید. پیش از باز کردن هر یادداشت یا پوشه‌ای به اینجا بیایید. حدود ۳۰ ثانیه در صفحهٔ خانه بمانید و به صفحه دست نزنید تا یک یادداشت متنی خودکار باز و بسته شود. تنظیمات و یادداشت‌ها تغییر نمی‌کنند.';

  @override
  String get smoothnessLabMeasureUnavailable =>
      'برای اندازه‌گیری، یک یادداشت متنی بدون یادآور در خانه داشته باشید و حرکت و کنتراست را در حالت عادی قرار دهید.';

  @override
  String get smoothnessLabMeasureInterrupted =>
      'اندازه‌گیری متوقف شد. دوباره از آزمایشگاه توسعه شروع کنید.';

  @override
  String get smoothnessLabScrollTitle => 'اندازه‌گیری روانی اسکرول';

  @override
  String get smoothnessLabScrollHint =>
      'صفحهٔ خانه را خودکار در مسیری یکسان بالا و پایین می‌برد و چشم‌انداز روشن و خاموش را مقایسه می‌کند. در این مدت از برنامه خارج نشوید و صفحه را لمس نکنید.';

  @override
  String get smoothnessLabPagesTitle => 'اندازه‌گیری روانی انتقال صفحات';

  @override
  String get smoothnessLabPagesHint =>
      'تنظیمات، کتابخانه و برنامه‌ریز را خودکار باز می‌کند و به خانه برمی‌گردد؛ با چشم‌انداز روشن و خاموش. در این مدت از برنامه خارج نشوید و صفحه را لمس نکنید.';

  @override
  String get smoothnessLabMotionUnavailable =>
      'برای اندازه‌گیری، خانه را با حرکت و کنتراست عادی و بدون جست‌وجو یا انتخاب آیتم باز کنید.';

  @override
  String get smoothnessLabScrollUnavailable =>
      'برای مقایسهٔ دو حالت چشم‌انداز، خانه باید محتوای قابل‌اسکرول بیشتری داشته باشد.';

  @override
  String get smoothnessLabDisplayTitle => 'تشخیص نمایشگر و VSync';

  @override
  String get smoothnessLabDisplayRefresh => 'به‌روزرسانی اطلاعات نمایشگر';

  @override
  String get smoothnessLabDisplayUnavailable =>
      'اطلاعات بومی نمایشگر اندروید روی این پلتفرم در دسترس نیست.';

  @override
  String get smoothnessLabChoreographerTitle => 'بررسی Choreographer';

  @override
  String get smoothnessLabChoreographerRunning =>
      'در حال اندازه‌گیری فریم‌های VSync…';

  @override
  String get smoothnessLabChoreographerHint =>
      'نرخ واقعی ارسال VSync توسط Choreographer اندروید را در حالت بیکار می‌سنجد تا محدودیت زمان‌بندی از بار رندر جدا شود.';

  @override
  String get smoothnessLabChoreographerUnavailable =>
      'بررسی بومی Choreographer فقط روی اندروید در دسترس است.';

  @override
  String get smoothnessLabMinimalBenchTitle => 'بنچمارک انیمیشن حداقلی';

  @override
  String get smoothnessLabMinimalBenchHint =>
      'یک انیمیشن بسیار سبک بدون کارت، شیشه یا بلور اجرا می‌کند و زمان‌بندی فریم فلاتر را کنار نرخ Choreographer بومی گزارش می‌دهد.';

  @override
  String get smoothnessLabMinimalBenchRun => 'اجرای بنچمارک';

  @override
  String get smoothnessLabMinimalBenchRunning => 'در حال اجرای بنچمارک…';

  @override
  String get smoothnessLabMinimalBenchReducedMotion =>
      'برای اجرای بنچمارک انیمیشن حداقلی، کاهش حرکت سیستم را خاموش کنید.';

  @override
  String get smoothnessLabMinimalBenchVisualLabel =>
      'نشانگر بنچمارک انیمیشن حداقلی';

  @override
  String get calendarSecondaryTitle => 'نمایش تاریخ دوم';

  @override
  String get calendarSecondarySubtitle =>
      'نمایش کم‌رنگ تاریخ معادل میلادی یا شمسی کنار تاریخ اصلی در صفحهٔ برنامه';

  @override
  String get plannerViewFlow => 'جریان';

  @override
  String get plannerViewTimeline => 'خط زمان';

  @override
  String get plannerNextUp => 'برنامهٔ بعدی';

  @override
  String get plannerNowLabel => 'الان';

  @override
  String get plannerAllClear => 'همه انجام شد';

  @override
  String get plannerNoTimedItems => 'کار ساعت‌داری برای امروز باقی نمانده';

  @override
  String get plannerLoadFree => 'آزاد';

  @override
  String get plannerLoadLight => 'سبک';

  @override
  String get plannerLoadBalanced => 'متعادل';

  @override
  String get plannerLoadHeavy => 'شلوغ';

  @override
  String plannerHoursFree(String span) {
    return '$span آزاد';
  }

  @override
  String plannerFreeSlot(String span) {
    return '$span وقت آزاد';
  }

  @override
  String get plannerScheduleHere => 'ثبت اینجا';

  @override
  String get plannerAllDayModules => 'بی‌ساعت و ابزارها';

  @override
  String get plannerTomorrowPeek => 'فردا';

  @override
  String get plannerNextDay => 'روز بعد';

  @override
  String get plannerFilteredEmpty => 'رویدادی با این فیلترها پیدا نشد';

  @override
  String get plannerQuietDay => 'روزی آرام و آزاد';

  @override
  String get plannerQuietDayHint =>
      'برای ثبت یادآور، کار تکرارشونده یا یادداشت زمان‌دار، دکمهٔ + را بزنید.';

  @override
  String get plannerModuleDue => 'سررسید ابزار';

  @override
  String get plannerModulesLabel => 'ابزارها';

  @override
  String get plannerModulesRetry =>
      'بارگیری برخی ابزارها ممکن نشد · تلاش دوباره';

  @override
  String get plannerPrivateItem => 'مورد خصوصی';

  @override
  String plannerPrivateCount(int count) {
    return '$count مورد خصوصی';
  }

  @override
  String get plannerOpenModule => 'باز کردن ابزار';

  @override
  String get plannerDueSensitiveNote =>
      'موعدهای مالی، سلامتی و ابزارها از جابه‌جایی عمومی و خودکار مستثنا هستند. برای تغییرشان خود ابزار را باز کنید.';

  @override
  String plannerConflictCount(int count) {
    return '$count تداخل';
  }

  @override
  String get plannerConflictTitle => 'تداخل‌های زمانی';

  @override
  String get plannerConflictSubtitle =>
      'برنامه‌های هم‌پوشان را بررسی کنید. هیچ موردی بدون تأیید شما جابه‌جا نمی‌شود.';

  @override
  String get plannerConflictProtected =>
      'شامل موعد حساس یا ابزار است؛ تغییر آن از داخل خود ابزار انجام می‌شود.';

  @override
  String plannerConflictSuggested(String when) {
    return 'زمان پیشنهادی: $when';
  }

  @override
  String plannerConflictMoveAction(String time) {
    return 'انتقال به $time';
  }

  @override
  String plannerConflictMoved(String when) {
    return 'منتقل شد به $when';
  }

  @override
  String get plannerConflictNoSlot => 'زمان خالی مناسبی در امروز پیدا نشد.';

  @override
  String plannerOverdueCount(int count) {
    return '$count عقب‌افتاده';
  }

  @override
  String get plannerOverdueTitle => 'بررسی عقب‌افتاده‌ها';

  @override
  String get plannerOverdueSubtitle =>
      'انتخاب کنید کدام موارد جلو آورده شوند. موعدهای حساس و ابزارها دست‌نخورده می‌مانند.';

  @override
  String get plannerOverdueMovableHeading => 'قابل جابه‌جایی';

  @override
  String get plannerOverdueProtectedHeading => 'موعدهای محافظت‌شده و ابزارها';

  @override
  String get plannerOverdueMoveSelectedToday => 'انتقال انتخاب‌شده‌ها به امروز';

  @override
  String get plannerOverdueMoveSelectedTomorrow =>
      'انتقال انتخاب‌شده‌ها به فردا';

  @override
  String plannerOverdueMoveConfirm(int count, String target) {
    return '$count مورد به $target منتقل شود؟';
  }

  @override
  String plannerOverdueMoved(int count) {
    return '$count مورد منتقل شد';
  }

  @override
  String get plannerOverdueNone => 'مورد عقب‌افتاده‌ای وجود ندارد.';

  @override
  String get plannerQuickAddTitle => 'برنامهٔ جدید';

  @override
  String get plannerQuickAddHint => 'مثلاً: فردا ساعت ۱۷ تماس با علی';

  @override
  String get plannerQuickAddTypeReminder => 'یادآور';

  @override
  String get plannerQuickAddTypeRecurring => 'تکرارشونده';

  @override
  String get plannerQuickAddTypeScheduled => 'یادداشت زمان‌دار';

  @override
  String get plannerQuickAddSubmit => 'افزودن به برنامه';

  @override
  String get plannerQuickAddSaved => 'به برنامه اضافه شد';

  @override
  String get plannerQuickAddEmpty => 'اول عنوان کوتاهی بنویسید.';

  @override
  String get plannerQuickAddTime => 'ساعت';

  @override
  String get plannerQuickAddDate => 'تاریخ';

  @override
  String get plannerQuickAddRepeatDaily => 'هر روز';

  @override
  String get plannerQuickAddRepeatWeekly => 'هر هفته';

  @override
  String get plannerQuickAddRepeatOnce => 'یک‌بار';

  @override
  String get plannerRescheduleTitle => 'جابه‌جایی برنامه';

  @override
  String get plannerReschedulePlusHour => '۱ ساعت دیگر';

  @override
  String get plannerRescheduleTonight => 'امشب';

  @override
  String get plannerRescheduleTomorrow => 'فردا';

  @override
  String get plannerRescheduleNextWeek => 'هفتهٔ آینده';

  @override
  String get plannerRescheduleFirstFree => 'اولین وقت آزاد';

  @override
  String get plannerReschedulePick => 'انتخاب تاریخ و ساعت';

  @override
  String get plannerRescheduleConfirmTitle => 'تأیید جابه‌جایی';

  @override
  String plannerRescheduleConfirmBody(String title, String from, String to) {
    return '«$title» از $from به $to منتقل شود؟';
  }

  @override
  String get plannerMoveConfirmButton => 'جابه‌جایی';

  @override
  String get plannerKeepButton => 'نگه‌داشتن';

  @override
  String get plannerManageRecurring => 'همهٔ تکرارشونده‌ها';

  @override
  String get plannerManageScheduled => 'یادداشت‌های زمان‌بندی‌شده';

  @override
  String get plannerExpandCalendar => 'باز کردن تقویم ماهانه';

  @override
  String get plannerNextWeekJump => 'هفتهٔ بعد';

  @override
  String get plannerMorning => 'صبح';

  @override
  String get plannerAfternoon => 'ظهر و عصر';

  @override
  String get plannerEvening => 'شب';

  @override
  String plannerProgressLabel(int done, int total) {
    return '$done از $total انجام شده';
  }

  @override
  String plannerDurationMin(int minutes) {
    return '$minutes دقیقه';
  }

  @override
  String get plannerActionDone => 'انجام';

  @override
  String get plannerActionReview => 'بررسی';

  @override
  String get plannerActionMove => 'جابه‌جایی';

  @override
  String get plannerJumpToToday => 'امروز';

  @override
  String get plannerOpenItem => 'باز کردن';

  @override
  String get plannerQuickAddRepeatMonthly => 'هر ماه';

  @override
  String get plannerQuickAddFailed => 'ثبت برنامه انجام نشد. دوباره تلاش کنید.';

  @override
  String plannerOverdueSkipped(int moved, int skipped) {
    return '$moved مورد منتقل شد؛ $skipped مورد باقی ماند (نبود وقت آزاد یا تغییر هم‌زمان)';
  }

  @override
  String get plannerMoveConflictChanged =>
      'این مورد تغییر کرده یا دیگر در دسترس نیست. فهرست تازه شد.';

  @override
  String plannerDoneOpens(String time) {
    return 'ثبت انجام از $time ممکن است';
  }

  @override
  String get plannerRecurringUpdated => 'تعهد به‌روز شد';

  @override
  String get plannerUndoUnavailable =>
      'بازگردانی ممکن نشد؛ این مورد تغییر کرده یا زمان قبلی گذشته است.';

  @override
  String get noteCardCover => 'روکش';

  @override
  String get noteCardCoverRemove => 'حذف روکش';

  @override
  String get noteCardCoverBackground => 'رنگ روکش';

  @override
  String get noteCardCoverText => 'متن روکش (اختیاری)';

  @override
  String get noteCardCoverTextColor => 'رنگ متن';

  @override
  String get noteCardCoverFailed => 'روکش کارت ذخیره نشد. دوباره امتحان کنید.';

  @override
  String get assistantConfirmAppend => 'این بخش به یادداشت اضافه شود؟';

  @override
  String get assistantConfirmCaption => 'شرح این یادداشت ثبت شود؟';

  @override
  String get assistantConfirmClearCaption => 'شرح این یادداشت پاک شود؟';

  @override
  String assistantConfirmEmoji(String emoji) {
    return 'واکنش $emoji روی این یادداشت گذاشته شود؟';
  }

  @override
  String get assistantConfirmClearEmoji => 'واکنش این یادداشت برداشته شود؟';

  @override
  String get assistantConfirmArchive => 'این یادداشت بایگانی شود؟';

  @override
  String assistantConfirmArchiveUntil(String when) {
    return 'این یادداشت تا $when بایگانی شود؟';
  }

  @override
  String get assistantConfirmUnarchive => 'این یادداشت از بایگانی برگردد؟';

  @override
  String assistantConfirmSchedule(String when) {
    return 'این یادداشت برای $when زمان‌بندی شود؟';
  }

  @override
  String assistantConfirmCreateScheduled(String when) {
    return 'یادداشت جدید برای $when زمان‌بندی شود؟';
  }

  @override
  String get assistantConfirmSendNow =>
      'این یادداشت زمان‌بندی‌شده همین الان ارسال شود؟';

  @override
  String get assistantConfirmDiscardScheduled =>
      'این یادداشت زمان‌بندی‌شده به زباله‌دان برود؟';

  @override
  String get assistantScheduleSideEffectNote =>
      'با زمان‌بندی، سنجاق و یادآور این یادداشت برداشته می‌شود.';

  @override
  String assistantConfirmFolder(String folder) {
    return 'این یادداشت به پوشهٔ «$folder» منتقل شود؟';
  }

  @override
  String assistantConfirmCreateFolder(String folder) {
    return 'پوشهٔ «$folder» ساخته شود و این یادداشت در آن قرار بگیرد؟';
  }

  @override
  String get assistantConfirmUnfolder => 'این یادداشت از پوشه‌اش خارج شود؟';

  @override
  String assistantConfirmRenameFolder(String from, String to) {
    return 'نام پوشهٔ «$from» به «$to» تغییر کند؟';
  }

  @override
  String assistantConfirmPinFolder(String folder) {
    return 'پوشهٔ «$folder» سنجاق شود؟';
  }

  @override
  String assistantConfirmUnpinFolder(String folder) {
    return 'سنجاق پوشهٔ «$folder» برداشته شود؟';
  }

  @override
  String assistantConfirmDeleteFolderKeep(String folder, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'پوشهٔ «$folder» حذف شود و $countString یادداشت آن در خانه بمانند؟',
      zero: 'پوشهٔ خالی «$folder» حذف شود؟',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmDeleteFolderTrash(String folder, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'پوشهٔ «$folder» حذف شود و $countString یادداشت آن به زباله‌دان بروند؟',
      zero: 'پوشهٔ خالی «$folder» حذف شود؟',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmThreadRemove(String name) {
    return 'این یادداشت‌ها از رشتهٔ «$name» برداشته شوند؟';
  }

  @override
  String assistantConfirmThreadRename(String from, String to) {
    return 'نام رشتهٔ «$from» به «$to» تغییر کند؟';
  }

  @override
  String assistantConfirmThreadDelete(String name) {
    return 'رشتهٔ «$name» حذف شود؟ یادداشت‌ها می‌مانند.';
  }

  @override
  String assistantConfirmDeleteTag(String tag, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'برچسب #$tag از روی $countString یادداشت حذف شود؟',
      zero: 'برچسب بی‌استفادهٔ #$tag حذف شود؟',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmMergeTag(String from, String into, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'برچسب #$from ($countString یادداشت) در #$into ادغام شود؟',
      zero: 'برچسب خالی #$from در #$into ادغام شود؟',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmCommitmentSkip(String name) {
    return 'نوبت بعدی «$name» رد شود؟';
  }

  @override
  String assistantConfirmCommitmentSnooze(String name, String when) {
    return '«$name» تا $when به تعویق بیفتد؟';
  }

  @override
  String assistantConfirmCommitmentPause(String name) {
    return 'مورد تکرارشوندهٔ «$name» متوقف شود؟';
  }

  @override
  String assistantConfirmCommitmentResume(String name) {
    return 'مورد تکرارشوندهٔ «$name» دوباره فعال شود؟';
  }

  @override
  String assistantConfirmSearchFolder(String folder) {
    return 'برای این پاسخ، یادداشت‌های پوشهٔ «$folder» خوانده شوند؟';
  }

  @override
  String get assistantConfirmFolders =>
      'برای این پاسخ، فهرست پوشه‌های خانه خوانده شود؟';

  @override
  String get assistantConfirmArchived =>
      'برای این پاسخ، یادداشت‌های بایگانی‌شده خوانده شوند؟';

  @override
  String get assistantConfirmScheduled =>
      'برای این پاسخ، یادداشت‌های زمان‌بندی‌شده خوانده شوند؟';

  @override
  String get assistantActionCardDismissLine => 'حذف این کار';

  @override
  String assistantCreateWithFolder(String folder) {
    return 'در پوشهٔ «$folder»';
  }

  @override
  String get assistantReminderClearsHint => 'پس از انجام حذف می‌شود';

  @override
  String get assistantArchivedReadOnly =>
      'یادداشت‌های بایگانی‌شده فقط خواندنی هستند. ابتدا آن را از بایگانی برگردانید.';

  @override
  String get assistantPinLimitReached =>
      'حداکثر ۵ یادداشت را می‌توانید سنجاق کنید. ابتدا یکی را باز کنید.';

  @override
  String get assistantCommitmentPaused =>
      'این مورد تکرارشونده متوقف است. پیش از ثبت انجام، آن را فعال کنید.';

  @override
  String assistantCommitmentNotYet(String when) {
    return 'ثبت انجام این مورد تکرارشونده از $when ممکن است.';
  }

  @override
  String get assistantSettingValueRefused =>
      'این مقدار برای تنظیم پشتیبانی نمی‌شود.';

  @override
  String get assistantEmptyNoteRefused =>
      'متنی برای ذخیره در این کار وجود ندارد.';

  @override
  String get assistantScheduleNotAllowed =>
      'فقط یادداشت‌های متنی بدون پیوست را می‌توان زمان‌بندی کرد.';

  @override
  String get assistantCaptionOnlyMedia =>
      'شرح فقط برای یادداشت‌های پیوند، عکس، صدا و فایل قابل تنظیم است.';

  @override
  String get assistantActionUndone => 'برگردانده شد.';

  @override
  String get assistantUndoUnavailable => 'برگرداندن این کار ممکن نبود.';

  @override
  String get assistantLookupFolders => 'بررسی پوشه‌ها';

  @override
  String get assistantLookupArchived => 'بررسی بایگانی';

  @override
  String get assistantLookupScheduled => 'بررسی زمان‌بندی‌شده‌ها';

  @override
  String assistantLookupFolder(String folder) {
    return 'خواندن پوشهٔ «$folder»';
  }

  @override
  String get assistantSettingSolarCalendar => 'تقویم شمسی';

  @override
  String get assistantSettingSecondaryCalendar => 'تقویم دوم';

  @override
  String get assistantSettingShowToolDates => 'موعد ابزارها در خانه';

  @override
  String get assistantSettingShowTips => 'نکته‌ها در خانه';

  @override
  String get assistantSettingTimelineGrid => 'نمای شبکه‌ای';

  @override
  String get assistantSettingTimelineArrange => 'چیدمان خانه';

  @override
  String get assistantSettingCardDensity => 'فشردگی کارت‌ها';

  @override
  String get assistantSettingDailyNudgeMemories => 'خاطره‌ها در یادآوری روزانه';

  @override
  String get assistantSettingEnterSubmitsCapture => 'ثبت با Enter';

  @override
  String get assistantSettingEditPhotoBeforeCapture =>
      'ویرایش عکس پیش از ذخیره';

  @override
  String get assistantSettingThreadSuggestions => 'پیشنهاد رشته';

  @override
  String get assistantSettingBriefStyle => 'سبک مرور';

  @override
  String get assistantSettingBriefLength => 'طول مرور';

  @override
  String get assistantSettingResponseStyle => 'سبک پاسخ‌گویی';

  @override
  String get assistantSettingAnswerLength => 'طول پاسخ';

  @override
  String get assistantSettingCreativity => 'خلاقیت';

  @override
  String get assistantSettingNotesOnly => 'محدود به یادداشت‌ها';

  @override
  String get assistantSettingArrangeTime => 'بر اساس زمان';

  @override
  String get assistantSettingArrangeType => 'بر اساس نوع';

  @override
  String get assistantSettingArrangeTag => 'بر اساس برچسب';

  @override
  String get assistantSettingDensityCompact => 'فشرده';

  @override
  String get assistantSettingDensityStandard => 'معمولی';

  @override
  String get assistantSettingDensityReadable => 'خوانا';

  @override
  String get assistantSettingBriefAssistant => 'دستیار';

  @override
  String get assistantSettingBriefBlended => 'ترکیبی';

  @override
  String get assistantSettingBriefReport => 'گزارش';

  @override
  String get assistantSettingBriefPlanner => 'برنامه‌ریز';

  @override
  String get assistantSettingBriefShort => 'کوتاه';

  @override
  String get assistantSettingBriefMedium => 'متوسط';

  @override
  String get assistantSettingBriefLong => 'بلند';

  @override
  String get assistantNewChat => 'گفت‌وگوی جدید';

  @override
  String get assistantSaveAsNote => 'ذخیره به‌عنوان یادداشت';

  @override
  String get assistantSavedAsNote => 'به‌عنوان یادداشت ذخیره شد.';

  @override
  String get assistantRegenerate => 'تولید دوباره';

  @override
  String get assistantSearchHistoryHint => 'جست‌وجو در گفت‌وگوها…';

  @override
  String get assistantContextNoneNote =>
      'یادداشت‌های اخیر خودکار فرستاده نمی‌شوند، اما یادداشت‌های مرتبط با پرسش شما ممکن است جست‌وجو شوند.';

  @override
  String get assistantMemoryShortcut => 'حافظه';

  @override
  String get assistantMemoryShortcutSubtitle =>
      'مدیریت معرفی کوتاه و اختیاری شما';

  @override
  String get assistantPermissionsGroup => 'دسترسی‌ها';

  @override
  String get assistantPermissionsReadTitle => 'کارهایی که خودکار انجام می‌شود';

  @override
  String get assistantPermissionsReadSubtitle =>
      'جست‌وجوی یادداشت‌ها و خواندن برچسب‌ها، پوشه‌ها یا رشته‌ها وقتی در پرسش شما خواسته شوند.';

  @override
  String get assistantPermissionsWriteTitle =>
      'کارهایی که منتظر تأیید شما می‌ماند';

  @override
  String get assistantPermissionsWriteSubtitle =>
      'خواندن بایگانی، یادداشت‌های زمان‌بندی‌شده، تکرارشونده‌ها یا زباله‌دان و همهٔ ساخت، ویرایش، شرح، واکنش، جابه‌جایی، بایگانی، زمان‌بندی، حذف و تغییر تنظیمات. کارهای برگشت‌پذیر دکمهٔ برگرداندن دارند.';

  @override
  String get assistantPromptChecklistNext => 'چه کارهایی اینجا مانده؟';

  @override
  String get assistantPromptChecklistSummarize =>
      'موارد انجام‌نشده را دسته‌بندی کن';

  @override
  String get assistantPromptNoteSummarize => 'این یادداشت را کوتاه خلاصه کن';

  @override
  String get assistantPromptNoteTasks => 'کارهای عملی این یادداشت را فهرست کن';

  @override
  String get assistantPromptScopeSummarize => 'این یادداشت‌ها را خلاصه کن';

  @override
  String get assistantPromptScopeCommon => 'موضوع‌های مشترک این‌ها چیست؟';

  @override
  String get assistantProviderOnDevice => 'روی دستگاه';

  @override
  String get assistantToChecklistTextOnly =>
      'فقط یادداشت‌های متنی ساده را می‌توان به فهرست تبدیل کرد.';

  @override
  String get assistantMergeIncompatibleType =>
      'فقط یادداشت‌های متنی ساده (یا چند فهرست با هم) را می‌توان بدون از دست رفتن پیوند یا رسانه ادغام کرد.';

  @override
  String get assistantMergeConflictingReminders =>
      'این یادداشت‌ها یادآورهای فعال متفاوتی دارند. پیش از ادغام آن‌ها را هماهنگ یا پاک کنید.';

  @override
  String get assistantCheckingImpact => 'در حال بررسی موارد تحت تأثیر…';

  @override
  String get assistantImpactLoadFailed =>
      'بررسی موارد تحت تأثیر ممکن نشد. لغو کنید یا دوباره تلاش کنید.';

  @override
  String get assistantImpactChanged =>
      'تعداد موارد تحت تأثیر پیش از تأیید تغییر کرد. دوباره بخواهید تا مقدار جدید بررسی شود.';

  @override
  String get assistantTargetMissing =>
      'این پوشه یا برچسب دیگر در دسترس نیست یا مبهم است.';

  @override
  String assistantUndoPartial(int undone, int total) {
    final intl.NumberFormat undoneNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String undoneString = undoneNumberFormat.format(undone);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$undoneString از $totalString تغییر برگردانده شد. برخی موارد پس از آن تغییر کرده‌اند.';
  }

  @override
  String get briefHabitsTitle => 'استفاده از عادت‌ها در مرور';

  @override
  String get briefHabitsSubtitle =>
      'هدف، پیشرفت و آمار کوتاه عادت‌های مرتبط استفاده می‌شود؛ توضیحات شخصی و تاریخچهٔ کامل ارسال نمی‌شود. یادآور هر عادت مستقل است.';

  @override
  String get briefUnlimitedTitle => 'بدون سقف توکن';

  @override
  String get briefUnlimitedSubtitle =>
      'برای مدل‌هایی که پیش از پاسخ فکر می‌کنند و با سقف معمول پاسخ خالی برمی‌گردانند. مرور در طول روز بارها تازه می‌شود، پس مصرف توکن ممکن است بسیار بالا برود.';

  @override
  String get briefUnlimitedDialogTitle => 'سقف توکن برداشته شود؟';

  @override
  String get briefUnlimitedDialogBody =>
      'از این پس هر بار تازه‌شدن مرور و خوشامدگویی می‌تواند تا سقف مجاز مدل شما توکن مصرف کند. این دو چند بار در روز تازه می‌شوند، پس با سرویس پولی هزینه ممکن است سریع بالا برود. فقط وقتی روشنش کنید که مدلتان با سقف معمول مرور خالی برمی‌گرداند.';

  @override
  String get briefUnlimitedDialogConfirm => 'برداشتن سقف';

  @override
  String get briefLengthShortAbout =>
      'اولویت‌بندی فوری: حداکثر ۲ خط کوتاه، افق ۳ روزه، کمترین مصرف توکن.';

  @override
  String get briefLengthMediumAbout =>
      'نمای متعادل: حداکثر ۴ خط، افق ۷ روزه، موضوع‌های فعال و یک نکتهٔ کاربردی.';

  @override
  String get briefLengthLongAbout =>
      'مرور جامع و عمیق: حداکثر ۸ خط دقیق، افق ۱۴ روزه، دسته‌بندی موضوعی، ارتباط‌ها و قدم بعدی.';

  @override
  String get nudgePreviewTitle => 'پیش‌نمایش یادآوری امروز';

  @override
  String get nudgePreviewSubtitle =>
      'ببینید همین حالا روی این دستگاه چه پیامی آماده است';

  @override
  String get nudgePreviewHeading => 'یادآوری روزانهٔ امروز';

  @override
  String get nudgePreviewQuiet =>
      'امروز آرام است؛ موردی در انتظار نیست و خاطره‌ای هم مطابق نشد، بنابراین اعلانی ارسال نمی‌شود.';

  @override
  String get nudgePreviewLockNote =>
      'قفل برنامه روشن است؛ بنابراین جزئیات شخصی در اعلان روی صفحهٔ قفل پنهان می‌مانند.';

  @override
  String nudgePreviewScheduledAt(String time) {
    return 'زمان‌بندی روزانه ساعت $time · پیش‌نمایش محلی (بدون درخواست هوش مصنوعی)';
  }
}
