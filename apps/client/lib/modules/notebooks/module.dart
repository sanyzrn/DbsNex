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
    var pages = 0;
    for (final book in books) {
      pages += await notebookBookPageCount(store, book);
    }
    return ModuleGlance(
      headline: _strings.text(l10n, 'bookCount', {
        'count': nexDigits('${books.length}', persian: persian),
      }),
      detail: _strings.text(l10n, 'totalPagesCaption', {
        'count': nexDigits('$pages', persian: persian),
      }),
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
      );
      await renewNotebookReminders(bookStore, [entry.template], l10n);
    }
  }

  @override
  Future<List<ModuleDue>> dues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
  ) async {
    final books = await listNotebookBooks(store);
    final collected = <ModuleDue>[];
    for (final book in books) {
      final entry = catalog.entryFor(book.familyId, book.templateKey);
      if (entry == null) continue;
      final bookStore = NotebookBookStore(
        store,
        bookId: book.id,
        familyId: book.familyId,
      );
      final pages = await bookStore.list('page');
      final effective = await notebookEffectiveTemplates([
        entry.template,
      ], bookStore);
      collected.addAll(duesBetween(pages, effective, from, to));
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
    'tagline': 'Browse 36 templates',
    'about':
        'Browse templates for tailoring, journals, clients, '
        'classes, home care, or reading. Start with tailoring and journaling, '
        'each with its own pages, photos and reminders.',
    'point1': '36 templates to explore',
    'point2': 'Multiple tailoring or journal notebooks',
    'point3': 'Separate pages, photos & reminders',
    'createAction': 'Create notebook',
    'heroEmptyHeadline': 'No notebooks yet',
    'heroEmptyCaption': 'Pick a template, name it, and start your first one.',
    'bookCount': '{count} notebooks',
    'totalPagesCaption': '{count} active pages across your notebooks',
    'templatesChip': '{count} templates in the catalogue',
    'todayDueChip': '{count} due today',
    'emptyMessage':
        'Start with tailoring or a five-minute journal. You can make '
        'several independent notebooks from the same template.',
    'searchHint': 'Search your notebooks',
    'noMatch': 'No notebook matches that filter.',
    'loadError': 'Could not load your notebooks.',
    'retry': 'Retry',
  },
  fa: {
    'title': 'دفاتر',
    'tagline': 'مرور ۳۶ قالب دفتر',
    'about':
        'قالب‌های خیاطی، ژورنال، مشتری‌ها، جلسات، خانه و کتابخانه را ببینید. '
        'فعلاً از خیاطی و ژورنال شروع کنید؛ هر دفتر برگه‌ها، عکس‌ها و '
        'یادآورهای جداگانه دارد.',
    'point1': '۳۶ قالب برای مرور',
    'point2': 'چند دفتر مستقل خیاطی یا ژورنال',
    'point3': 'برگه، عکس و یادآور کاملاً مجزا',
    'createAction': 'ایجاد دفتر',
    'heroEmptyHeadline': 'هنوز دفتری نساخته‌اید',
    'heroEmptyCaption': 'قالب را انتخاب کنید، نام بگذارید و شروع کنید.',
    'bookCount': '{count} دفتر',
    'totalPagesCaption': '{count} برگهٔ فعال در دفترهای شما',
    'templatesChip': '{count} قالب در فهرست',
    'todayDueChip': '{count} موعد امروز',
    'emptyMessage':
        'با خیاطی یا ژورنال پنج‌دقیقه‌ای شروع کنید؛ از هرکدام '
        'می‌توانید چند دفتر کاملاً مستقل داشته باشید.',
    'searchHint': 'جستجو در دفترهای شما',
    'noMatch': 'دفتری با این جستجو پیدا نشد.',
    'loadError': 'دفترها بارگذاری نشدند.',
    'retry': 'تلاش دوباره',
  },
);
