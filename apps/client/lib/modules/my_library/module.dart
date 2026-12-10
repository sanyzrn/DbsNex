import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'my_library_home.dart';
import 'progress.dart';
import 'templates.dart';

class MyLibraryModule extends NotebookShelfModule {
  const MyLibraryModule();

  @override
  String get id => 'my_library';

  @override
  IconData get icon => Icons.menu_book_outlined;

  @override
  NexHue get hue => NexHue.slate;

  @override
  NexModuleStrings get strings => _strings;

  @override
  List<NotebookTemplate> get templates => myLibraryTemplates;

  /// The library's own front page — the books being read, the shelf, the
  /// excerpts — with every record still the shared notebook's to list, edit
  /// and archive; the home only reads, and its doors open the notebook.
  @override
  Widget screen(NexModuleStore store) =>
      MyLibraryHome(module: this, store: store);

  /// The tile's two lines (2.8.5): the book being read first, and the
  /// year's quiet numbers behind it — read through the same readings the
  /// home states, so the tile can never disagree with the screen it opens.
  @override
  Future<ModuleGlance> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final records = await store.list('page');
    final year = myLibraryYear(records, now);
    final persian = l10n.localeName.startsWith('fa');
    if (year.reading > 0) {
      return ModuleGlance(
        headline: _strings.text(l10n, 'glanceReading', {'count': year.reading}),
        facts: [
          if (year.finished > 0)
            ModuleGlanceFact(
              _strings.text(l10n, 'shelfRead'),
              nexDigits('${year.finished}', persian: persian),
            ),
          if (year.quotes > 0)
            ModuleGlanceFact(
              _strings.text(l10n, 'statQuotes'),
              nexDigits('${year.quotes}', persian: persian),
            ),
        ],
      );
    }
    if (year.finished > 0) {
      return ModuleGlance(
        headline: _strings.text(l10n, 'glanceFinishedYear', {
          'count': year.finished,
        }),
        detail: year.wishlist > 0
            ? _strings.text(l10n, 'wishlistNudge', {'count': year.wishlist})
            : null,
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
    'title': 'My Library',
    'tagline': 'Books, reading states and quotes',
    'about':
        'Track books you own or want to read and keep page-numbered notes.',
    'point1': 'Reading list',
    'point2': 'Reading notes',
    'pageCount': '{count} pages',
    'count': '{count}',
    'shelfHeadline': '{count} on the shelf',
    'loadError': 'Could not load the books.',
    'retry': 'Retry',
    'readingSection': 'Currently reading',
    'readingQuiet':
        'Nothing is being read right now — the shelf is one tap away.',
    'libraryEmptyHint':
        'Your shelf is empty — tap “New book” to start tracking what you read.',
    'statFinished': 'Read this year',
    'statPages': 'Pages read',
    'statQuotes': 'Quotes kept',
    'shelfHeading': 'The shelf',
    'shelfReading': 'Reading',
    'shelfToRead': 'To read',
    'shelfWishlist': 'Wishlist',
    'shelfRead': 'Read',
    'openBooks': 'All books',
    'progressLine': '{current}/{total} · {percent}%',
    'startedOn': 'started {date}',
    'updatePage': 'Update page',
    'currentPage': 'Page you are on',
    'pageLess': '1 page back',
    'pageMore': '1 page forward',
    'pageMinusTen': '10 pages back',
    'pagePlusTen': '10 pages forward',
    'pageNumberError': 'Enter a whole number of zero or more.',
    'savePage': 'Save page',
    'saveAndFinish': 'Save and mark read',
    'pageSaved': 'Page saved.',
    'bookMissing': 'This book is no longer on the shelf.',
    'bookArchived': 'This book is archived. Restore it before updating.',
    'finishBook': 'Finished it',
    'finishedBook': '“{title}” moved to the read shelf.',
    'quotesTitle': 'Quotes & highlights',
    'quotesOf': '{count} quotes',
    'quotesEmpty': 'No excerpt is kept yet. Add one from a book’s own page.',
    'quotesQuiet': 'Excerpts you keep on a book appear here.',
    'allQuotes': 'All quotes',
    'fromPage': 'p. {page}',
    'noPage': 'No page noted',
    'copyQuotes': 'Copy',
    'shareQuotes': 'Share',
    'copied': 'Copied.',
    'shareFailed': 'Could not share.',
    'glanceReading': '{count} being read',
    'glanceFinishedYear': '{count} read this year',
    'wishlistNudge': '{count} on the wishlist',
  },
  fa: {
    'title': 'کتابخانهٔ من',
    'tagline': 'کتاب، وضعیت مطالعه و گزیده‌ها',
    'about':
        'کتاب‌های خود و فهرست مطالعه را همراه گزیده‌های صفحه‌دار ثبت کنید.',
    'point1': 'فهرست مطالعه',
    'point2': 'یادداشت مطالعه',
    'pageCount': '{count} برگه',
    'count': '{count}',
    'shelfHeadline': '{count} کتاب روی قفسه',
    'loadError': 'بارگذاری کتاب‌ها انجام نشد.',
    'retry': 'تلاش دوباره',
    'readingSection': 'در حال خواندن',
    'readingQuiet': 'چیزی در حال خواندن نیست — قفسه یک لمس فاصله دارد.',
    'libraryEmptyHint': 'قفسه هنوز خالی است — برای شروع، «کتاب تازه» را بزنید.',
    'statFinished': 'امسال خوانده‌شده',
    'statPages': 'صفحات خوانده‌شده',
    'statQuotes': 'گزیده‌های ذخیره',
    'shelfHeading': 'قفسه',
    'shelfReading': 'در حال خواندن',
    'shelfToRead': 'برای خواندن',
    'shelfWishlist': 'فهرست خرید',
    'shelfRead': 'خوانده‌شده',
    'openBooks': 'همهٔ کتاب‌ها',
    'progressLine': '{current} از {total} · {percent}٪',
    'startedOn': 'شروع {date}',
    'updatePage': 'به‌روزرسانی صفحه',
    'currentPage': 'صفحه‌ای که هستید',
    'pageLess': '۱ صفحه قبل',
    'pageMore': '۱ صفحه بعد',
    'pageMinusTen': '۱۰ صفحه قبل',
    'pagePlusTen': '۱۰ صفحه بعد',
    'pageNumberError': 'صفر یا عدد صحیح مثبت بنویسید.',
    'savePage': 'ذخیرهٔ صفحه',
    'saveAndFinish': 'ذخیره و خوانده‌شده',
    'pageSaved': 'صفحه ذخیره شد.',
    'bookMissing': 'این کتاب دیگر روی قفسه نیست.',
    'bookArchived':
        'این کتاب بایگانی شده است؛ پیش از ویرایش آن را بازگردانی کنید.',
    'finishBook': 'تمامش کردم',
    'finishedBook': '«{title}» به قفسهٔ خوانده‌شده‌ها رفت.',
    'quotesTitle': 'گزیده‌ها و نشانه‌ها',
    'quotesOf': '{count} گزیده',
    'quotesEmpty': 'هنوز گزیده‌ای نگه نشده است. از برگهٔ خودِ کتاب بیفزایید.',
    'quotesQuiet': 'گزیده‌هایی که روی کتاب نگه می‌کنید این‌جا می‌آیند.',
    'allQuotes': 'همهٔ گزیده‌ها',
    'fromPage': 'ص. {page}',
    'noPage': 'صفحه‌ای ثبت نشده',
    'copyQuotes': 'رونوشت',
    'shareQuotes': 'هم‌رسانی',
    'copied': 'رونوشت شد.',
    'shareFailed': 'هم‌رسانی انجام نشد.',
    'glanceReading': '{count} کتاب در حال خواندن',
    'glanceFinishedYear': '{count} کتاب امسال خوانده شد',
    'wishlistNudge': '{count} در فهرست خرید',
  },
);

ModuleSummary? summarize(ModuleRecord record) =>
    summarizeNotebook(record, myLibraryTemplates);
