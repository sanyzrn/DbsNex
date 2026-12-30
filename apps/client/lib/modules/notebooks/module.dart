import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_book.dart';
import 'notebook_catalog.dart';
import 'notebook_projections.dart';
import 'notebooks_home.dart';

/// Unified Notebooks module — the single entry point on the Modules screen.
///
/// Users create as many independent notebooks as they need from the shared
/// 36-template catalogue while each notebook keeps the domain-appropriate
/// experience of its template family and isolated pages, each with its own pages, photos and reminders.
class NotebooksModule extends NexStoredModule {
  const NotebooksModule({required this.catalog});

  final NotebookCatalog catalog;

  @override
  String get id => 'notebooks';

  @override
  IconData get icon => Icons.collections_bookmark_outlined;

  @override
  NexHue get hue => NexHue.violet;

  @override
  NexModuleStrings get strings => _strings;

  @override
  Widget screen(NexModuleStore store) => NotebooksHome(
    store: store,
    strings: strings,
    icon: icon,
    hue: hue,
    catalog: catalog,
  );

  @override
  Future<ModuleGlance> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final books = await listNotebookBooks(store);
    final persian = l10n.localeName.startsWith('fa');
    if (books.isEmpty) {
      return ModuleGlance(
        headline: _strings.text(l10n, 'bookCount', {
          'count': nexDigits('0', persian: persian),
        }),
      );
    }
    final day = DateTime(now.year, now.month, now.day);
    final overdueFrom = day.subtract(const Duration(days: 90));
    final yesterday = day.subtract(const Duration(days: 1));
    var pagesCount = 0;
    var dueToday = 0;
    var overdue = 0;
    for (final book in books) {
      final entry = catalog.entryFor(book.familyId, book.templateKey);
      if (entry == null) {
        pagesCount += await notebookBookPageCount(store, book);
        continue;
      }
      final bookStore = NotebookBookStore(
        store,
        bookId: book.id,
        familyId: book.familyId,
        bookName: book.name,
      );
      final pages = await bookStore.list('page');
      pagesCount += pages.where((page) => page.body['archived'] != true).length;
      final effective = await notebookEffectiveTemplates([
        entry.template,
      ], bookStore);
      final windowDues = duesBetween(pages, effective, overdueFrom, day);
      for (final due in windowDues) {
        if (due.at.isBefore(day)) {
          if (!due.at.isAfter(yesterday)) overdue++;
        } else if (DateUtils.isSameDay(due.at, day)) {
          dueToday++;
        }
      }
    }
    final detail = switch ((overdue > 0, dueToday > 0)) {
      (true, true) => _strings.text(l10n, 'glanceOverdueAndToday', {
        'overdue': nexDigits('$overdue', persian: persian),
        'today': nexDigits('$dueToday', persian: persian),
      }),
      (true, false) => _strings.text(l10n, 'glanceOverdue', {
        'count': nexDigits('$overdue', persian: persian),
      }),
      (false, true) => _strings.text(l10n, 'todayDueChip', {
        'count': nexDigits('$dueToday', persian: persian),
      }),
      (false, false) => _strings.text(l10n, 'totalPagesCaption', {
        'count': nexDigits('$pagesCount', persian: persian),
      }),
    };
    return ModuleGlance(
      headline: _strings.text(l10n, 'bookCount', {
        'count': nexDigits('${books.length}', persian: persian),
      }),
      detail: detail,
      facts: [
        ModuleGlanceFact(
          _strings.text(l10n, 'glanceBooksLabel'),
          nexDigits('${books.length}', persian: persian),
        ),
        ModuleGlanceFact(
          _strings.text(l10n, 'glancePagesLabel'),
          nexDigits('$pagesCount', persian: persian),
        ),
        if (dueToday > 0)
          ModuleGlanceFact(
            _strings.text(l10n, 'glanceTodayLabel'),
            nexDigits('$dueToday', persian: persian),
            strong: true,
          ),
        if (overdue > 0)
          ModuleGlanceFact(
            _strings.text(l10n, 'glanceOverdueLabel'),
            nexDigits('$overdue', persian: persian),
            strong: true,
          ),
      ],
    );
  }

  @override
  Future<void> keepUp(NexModuleStore store, AppLocalizations l10n) async {
    final books = await listNotebookBooks(store);
    for (final book in books) {
      final entry = catalog.entryFor(book.familyId, book.templateKey);
      if (entry == null) continue;
      final bookStore = NotebookBookStore(
        store,
        bookId: book.id,
        familyId: book.familyId,
        bookName: book.name,
      );
      await renewNotebookReminders(bookStore, [entry.template], l10n);
    }
  }

  @override
  Future<List<ModuleDue>> dues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
  ) => _bookDues(store, from, to, includeDone: false);

  @override
  Future<List<ModuleDue>> monthDues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
    DateTime now,
  ) => _bookDues(store, from, to, includeDone: true);

  Future<List<ModuleDue>> _bookDues(
    NexModuleStore store,
    DateTime from,
    DateTime to, {
    required bool includeDone,
  }) async {
    final books = await listNotebookBooks(store);
    final collected = <ModuleDue>[];
    for (final book in books) {
      final entry = catalog.entryFor(book.familyId, book.templateKey);
      if (entry == null) continue;
      final bookStore = NotebookBookStore(
        store,
        bookId: book.id,
        familyId: book.familyId,
        bookName: book.name,
      );
      final pages = await bookStore.list('page');
      final effective = await notebookEffectiveTemplates([
        entry.template,
      ], bookStore);
      collected.addAll(
        includeDone
            ? notebookDues(pages, effective, from, to, includeDone: true)
            : duesBetween(pages, effective, from, to),
      );
    }
    return collected;
  }

  /// Like the family modules, notebook summaries are always private.
  ModuleSummary? summarize(ModuleRecord record) {
    if (record.kind == notebookBookKind) {
      final book = NotebookBook.fromRecord(record);
      return book == null
          ? null
          : ModuleSummary(title: book.name, private: true);
    }
    if (record.kind != 'page' && !record.kind.endsWith(':page')) return null;
    return summarizeNotebook(record, [
      for (final entry in catalog.templates) entry.template,
    ]);
  }

  @override
  String? dueLabel(AppLocalizations l10n, String kind) {
    for (final entry in catalog.templates) {
      for (final field in entry.template.fields) {
        if (kind == '${entry.template.key}.${field.key}') {
          return l10n.localeName.startsWith('fa') ? field.fa : field.en;
        }
      }
    }
    return null;
  }
}

const _strings = NexModuleStrings(
  en: {
    'title': 'Notebooks',
    'tagline': '36 notebook templates',
    'about':
        'Create independent notebooks from 36 templates across beauty '
        'services, orders & projects, personal journals, sessions & learning, '
        'home care, and your library — each with its own pages, clients, '
        'photos and reminders.',
    'point1': '36 ready-to-use templates',
    'point2': 'Multiple independent notebooks per template',
    'point3': 'Separate pages, clients, photos & reminders',
    'createAction': 'Create notebook',
    'bookCount': '{count} notebooks',
    'totalPagesCaption': '{count} active entries',
    'oneBook': '1 notebook',
    'onePage': '1 active entry',
    'todayDueChip': '{count} due today',
    'overdueChip': '{count} overdue',
    'glanceOverdue': '{count} overdue',
    'glanceOverdueAndToday': '{overdue} overdue · {today} due today',
    'glanceBooksLabel': 'Notebooks',
    'glancePagesLabel': 'Active pages',
    'glanceTodayLabel': 'Due today',
    'glanceOverdueLabel': 'Overdue',
    'emptyMessage': 'Choose a template to start your first notebook.',
    'searchHint': 'Search notebooks and entries',
    'noMatch': 'No notebook matches that filter.',
    'loadError': 'Could not load your notebooks.',
    'retry': 'Retry',
  },
  fa: {
    'title': 'دفاتر',
    'tagline': '۳۶ قالب دفتر مستقل',
    'about':
        'از میان ۳۶ قالب آماده در ۶ خانواده (زیبایی، سفارش و پروژه، ژورنال '
        'شخصی، جلسات و آموزش، خانه و کتابخانه) دفترهای مستقل بسازید؛ هر دفتر '
        'برگه‌ها، مخاطبان، عکس‌ها و یادآورهای جداگانه دارد.',
    'point1': '۳۶ قالب آماده در ۶ خانواده',
    'point2': 'ساخت چند دفتر مستقل از هر قالب',
    'point3': 'برگه، مخاطب، عکس و یادآور کاملاً مجزا',
    'createAction': 'ایجاد دفتر',
    'bookCount': '{count} دفتر',
    'totalPagesCaption': '{count} برگهٔ فعال',
    'oneBook': '۱ دفتر',
    'onePage': '۱ برگهٔ فعال',
    'todayDueChip': '{count} موعد امروز',
    'overdueChip': '{count} عقب‌افتاده',
    'glanceOverdue': '{count} موعد عقب‌افتاده',
    'glanceOverdueAndToday': '{overdue} عقب‌افتاده · {today} موعد امروز',
    'glanceBooksLabel': 'دفترها',
    'glancePagesLabel': 'برگهٔ فعال',
    'glanceTodayLabel': 'موعد امروز',
    'glanceOverdueLabel': 'عقب‌افتاده',
    'emptyMessage': 'برای ساخت اولین دفتر، یک قالب انتخاب کنید.',
    'searchHint': 'جست‌وجوی دفترها و برگه‌ها',
    'noMatch': 'دفتری با این جستجو پیدا نشد.',
    'loadError': 'دفترها بارگذاری نشدند.',
    'retry': 'تلاش دوباره',
  },
);
