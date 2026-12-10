import 'package:nex_client/modules/module_api.dart';

// --- The library's own readings — pure, so the home, the tile and the
// tests can never disagree about what a book says --------------------------

/// A book's place in itself: the page it is on, the pages it holds, and
/// how far along that reads — the current page clamped inside the book,
/// because a page number typed past the end is still a book being read, not
/// a bar that overflows. A book with no pages of its own has no progress to
/// state; null is the honest answer, not zero.
({int current, int total, double percent})? myLibraryProgress(
  Map<String, Object?> body,
) {
  int? whole(Object? value) =>
      notebookWholeRial(notebookText(value), money: false);
  final total = whole(body['pages']);
  if (total == null || total <= 0) return null;
  final current = (whole(body['currentPage']) ?? 0).clamp(0, total);
  return (current: current, total: total, percent: current / total);
}

/// The book's own stars, as a line of five — filled from the left, hollow
/// beside them — for the screens and the shareable text. A rating the form
/// does not know is no stars at all, never half of someone else's.
String myLibraryStars(Map<String, Object?> body) {
  final rating = int.tryParse(notebookAscii(notebookText(body['rating'])));
  if (rating == null || rating < 1 || rating > 5) return '';
  return '★' * rating + '☆' * (5 - rating);
}

/// The books of one shelf, newest work first — the books being read by the
/// day they were started, the rest by the day they were last touched, so
/// the shelf a person opens is the shelf the list shows.
List<ModuleRecord> myLibraryShelf(List<ModuleRecord> records, String state) =>
    [
      for (final record in records)
        if (record.body['archived'] != true &&
            record.body['template'] == 'books' &&
            notebookText(record.body['state']) == state)
          record,
    ]..sort((a, b) {
      final reading = state == 'reading';
      DateTime dayOf(ModuleRecord record) =>
          notebookDay(record.body[reading ? 'started' : 'ended']) ??
          record.updatedAt;
      final byDay = dayOf(b).compareTo(dayOf(a));
      return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
    });

/// The year a library reads by: the books finished inside it, the pages the
/// records themselves say have been read — the current page of every book
/// and the whole of a finished one — and the excerpts kept along the way.
/// A page count is only what a book states: a finished book that never said
/// its pages adds nothing, and a number no record holds is never invented.
({int finished, int pages, int quotes, int reading, int wishlist})
myLibraryYear(List<ModuleRecord> records, DateTime within) {
  var finished = 0;
  var pages = 0;
  var quotes = 0;
  var reading = 0;
  var wishlist = 0;
  for (final record in records) {
    if (record.body['archived'] == true) continue;
    if (record.body['template'] != 'books') continue;
    final state = notebookText(record.body['state']);
    // A book counts as finished this year when its own finish date says so:
    // a state alone cannot name a year, and a number no record holds is
    // never invented.
    if (state == 'finished' &&
        notebookDay(record.body['ended'])?.year == within.year) {
      finished++;
    }
    if (state == 'reading') reading++;
    if (state == 'wishlist') wishlist++;
    pages += myLibraryProgress(record.body)?.current ?? 0;
    quotes += notebookRows(record.body['quotes']).length;
  }
  return (
    finished: finished,
    pages: pages,
    quotes: quotes,
    reading: reading,
    wishlist: wishlist,
  );
}

/// Every excerpt the library keeps, newest book first, as one line a shelf
/// can show: the words, the page they were kept from, and the book itself.
typedef MyLibraryQuote = ({
  ModuleRecord book,
  Map<String, Object?> row,
  int page,
});

List<MyLibraryQuote> myLibraryQuotes(List<ModuleRecord> records) {
  final books =
      [
        for (final record in records)
          if (record.body['archived'] != true &&
              record.body['template'] == 'books')
            record,
      ]..sort((a, b) {
        final byDay = (notebookDay(b.body['started']) ?? b.updatedAt).compareTo(
          notebookDay(a.body['started']) ?? a.updatedAt,
        );
        return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
      });
  return [
    for (final book in books)
      for (final row in notebookRows(book.body['quotes']))
        if (notebookText(row['quote']).isNotEmpty)
          (
            book: book,
            row: row,
            page:
                notebookWholeRial(notebookText(row['page']), money: false) ?? 0,
          ),
  ];
}

/// One book's excerpts and its own stars, as the text a person hands to
/// someone — the book, who wrote it, what it was worth to them, and the
/// lines worth keeping with the pages they were kept from. Bilingual by the
/// language it is asked in, its numbers in the reader's own digits; a book
/// with no excerpts still says itself, because a book someone finished and
/// rated is a summary already.
String myLibraryQuoteSummaryText(
  Map<String, Object?> body, {
  required bool persian,
}) {
  final lines = <String>[];
  final title = notebookText(body['title']);
  final author = notebookText(body['author']);
  final heading = [
    if (title.isNotEmpty) title,
    if (author.isNotEmpty) author,
  ].join(' — ');
  if (heading.isNotEmpty) lines.add(heading);
  final stars = myLibraryStars(body);
  if (stars.isNotEmpty) lines.add(stars);
  for (final row in notebookRows(body['quotes'])) {
    final quote = notebookText(row['quote']);
    if (quote.isEmpty) continue;
    final page = notebookWholeRial(notebookText(row['page']), money: false);
    lines.add(
      page == null
          ? quote
          : '$quote (${persian ? 'ص' : 'p'}. ${nexDigits('$page', persian: persian)})',
    );
  }
  return lines.join('\n');
}
