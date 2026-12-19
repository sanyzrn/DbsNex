/// نیمهٔ فارسی واژه‌های «واژه به واژه». نیمهٔ انگلیسی کنارش در
/// `words_strings_en.dart` است؛ `words_strings.dart` هر دو را کنار هم
/// نگه می‌دارد و آزمونِ کیتِ ماژول دو سمت را با کلیدهای یکسان نگه
/// می‌دارد.
library;

const Map<String, String> wordsStringsFa = {
  'repairDueAction': 'انتخاب امروز برای تاریخ مرور',
  'repairDueBody': 'تاریخ مرور نامشخص را امروز قرار دهیم؟ سابقه، توقف مرور و متن در حال ویرایش حفظ می‌شوند.',

  'reviewSettings': 'تنظیمات مرور',

  'discardDraft': 'کنار گذاشتن پیش\u200cنویس',

  'draftLoadError': 'پیش\u200cنویس خوانده نشد؛ پیش از ویرایش دوباره تلاش کنید.',

  'batchFormat': 'هر واژه در یک خط. برای معنا، واژه و معنایش را با یک تب، یک خط تیره، یک دو نقطه یا «=» جدا کنید. پیش از افزودن پیش‌نمایش را ببینید؛ واژه‌های تکراری یا قبلاً ذخیره‌شده در این زبان رد می‌شوند.',
  'batchTextLabel': 'واژه\u200cهای تازه',
  'batchPreviewAll': 'پیش\u200cنمایش فهرست',

  'saveError': 'پیش\u200cنویس ذخیره نشد. تغییرهایتان همین\u200cجا مانده؛ دوباره تلاش کنید.',
  'loadError': 'واژه\u200cهایتان بارگذاری نشدند؛ دوباره تلاش کنید.',
  'retry': 'تلاش دوباره',
  'draftHint': 'برگشت، پیش\u200cنویس را نگه می\u200cدارد؛ انصراف آن را کنار می\u200cگذارد.',
  'scheduleUnknown': 'تاریخ مرور ثبت نشده است',
  'whenUnknown': 'تاریخ نامشخص',
  'sessionCap': 'اندازهٔ هر جلسه',
  'sessionCapOff': 'همهٔ کارت\u200cهای منتظر',
  'sessionCount': '{count} کارت در هر جلسه',
  'filterLearned': 'آموخته\u200cشده',
  'tagsAll': 'نمایش همهٔ {count} برچسب',
  'tagsLess': 'نمایش برچسب\u200cهای کمتر',
  'clearFilters': 'پاک کردن فیلترها',
  'noMatches': 'واژه‌ای با این فیلترها پیدا نشد.',
  'hiddenByFilters':
      '{count} واژه پیدا شد، ولی فیلتر فعلی آن را پنهان کرده است.',
  'showHiddenResults': 'نمایش نتیجه‌ها',
  'draftConflictTitle': 'یک پیش‌نویس ذخیره‌نشده هست',
  'draftConflictBody': 'در حال افزودن «{draft}» بودید. همان پیش‌نویس را ادامه می‌دهید یا «{word}» را شروع می‌کنید؟ جست‌وجوی شما دست‌نخورده می‌ماند.',
  'draftConflictResume': 'ادامهٔ «{draft}»',
  'draftConflictStart': 'شروع «{word}»',
  'addSearchedWord': 'افزودن «{word}» به‌عنوان واژهٔ تازه',
  'searchResultsCount': '{count} واژه',
  'meaningNeeded': 'پیش از پاسخ\u200cدادن، معنای این کارت را با حرف\u200cهای خودتان بنویسید.',
  'editMeaning': 'نوشتن معنا',
  'skipForNow': 'فعلاً رد کن',
  'reviewChanged': 'این کارت تغییر کرده است؛ مرور به\u200cروز شد.',
  'batchLimit': 'در هر نوبت حداکثر ۲۰۰ واژه اضافه کنید؛ متن چسبانده\u200cشده نگه داشته می\u200cشود.',
  'batchPartial': '{added} واژه اضافه شد. ذخیرهٔ {remaining} مورد تأیید نشد؛ فهرست باقی\u200cمانده برای تلاش دوباره نگه داشته شده است.',

  'title': 'واژه به واژه',
  'tagline': 'واژه‌هایی که می‌بینید را نگه دارید؛ مرور کنید تا بمانند',
  'about':
      'جعبهٔ واژه‌ای آرام و بی‌اینترنت. واژه‌ها و عبارت‌ها را با معنای '
      'خودتان ثبت کنید و هر بار چندتایی را با برنامه‌ای ساده و روراست مرور '
      'کنید — بی‌حساب، بی‌ابر، بدون هوش مصنوعی.',
  'point1': 'واژه‌های خودتان',
  'point2': 'مرورِ فاصله‌دار، روی همین گوشی',
  'point3': 'بی‌حساب، بی‌ابر',

  // -------------------------------------------------------------- home
  'stageNew': '{count} تازه',
  'stageLearning': '{count} در حال یادگیری',
  'stageHolding': '{count} جاافتاده',
  'stageLearned': '{count} آموخته',
  'remindLabel': 'یادآوری مرور',
  'remindHint': 'روزی یک بار، فقط وقتی واژه‌ای منتظر است',
  'remindAt': 'ساعت {time}',
  'remindBody': '{count} واژه منتظر شماست. چند دقیقه کافی است.',
  'remindFailed': 'یادآوری تنظیم نشد. مجوز اعلان را بررسی کنید.',
  'collection': 'واژه‌های شما',
  'heroWaiting': '{count} مرور در انتظار',
  'heroDone': 'همه مرور شد',
  'emptyWords':
      'هنوز واژه‌ای نیست. اولی را اضافه کنید — یک واژه، یک عبارت، هرچه '
      'می‌خوانید.',
  'addWord': 'افزودن واژه',
  'searchHint': 'جست‌وجوی واژه، معنی، یادداشت',
  'filterAll': 'همه',
  'filterNew': 'تازه',
  'filterDue': 'سررسید',
  'filterPaused': 'متوقف',
  'dueNowCount': '{count} واژه سررسید',
  'newTodayCount': '{count} تازه امروز',
  'startReview': 'شروع مرور',
  'startReviewDeck': 'مرور این دسته',
  'nothingToReview':
      'الان چیزی برای مرور نیست. واژه‌ها در روزِ خودشان برمی‌گردند.',
  'dailyCap': 'تازه در روز',
  'dailyPerDay': '{count} در روز',
  'dailyCapOff': 'بی‌سقف',
  'dailyGoal': 'هدف روزانه',
  'goalPerDayCount': '{count} مرور در روز',
  'goalNone': 'بدون هدف',
  'reverseTip': 'اول معنی را بپرس',
  'reverseOnTip': 'برگشت به واژه‌اول',
  'reverseHint': 'اول معنی: معنی را می‌بینید و واژه را به یاد می‌آورید.',
  'copyListTip': 'کپی این فهرست',
  'listCopiedOne': '۱ واژه کپی شد',
  'listCopiedMany': '{count} واژه کپی شد',
  'batchEntryTip': 'چسباندن فهرست',
  'learnedMark': 'آموخته',

  // -------------------------------------------------------- due words
  'dueToday': 'امروز',
  'dueTomorrow': 'فردا',
  'dueInDays': '{count} روز دیگر',
  'dueOverdueOne': 'یک روز از سررسید گذشته',
  'dueOverdue': '{count} روز از سررسید گذشته',
  'statusNew': 'تازه',
  'whenToday': 'امروز',
  'whenYesterday': 'دیروز',
  'whenDaysAgo': '{count} روز پیش',
  'whenDate': 'در {date}',

  // -------------------------------------------------------- the card
  'wordLabel': 'واژه یا عبارت',
  'languageLabel': 'زبان',
  'languageHint': 'هر برچسبی که دوست دارید — «English»، «فارسی»، «فرانسه»…',
  'meaningLabel': 'معنی',
  'meaningHint': 'با واژه‌های خودتان. چند معنا؟ هرکدام در یک خط.',
  'exampleLabel': 'مثال',
  'exampleHint': 'جمله‌ای که این واژه را در آن دیدید.',
  'detailsLabel': 'بیشتر دربارهٔ این واژه',
  'noteLabel': 'یادداشت',
  'tagLabel': 'برچسب یا منبع',
  'saveFailed': 'ذخیره نشد. دوباره تلاش کنید.',
  'wordRequired': 'خودِ واژه لازم است.',
  'duplicateTitle': 'در واژه‌های شما هست',
  'duplicateBody':
      '«{word}» در {language} ذخیره شده است. به‌عنوان کارت دومی اضافه شود؟',
  'duplicateAdd': 'به‌هرحال اضافه کن',
  'deleteTitle': 'این واژه حذف شود؟',
  'deleteBody':
      'کارت و کل تاریخ مرورش می‌رود. «بازگردانی» چند ثانیه در دسترس می‌ماند.',
  'wordDeleted': 'واژه حذف شد',
  'wordRestored': 'واژه بازگردانده شد',
  'pausedLabel': 'متوقف',
  'pausedHint':
      'کارتِ متوقف برنامه‌ریزی نمی‌شود و هرگز سررسید حساب نمی‌آید. هر وقت '
      'خواستید روشن کنید؛ جای خودش را نگه می‌دارد.',
  'progressLabel': 'پیشرفت مرور',
  'statsLine': '{reps} مرور · {lapses} لغزش · پله {step}',
  'nextDue': 'مرور بعدی',
  'neverReviewed': 'هنوز مرور نشده',
  'createdLine': 'افزوده {when}',

  // ------------------------------------------------------- the review
  'reviewTitle': 'مرور',
  'tapToReveal': 'برای دیدن پاسخ، کارت را لمس کنید',
  'revealedSemantics': 'پاسخ نمایان شد',
  'again': 'دوباره',
  'hard': 'سخت',
  'good': 'خوب',
  'easy': 'آسان',
  'progressOf': '{n} از {total}',
  'sessionDone': 'جلسه همین بود — {count} کارت مرور شد.',
  'sessionDoneOne': 'جلسه همین بود — یک کارت مرور شد.',
  'sessionDoneCalm': 'فردا بیایید؛ چندتایی منتظر خواهند بود.',
  'sessionDoneNone': 'این بار کارتی مرور نشد.',
  'sessionDoneLeftOut': '{count} برای بعد ماند',
  'reviewDeck': 'مرور · {name}',
  'scheduleHow': 'برنامه‌ریزی چگونه کار می‌کند',
  'scheduleHowBody':
      'نردبانِ ثابت: ۱ و ۳ و ۷ و ۱۴ و ۳۰ و ۶۰ روز. «دوباره» از یک روز شروع '
      'می‌کند و یک لغزش می‌شمارد؛ «سخت» همان فاصله را تکرار می‌کند؛ «خوب» یک '
      'پله بالا می‌رود؛ «آسان» دو پله. همه‌چیز روی همین گوشی و با روزهای '
      'تقویم حساب می‌شود — بی‌حساب، بی‌همگام‌سازی، بی‌هوشمندیِ پنهان.',

  // --------------------------------------------------------- the batch
  'batchTitle': 'فهرست واژه‌ها را بچسبانید',
  'batchPreview': '{count} واژه آمادهٔ افزودن',
  'batchEmpty': 'هنوز چیزی برای افزودن نیست — اول چند خط بچسبانید.',
  'batchAdd': 'افزودن {count} واژه',
  'batchAdded': '{count} واژه افزوده شد',
  'batchSkipped': '{count} مورد تکراری یا قبلاً ذخیره‌شده رد شد',

  // ------------------------------------------------------------- decks
  'deckLabel': 'دسته',
  'deckNone': 'بدون دسته',
  'decksTitle': 'دسته‌ها',
  'newDeck': 'دستهٔ تازه',
  'deckNameLabel': 'نام دسته',
  'deckNameHint': 'یک کتاب، یک دوره، یک سفر…',
  'deckEmpty':
      'هنوز دسته‌ای نیست. دسته، واژه‌های یک کتاب یا دوره یا سفر را کنار هم '
      'نگه می‌دارد و یک واژه می‌تواند بیرون از هر دسته بماند.',
  'deckRename': 'تغییر نام دسته',
  'deckActions': 'کارهای دسته',
  'deckDeleteTitle': 'این دسته برداشته شود؟',
  'deckDeleteBody':
      '«{name}» برداشته می‌شود؛ واژه‌هایش با تاریخ مرور در فهرست شما می‌مانند.',

  // ---------------------------------------------------------- practice
  'practiceMode': 'روش پرسیدن کارت‌ها',
  'modeFlashcard': 'کارت',
  'modeType': 'نوشتن',
  'modeChoose': 'انتخاب',
  'askForMeaning': 'معنایش چیست؟',
  'askForWord': 'این کدام واژه است؟',
  'answerLabel': 'پاسخ شما',
  'checkAnswer': 'بررسی',
  'forgivingHint': 'بزرگی و کوچکی حرف‌ها، فاصله و نیم‌فاصله و شکل عربی یا فارسی ی و ک مهم نیستند؛ یکی از معناها هم کافی است.',
  'answerRight': 'درست بود.',
  'answerWrong': 'این نبود؛ پاسخ درست این است.',
  'answerYouWrote': 'نوشتید: {text}',

  // ---------------------------------------------------------- progress
  'progressTitle': 'پیشرفت',
  'goalToday': '{done} از {goal} امروز',
  'goalMet': '{done} مرور — هدف امروز انجام شد',
  'goalLine': 'امروز: {done} از {goal} مرور',
  'goalOff': 'بدون هدف روزانه',
  'progressLearned': 'واژه‌های آموخته',
  'progressDue': 'سررسید',
  'progressPaused': 'متوقف',
  'progressTotalLine': '{count} واژه نگه‌داشته',
  'progressWeek': 'این هفته',
  'progressWeekEmpty': 'این هفته هنوز مروری نبوده.',
  'progressWeekLine': '{reviews} مرور · {again} دوباره',
  'weekDayTip': '{day}: {count} مرور',
  'glanceGoal': 'هدف امروز',
  'glanceTotal': 'واژه‌های نگه‌داشته',
  'glanceWeek': 'پاسخ‌های این هفته',
  'glanceReviewsToday': '{n} واژه برای مرور',
};
