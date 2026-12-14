import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_catalog.dart';

/// Storage kind for user-created notebook definitions under the unified
/// `notebooks` module.
const notebookBookKind = 'book';

/// One independent notebook created by the user from a catalogue template.
class NotebookBook {
  const NotebookBook({
    required this.id,
    required this.name,
    required this.familyId,
    required this.templateKey,
    required this.createdAt,
    required this.updatedAt,
    this.pinned = false,
  });

  final String id;
  final String name;
  final String familyId;
  final String templateKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool pinned;

  static NotebookBook? fromRecord(ModuleRecord record) {
    final name = (record.body['name'] as String?)?.trim() ?? '';
    final familyId = (record.body['familyId'] as String?)?.trim() ?? '';
    final templateKey = (record.body['templateKey'] as String?)?.trim() ?? '';
    if (name.isEmpty || familyId.isEmpty || templateKey.isEmpty) return null;
    final created =
        DateTime.tryParse(record.body['createdAt'] as String? ?? '') ??
        record.updatedAt;
    return NotebookBook(
      id: record.id,
      name: name,
      familyId: familyId,
      templateKey: templateKey,
      createdAt: created,
      updatedAt: record.updatedAt,
      pinned: record.body['pinned'] == true,
    );
  }

  Map<String, Object?> toBody() => {
    'name': name,
    'familyId': familyId,
    'templateKey': templateKey,
    'createdAt': createdAt.toIso8601String(),
    if (pinned) 'pinned': true,
  };
}

/// Lists all user-created notebooks in [store], pinned first then most recently
/// updated.
Future<List<NotebookBook>> listNotebookBooks(NexModuleStore store) async {
  final records = await store.list(notebookBookKind);
  final books = [
    for (final record in records) ?NotebookBook.fromRecord(record),
  ];
  return [
    for (final book in books)
      if (book.pinned) book,
    for (final book in books)
      if (!book.pinned) book,
  ];
}

/// Creates a new independent notebook from [familyId] / [templateKey].
Future<NotebookBook> createNotebookBook(
  NexModuleStore store, {
  required NotebookCatalog catalog,
  required String name,
  required String familyId,
  required String templateKey,
  DateTime? now,
}) async {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(name, 'name', 'Notebook name must not be empty');
  }
  final entry = catalog.entryFor(familyId, templateKey);
  if (entry == null) {
    throw ArgumentError('Unknown template $familyId/$templateKey');
  }
  if (!entry.canCreateBook) {
    throw StateError('Template is not enabled for independent notebooks');
  }
  final timestamp = now ?? DateTime.now();
  final id = store.newId();
  final book = NotebookBook(
    id: id,
    name: trimmed,
    familyId: familyId,
    templateKey: templateKey,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
  await store.put(notebookBookKind, id, book.toBody());
  return book;
}

/// Renames an existing [book] without touching its pages, photos or reminders.
Future<NotebookBook> renameNotebookBook(
  NexModuleStore store,
  NotebookBook book,
  String newName,
) async {
  final trimmed = newName.trim();
  if (trimmed.isEmpty) return book;
  final updated = NotebookBook(
    id: book.id,
    name: trimmed,
    familyId: book.familyId,
    templateKey: book.templateKey,
    createdAt: book.createdAt,
    updatedAt: DateTime.now(),
    pinned: book.pinned,
  );
  await store.put(notebookBookKind, book.id, updated.toBody());
  return updated;
}

/// Pins or unpins [book] on the Notebooks shelf.
Future<NotebookBook> setNotebookBookPinned(
  NexModuleStore store,
  NotebookBook book,
  bool pinned,
) async {
  if (book.pinned == pinned) return book;
  final updated = NotebookBook(
    id: book.id,
    name: book.name,
    familyId: book.familyId,
    templateKey: book.templateKey,
    createdAt: book.createdAt,
    updatedAt: book.updatedAt,
    pinned: pinned,
  );
  await store.put(notebookBookKind, book.id, updated.toBody());
  return updated;
}

/// Deletes [book] together with its scoped records and scheduled reminders,
/// leaving every other notebook — even one of the same template — untouched.
Future<void> deleteNotebookBook(NexModuleStore store, NotebookBook book) async {
  final bookStore = NotebookBookStore(
    store,
    bookId: book.id,
    familyId: book.familyId,
    bookName: book.name,
  );
  final reminders = await bookStore.list('__reminder');
  const scopedKinds = ['page', 'client', 'tpl', 'draft', 'layout', 'operation'];
  final toDelete = <({String kind, String id})>[];
  for (final kind in scopedKinds) {
    final records = await bookStore.list(kind);
    for (final record in records) {
      toDelete.add((kind: bookStore.scopedKind(kind), id: record.id));
    }
  }
  toDelete.add((kind: notebookBookKind, id: book.id));
  // A failed storage transaction must leave both the book and its reminder
  // preferences intact. Once it succeeds the reminder sources are gone;
  // normal reminder reconciliation can withdraw them even if Nex closes.
  await store.deleteRecords(toDelete);
  for (final reminder in reminders) {
    await bookStore.clearReminder(reminder.id);
  }
}

/// Counts active (non-archived) pages inside [book].
Future<int> notebookBookPageCount(
  NexModuleStore store,
  NotebookBook book,
) async {
  final bookStore = NotebookBookStore(
    store,
    bookId: book.id,
    familyId: book.familyId,
  );
  final pages = await bookStore.list('page');
  return pages.where((page) => page.body['archived'] != true).length;
}

/// Per-book scoped view over the unified `notebooks` [NexModuleStore].
///
/// Every non-reserved record kind (`page`, `client`, `tpl`, `draft`, ...) is
/// transparently prefixed with `b:<bookId>:`, and every reminder key and
/// `sourceKind` is prefixed identically. Because [module] remains `'notebooks'`,
/// photos, backups, orphan sweeps, and module activation gates work natively
/// while two notebooks created from the same template never collide.
class NotebookBookStore extends NexModuleStore
    implements NotebookFamilyScopedStore {
  NotebookBookStore(
    super.parent, {
    required this.bookId,
    required this.familyId,
    this.bookName,
  }) : super.from();

  final String bookId;
  final String familyId;
  final String? bookName;

  String get _prefix => 'b:$bookId:';

  String scopedKind(String kind) => '$_prefix$kind';

  static const _reserved = {'__reminder', '__recovery'};

  void _guardReserved(String kind, String call) {
    if (_reserved.contains(kind)) {
      throw ArgumentError.value(kind, 'kind', '$call on a reserved kind');
    }
  }

  @override
  String get notebookFamilyModule => familyId;

  @override
  String? get notebookBookName => bookName;

  @override
  Future<List<ModuleRecord>> list(String kind) async {
    if (kind == '__reminder') {
      final all = await super.list('__reminder');
      return [
        for (final record in all)
          if (record.id.startsWith(_prefix))
            ModuleRecord(
              module: record.module,
              kind: record.kind,
              id: record.id.substring(_prefix.length),
              body: _unprefixReminderBody(record.body),
              updatedAt: record.updatedAt,
            ),
      ];
    }
    if (kind == '__recovery') return const [];
    final rows = await super.list('$_prefix$kind');
    return [
      for (final record in rows)
        ModuleRecord(
          module: record.module,
          kind: kind,
          id: record.id,
          body: record.body,
          updatedAt: record.updatedAt,
        ),
    ];
  }

  @override
  Future<Map<String, Object?>?> get(String kind, String id) async {
    if (kind == '__reminder') {
      final body = await super.get('__reminder', '$_prefix$id');
      return body == null ? null : _unprefixReminderBody(body);
    }
    if (kind == '__recovery') return null;
    return super.get('$_prefix$kind', id);
  }

  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) {
    _guardReserved(kind, 'put');
    return super.put('$_prefix$kind', id, body);
  }

  @override
  Future<void> delete(String kind, String id) {
    _guardReserved(kind, 'delete');
    return super.delete('$_prefix$kind', id);
  }

  @override
  Future<void> deleteRecords(List<({String kind, String id})> records) {
    for (final record in records) {
      _guardReserved(record.kind, 'deleteRecords');
    }
    return super.deleteRecords([
      for (final record in records)
        (kind: '$_prefix${record.kind}', id: record.id),
    ]);
  }

  @override
  Future<void> quarantine(ModuleRecord record) => super.quarantine(
    ModuleRecord(
      module: record.module,
      kind: record.kind.startsWith(_prefix)
          ? record.kind
          : '$_prefix${record.kind}',
      id: record.id,
      body: record.body,
      updatedAt: record.updatedAt,
    ),
  );

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => super.setReminder(
    '$_prefix$key',
    sourceKind: '$_prefix$sourceKind',
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );

  @override
  Future<bool> setDailyReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => super.setDailyReminder(
    '$_prefix$key',
    sourceKind: '$_prefix$sourceKind',
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );

  @override
  Future<void> clearReminder(String key) => super.clearReminder('$_prefix$key');

  @override
  Future<void> withdrawReminder(String key) =>
      super.withdrawReminder('$_prefix$key');

  Map<String, Object?> _unprefixReminderBody(Map<String, Object?> body) {
    final sourceKind = body['sourceKind'];
    if (sourceKind is! String || !sourceKind.startsWith(_prefix)) return body;
    return {...body, 'sourceKind': sourceKind.substring(_prefix.length)};
  }
}

/// Builds the domain-appropriate screen for [book] backed by its isolated
/// [NotebookBookStore], using a specialist screen when one is registered.
Widget notebookBookScreen(
  NexModuleStore rootStore,
  NotebookBook book,
  NotebookCatalog catalog,
) {
  final entry = catalog.entryFor(book.familyId, book.templateKey);
  if (entry == null) {
    return Scaffold(
      appBar: NexAppBar(title: Text(book.name)),
      body: const SizedBox.shrink(),
    );
  }
  final bookStore = NotebookBookStore(
    rootStore,
    bookId: book.id,
    familyId: book.familyId,
    bookName: book.name,
  );
  final shelf = _BookShelfModule(book: book, entry: entry);
  return entry.family.home?.call(shelf, bookStore) ?? shelf.screen(bookStore);
}

/// Opens a specific [recordId] inside [book] using its isolated
/// [NotebookBookStore] and domain-appropriate shelf.
Widget notebookBookRecordScreen(
  NexModuleStore rootStore,
  NotebookBook book,
  NotebookCatalog catalog, {
  required String recordId,
}) {
  final entry = catalog.entryFor(book.familyId, book.templateKey);
  if (entry == null) {
    return Scaffold(
      appBar: NexAppBar(title: Text(book.name)),
      body: const SizedBox.shrink(),
    );
  }
  final bookStore = NotebookBookStore(
    rootStore,
    bookId: book.id,
    familyId: book.familyId,
    bookName: book.name,
  );
  final shelf = _BookShelfModule(book: book, entry: entry);
  return shelf.pagesScreen(
    bookStore,
    template: book.templateKey,
    record: recordId,
  );
}

class _BookShelfModule extends NotebookShelfModule {
  _BookShelfModule({required this.book, required this.entry})
    : _strings = _stringsFor(book, entry);

  final NotebookBook book;
  final NotebookCatalogEntry entry;
  final NexModuleStrings _strings;

  @override
  String get id => entry.familyId;

  @override
  IconData get icon => entry.template.icon;

  @override
  NexHue get hue => entry.family.hue;

  @override
  bool get sharedClients => entry.family.sharedClients;

  @override
  List<NotebookTemplate> get templates => [entry.template];

  @override
  NexModuleStrings get strings => _strings;

  @override
  Widget screen(NexModuleStore store) => NotebookScreen(
    key: ValueKey('notebook-book-screen-${book.id}'),
    store: store,
    templates: templates,
    strings: strings,
    icon: icon,
    sharedClients: sharedClients,
    hue: hue,
  );

  @override
  NotebookScreen pagesScreen(
    NexModuleStore store, {
    String? template,
    String? record,
    String? initialStatus,
  }) => NotebookScreen(
    key: ValueKey('notebook-book-pages-${book.id}'),
    store: store,
    templates: templates,
    strings: strings,
    icon: icon,
    sharedClients: sharedClients,
    hue: hue,
    openTemplate: template,
    openRecord: record,
    initialStatus: initialStatus,
  );

  static NexModuleStrings _stringsFor(
    NotebookBook book,
    NotebookCatalogEntry entry,
  ) {
    final base = entry.family.shelf.strings;
    return NexModuleStrings(
      en: {
        ...base.en,
        'title': book.name,
        'tagline': '${entry.template.en} · ${entry.family.en}',
      },
      fa: {
        ...base.fa,
        'title': book.name,
        'tagline': '${entry.template.fa} · ${entry.family.fa}',
      },
    );
  }
}
