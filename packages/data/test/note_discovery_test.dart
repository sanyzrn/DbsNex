import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:test/test.dart';

void main() {
  late NexDatabase db;
  late SqliteNoteRepository repo;
  late CaptureService capture;
  setUp(() {
    db = NexDatabase.openInMemory();
    repo = SqliteNoteRepository(db, localDeviceId: 'test');
    capture = CaptureService(repo, deviceId: 'test');
  });
  tearDown(() => db.close());

  test(
    'feed save uses the receipt path and preserves an archived exact match',
    () {
      const url = 'https://Example.com/story?x=A%2fb&y=2#part';
      final first = repo.captureLinkRequest(
        'feed-first',
        url,
        includeSetAside: true,
        initialTitle: 'Feed title',
        initialExcerpt: 'Feed description',
      );
      final note = first.note!;
      expect(first.created, isTrue);
      expect(note.linkUrl, url);
      expect(note.title, 'Feed title');
      expect(note.linkExcerpt, 'Feed description');
      final receipt = repo.captureLinkRequest('feed-first', url);
      expect(receipt.note?.id, note.id);
      expect(receipt.created, isFalse);
      repo.setTitle(note.id, 'My title');
      repo.setAside(note.id);
      expect(repo.savedLinkIds([url]), isEmpty);
      expect(repo.savedLinkIds([url], includeSetAside: true), {url: note.id});
      final second = repo.captureLinkRequest(
        'feed-repeated',
        url,
        includeSetAside: true,
        initialTitle: 'New feed title',
      );
      expect(second.duplicateId, note.id);
      expect(repo.getById(note.id)?.title, 'My title');
      repo.softDelete(note.id);
      expect(repo.savedLinkIds([url], includeSetAside: true), isEmpty);
    },
  );

  test('archive discovery ranks local topical text and excludes Trash, waiting notes and the current link', () {
    final best = capture.submitTextCapture(
      'یادداشت طراحي تايپوگرافي برای صفحه‌های فارسی',
    )!;
    final short = capture.submitTextCapture('طراحی یک فرم')!;
    final trash = capture.submitTextCapture('محرمانه طراحی تایپوگرافی فارسی')!;
    repo.softDelete(trash.id);
    final waiting = capture.submitTextCapture(
      'برای بعد طراحی تایپوگرافی فارسی',
    )!;
    SqliteScheduledNoteRepository(
      db,
      repo,
    ).schedule(waiting.id, DateTime.now().add(const Duration(days: 1)));
    const url = 'https://example.org/design';
    final current = repo
        .captureLinkRequest('one', url, initialTitle: 'طراحی تایپوگرافی فارسی')
        .note!;
    final copy = repo
        .captureLinkRequest(
          'two',
          url,
          allowDuplicate: true,
          initialTitle: 'طراحی تایپوگرافی فارسی',
        )
        .note!;
    final hits = repo.relatedArchiveNotes(
      title: 'طراحی تایپوگرافی فارسی',
      excerpt: 'ترکیب فونت',
      url: url,
      excludeId: current.id,
    );
    expect(hits.map((n) => n.id), [best.id]);
    expect(hits.map((n) => n.id), isNot(contains(copy.id)));
    expect(hits.map((n) => n.id), isNot(contains(short.id)));
    expect(
      repo.relatedArchiveNotes(
        title: 'Other latest article',
        excerpt: 'Read more',
        url: url,
      ),
      isEmpty,
    );
  });
}
