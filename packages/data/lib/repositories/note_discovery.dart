part of 'note_repository.dart';

extension NexArchiveDiscovery on SqliteNoteRepository {
  /// Exact matches in the ordinary library. When both copies exist, prefer
  /// the one on Home. Notes still awaiting release and Trash stay out.
  Map<String, String> savedLinkIds(
    List<String> urls, {
    bool includeSetAside = false,
  }) {
    final matches = <String, String>{};
    final addresses = urls.toSet().toList();
    final now = _now().toUtc().toIso8601String();
    const active = SqliteNoteRepository._notSetAside;
    const released = SqliteNoteRepository._notWaiting;
    for (var start = 0; start < addresses.length; start += 250) {
      final chunk = addresses.skip(start).take(250).toList();
      final placeholders = List.filled(chunk.length, '?').join(',');
      for (final row in db.select(
        '''
SELECT id, content FROM notes
WHERE type = 'link' AND deleted_at IS NULL AND $released
  AND content COLLATE BINARY IN ($placeholders)
  ${includeSetAside ? '' : 'AND $active'}
ORDER BY ${includeSetAside ? '($active) DESC,' : ''} created_at DESC, id DESC
''',
        [now, ...chunk, now],
      )) {
        matches.putIfAbsent(
          row['content'] as String,
          () => row['id'] as String,
        );
      }
    }
    return matches;
  }

  /// Read-only lexical suggestions from the main library's FTS index.
  /// Require two distinct topical words in the note itself. A coincidental
  /// word in the URL, a stop word, or an index-only hit is insufficient.
  List<Note> relatedArchiveNotes({
    required String title,
    required String excerpt,
    required String url,
    String? excludeId,
  }) {
    final titleWords = _discoveryWords(title).take(8).toSet();
    final source = {...titleWords, ..._discoveryWords(excerpt).take(8)};
    if (source.length < 2) return const [];
    final now = _now().toUtc().toIso8601String();
    final candidates = <({Note note, int score})>[];
    final rows = db.select(
      '''
SELECT n.* FROM notes_fts f JOIN notes n ON n.rowid = f.rowid
WHERE notes_fts MATCH ? AND n.deleted_at IS NULL
  AND ${SqliteNoteRepository._notWaiting}
  AND n.id IS NOT ? AND (n.type != 'link' OR n.content IS NOT ?)
ORDER BY bm25(notes_fts), n.created_at DESC, n.id
LIMIT 64
''',
      [source.map((word) => '"$word"').join(' OR '), now, excludeId, url],
    );
    for (final row in rows) {
      final note = Note.fromRow(row);
      final title = _discoveryWords(note.title ?? '');
      final words = {
        ...title,
        ..._discoveryWords(note.caption ?? ''),
        ..._discoveryWords(
          note.type == NoteType.link
              ? note.linkExcerpt ?? ''
              : note.searchableDerivedText ?? '',
        ),
      };
      final shared = source.intersection(words);
      if (shared.length < 2) continue;
      final score =
          shared.length +
          shared.intersection(titleWords).length * 2 +
          shared.intersection(title).length;
      candidates.add((note: note, score: score));
    }
    candidates.sort((a, b) {
      final score = b.score.compareTo(a.score);
      return score != 0 ? score : b.note.createdAt.compareTo(a.note.createdAt);
    });
    return [for (final result in candidates.take(4)) result.note];
  }
}

final _discoveryWord = RegExp(r'\p{L}[\p{L}\p{N}]*', unicode: true);
const _discoveryStopWords = {
  // 3-letter English function words (token minimum is 3 chars).
  'all',
  'and',
  'any',
  'are',
  'but',
  'can',
  'day',
  'did',
  'end',
  'etc',
  'for',
  'get',
  'got',
  'had',
  'has',
  'her',
  'him',
  'his',
  'how',
  'its',
  'let',
  'may',
  'new',
  'not',
  'now',
  'off',
  'old',
  'one',
  'our',
  'out',
  'own',
  'per',
  'put',
  'say',
  'see',
  'she',
  'the',
  'too',
  'top',
  'two',
  'use',
  'via',
  'was',
  'way',
  'who',
  'why',
  'yet',
  'you',
  // Longer English stop words and generic web chrome.
  'about',
  'after',
  'also',
  'article',
  'been',
  'before',
  'being',
  'could',
  'first',
  'from',
  'have',
  'here',
  'into',
  'latest',
  'more',
  'news',
  'only',
  'other',
  'over',
  'page',
  'post',
  'read',
  'some',
  'than',
  'that',
  'their',
  'them',
  'then',
  'there',
  'these',
  'they',
  'this',
  'those',
  'through',
  'under',
  'using',
  'very',
  'were',
  'what',
  'when',
  'where',
  'which',
  'while',
  'will',
  'with',
  'would',
  'your',
  'http',
  'https',
  'www',
  // Persian function words (including ZWNJ-collapsed forms) and feed chrome.
  'برای',
  'این',
  'اینکه',
  'آنها',
  'است',
  'هست',
  'نیست',
  'بود',
  'بودن',
  'شده',
  'شدن',
  'شود',
  'شوند',
  'میشود',
  'میشوند',
  'کرد',
  'کردن',
  'کند',
  'کنند',
  'میکند',
  'میکنند',
  'میتواند',
  'میتوانند',
  'میدهد',
  'میگوید',
  'میخواهد',
  'های',
  'همین',
  'همان',
  'همه',
  'خود',
  'یکی',
  'دیگر',
  'دیگری',
  'باید',
  'توسط',
  'اما',
  'ولی',
  'اگر',
  'چون',
  'زیرا',
  'بنابراین',
  'البته',
  'مثلا',
  'بسیار',
  'همچنین',
  'فقط',
  'تنها',
  'حتی',
  'چند',
  'کمتر',
  'بیشتر',
  'مانند',
  'بدون',
  'هنگام',
  'وقتی',
  'کدام',
  'چگونه',
  'چرا',
  'کجا',
  'شما',
  'ایشان',
  'مطلب',
  'خبر',
  'اخبار',
  'تازه',
  'ادامه',
  'خواهد',
  'دارد',
  'دارند',
  'داشته',
  'داشتن',
  'همراه',
  'درباره',
  'مقاله',
  'مقالهها',
};

String _foldLatinDiacritics(String input) => input.replaceAllMapped(
  _latinDiacritics,
  (match) => switch (match[0]!) {
    'á' || 'à' || 'â' || 'ä' || 'ã' || 'å' => 'a',
    'ç' => 'c',
    'é' || 'è' || 'ê' || 'ë' => 'e',
    'í' || 'ì' || 'î' || 'ï' || 'ı' => 'i',
    'ñ' => 'n',
    'ó' || 'ò' || 'ô' || 'ö' || 'õ' || 'ø' => 'o',
    'ú' || 'ù' || 'û' || 'ü' => 'u',
    'ý' || 'ÿ' => 'y',
    'ğ' => 'g',
    'ş' => 's',
    _ => match[0]!,
  },
);

final _latinDiacritics = RegExp(r'[áàâäãåçéèêëíìîïıñóòôöõøúùûüýÿğş]');

Set<String> _discoveryWords(String raw) {
  final words = <String>{};
  var end = raw.length > 4096 ? 4096 : raw.length;
  // Never slice between a UTF-16 surrogate pair.
  if (end < raw.length &&
      end > 0 &&
      (raw.codeUnitAt(end - 1) & 0xFC00) == 0xD800) {
    end--;
  }
  final sample = end == raw.length ? raw : raw.substring(0, end);
  // Split ZWNJ to spaces so Persian compounds match notes_fts and space-split
  // spellings symmetrically without double-counting one word as two matches.
  final folded = _foldLatinDiacritics(
    nexSearchFold(sample.replaceAll('\u200C', ' ')).toLowerCase(),
  );
  for (final match in _discoveryWord.allMatches(folded)) {
    final word = match[0]!;
    if (word.length >= 3 &&
        word.length <= 32 &&
        !_discoveryStopWords.contains(word)) {
      words.add(word);
    }
  }
  return words;
}
