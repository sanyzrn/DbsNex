import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'journal_model.dart';
import 'journals_home.dart';
import 'templates.dart';

class PersonalJournalsModule extends NotebookShelfModule {
  const PersonalJournalsModule();

  @override
  String get id => 'personal_journals';

  @override
  IconData get icon => Icons.auto_stories_outlined;

  @override
  NexHue get hue => NexHue.violet;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => personalJournalsTemplates;

  /// The journals' own front page — the notebooks first, and around them
  /// the month as it was felt, the streak, the tags and the day's question
  /// — with every page still the shared notebook's to list, edit and
  /// archive; the home only gathers, and its doors open the notebooks.
  @override
  Widget screen(NexModuleStore store) =>
      JournalsHome(module: this, store: store);

  /// The tile's two lines (2.8.5): the streak the days keep first, and the
  /// month behind it — read through the same readings the home states, so
  /// the tile can never disagree with the screen it opens.
  @override
  Future<ModuleGlance> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final records = await store.list('page');
    final templates = await effectiveTemplates(store);
    final streak = journalStreak(records, templates, now);
    final month = NexModuleMonth.of(now, solar: store.solarCalendar);
    final review = journalReview(
      records,
      templates,
      month.first,
      month.dayAt(month.days),
    );
    final persian = l10n.localeName.startsWith('fa');
    if (streak > 0 || review.entries > 0) {
      return ModuleGlance(
        headline: streak > 0
            ? _strings.text(l10n, 'streakHeadline', {'n': streak})
            : _strings.text(l10n, 'monthHeadline', {'n': review.entries}),
        detail: streak > 0 && review.entries > 0
            ? _strings.text(l10n, 'monthHeadline', {'n': review.entries})
            : null,
        facts: [
          if (streak > 0)
            ModuleGlanceFact(
              _strings.text(l10n, 'streakStat'),
              nexDigits('$streak', persian: persian),
            ),
          if (review.entries > 0)
            ModuleGlanceFact(
              _strings.text(l10n, 'monthStat'),
              nexDigits('${review.entries}', persian: persian),
            ),
        ],
      );
    }
    final count = records
        .where((record) => record.body['archived'] != true)
        .length;
    return ModuleGlance(
      headline: _strings.text(l10n, 'pageCount', {'count': count}),
    );
  }
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Personal journals',
    'tagline': 'Small reflections and memories',
    'about': 'Write your own memories and reflections in private pages on this device.',
    'point1': 'Memories',
    'point2': 'Morning and evening',
    'pageCount': '{count} pages',
    'count': '{count}',
    'pagesCount': '{count} {noun}',
    'loadError': 'Could not load the pages.',
    'retry': 'Retry',
    'streakHeadline': '{n}-day streak',
    'streakStat': 'Streak',
    'monthHeadline': '{n} entries this month',
    'monthEntry': '1 entry in {month}',
    'monthEntries': '{n} entries in {month}',
    'monthStat': 'This month',
    'daysStat': 'Days journaled',
    'moodOf': '{x} of 5',
    'energyOf': '{x} of 5',
    'moodLine': 'mood {n} of 5',
    'latestLine': 'latest {date}',
    'moodHeading': 'Mood',
    'energyHeading': 'Energy',
    'monthPrev': 'Earlier month',
    'monthNext': 'Later month',
    'moodQuiet': 'No entries in {month}.',
    'tapDayHint': 'Tap a marked day to read it.',
    'daySheetNote': '{n} written this day',
    'dayEchoBlank': '(nothing written)',
    'unknownNotebook': 'My notebook',
    'promptHeading': 'Today’s prompt',
    'writePrompt': 'Write about it',
    'tagsHeading': 'Tags in {month}',
    'tagChip': '{tag} ({count})',
    'reviewTitle': 'Weekly & monthly review',
    'reviewTile': 'Mood trends, tags and highlights',
    'searchTitle': 'Search journals',
    'searchTile': 'Tags and full text',
    'searchHint': 'Search all journals',
    'searchQuiet': 'Write a word, or choose a tag.',
    'searchEmpty': 'Nothing matches.',
    'weekWord': 'Week',
    'monthWord': 'Month',
    'thisWeek': 'This week',
    'lastWeek': 'Last week',
    'weekOf': 'Week of {date}',
    'earlierPeriod': 'Earlier period',
    'laterPeriod': 'Later period',
    'reviewEmpty': 'No entries in this period yet.',
    'reviewEntries': 'Entries',
    'reviewDays': 'Days',
    'reviewMood': 'Mood average',
    'reviewEnergy': 'Energy average',
    'reviewNone': '—',
    'reviewSummary': '{entries} entries · {days} days',
    'reviewTagsLine': 'Tags: {tags}',
    'reviewHighlight': '{date} — {echo}',
    'topTags': 'Frequent tags',
    'highlights': 'Highlights',
    'trendFlat': 'even with last {period}',
    'trendLine': '{direction} {x} vs last {period}',
    'trendUp': 'up',
    'trendDown': 'down',
    'copyReview': 'Copy',
    'shareReview': 'Share',
    'copied': 'Copied.',
    'shareFailed': 'Could not share.',
    'recentEntries': 'Recent entries',
    'allEntriesAction': 'All entries & settings',
  },
  fa: {
    'title': 'دفترهای شخصی',
    'tagline': 'خاطره‌ها و مرورهای کوتاه',
    'about':
        'خاطره‌ها و یادداشت‌های شخصی را در برگه‌های خصوصی همین دستگاه بنویسید.',
    'point1': 'خاطره‌ها',
    'point2': 'صبح و شب',
    'pageCount': '{count} برگه',
    'count': '{count}',
    'pagesCount': '{count} {noun}',
    'loadError': 'بارگذاری برگه‌ها انجام نشد.',
    'retry': 'تلاش دوباره',
    'streakHeadline': '{n} روز پیوسته',
    'streakStat': 'روزهای پیوسته',
    'monthHeadline': '{n} نوشته این ماه',
    'monthEntry': 'یک نوشته در {month}',
    'monthEntries': '{n} نوشته در {month}',
    'monthStat': 'این ماه',
    'daysStat': 'روزهای نوشته‌شده',
    'moodOf': '{x} از ۵',
    'energyOf': '{x} از ۵',
    'moodLine': 'حال {n} از ۵',
    'latestLine': 'تازه‌ترین {date}',
    'moodHeading': 'حال و هوا',
    'energyHeading': 'انرژی',
    'monthPrev': 'ماه پیش',
    'monthNext': 'ماه بعد',
    'moodQuiet': 'برای {month} هنوز نوشته‌ای ثبت نشده است.',
    'tapDayHint': 'روزِ نشانه‌دار را بزنید تا بخوانید.',
    'daySheetNote': '{n} نوشته در این روز',
    'dayEchoBlank': '(چیزی نوشته نشده)',
    'unknownNotebook': 'دفتر خودم',
    'promptHeading': 'پرسش امروز',
    'writePrompt': 'درباره‌اش بنویس',
    'tagsHeading': 'برچسب‌های {month}',
    'tagChip': '{tag} ({count})',
    'reviewTitle': 'مرور هفتگی و ماهانه',
    'reviewTile': 'روند حال، برچسب‌ها و برگزیده‌ها',
    'searchTitle': 'جست‌وجوی دفترها',
    'searchTile': 'برچسب‌ها و متن کامل',
    'searchHint': 'جست‌وجو در همهٔ دفترها',
    'searchQuiet': 'واژه‌ای بنویسید یا برچسبی را بزنید.',
    'searchEmpty': 'چیزی مطابق نیست.',
    'weekWord': 'هفته',
    'monthWord': 'ماه',
    'thisWeek': 'این هفته',
    'lastWeek': 'هفتهٔ پیش',
    'weekOf': 'هفتهٔ {date}',
    'earlierPeriod': 'بازهٔ قبلی',
    'laterPeriod': 'بازهٔ بعد',
    'reviewEmpty': 'در این بازه هنوز نوشته‌ای نیست.',
    'reviewEntries': 'نوشته',
    'reviewDays': 'روز',
    'reviewMood': 'میانگین حال',
    'reviewEnergy': 'میانگین انرژی',
    'reviewNone': '—',
    'reviewSummary': '{entries} نوشته · {days} روز',
    'reviewTagsLine': 'برچسب‌ها: {tags}',
    'reviewHighlight': '{date} — {echo}',
    'topTags': 'برچسب‌های پرتکرار',
    'highlights': 'برگزیده‌ها',
    'trendFlat': 'مثل {period} قبل',
    'trendLine': '{direction} {x} نسبت به {period} قبل',
    'trendUp': 'بالا',
    'trendDown': 'پایین',
    'copyReview': 'رونوشت',
    'shareReview': 'هم‌رسانی',
    'copied': 'رونوشت شد.',
    'shareFailed': 'هم‌رسانی انجام نشد.',
    'recentEntries': 'نوشته‌های اخیر',
    'allEntriesAction': 'همهٔ برگه‌ها و تنظیمات',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, personalJournalsTemplates);
