part of '../ai_chat_sheet.dart';

/// What the assistant is given: notes in front of it, focused note files and
/// pictures, keyword-relaxed retrieval, and citations.

/// A checklist as words a model reads: what is still to do and what is done,
/// keeping each item's real 0-based index for `check`.
@visibleForTesting
String? checklistContextLine(Note note) {
  final items = note.checklistItems;
  if (items.isEmpty) return note.content;
  String said(bool done) => [
    for (var i = 0; i < items.length; i++)
      if (items[i].done == done && items[i].text.trim().isNotEmpty)
        '#$i ${items[i].text.trim()}',
  ].join('; ');
  final open = said(false);
  final done = said(true);
  return [
    if (open.isNotEmpty) 'still to do: $open',
    if (done.isNotEmpty) 'already done: $done',
  ].join('. ');
}

/// Note metadata marks shown before the note body.
@visibleForTesting
String noteContextMarks(
  Note note,
  DateTime now, {
  List<String> threads = const [],
  String? folder,
}) {
  final written = note.createdAt.toLocal();
  final named = [for (final name in threads.take(3)) '"$name"'].join(', ');
  return [
    if (note.pinnedAt != null) 'pinned',
    ?reminderContextLabel(note, now),
    ?archiveContextLabel(note, now),
    if (folder != null && folder.trim().isNotEmpty) 'in folder "$folder"',
    if (threads.isNotEmpty)
      threads.length == 1 ? 'in thread $named' : 'in threads $named',
    if (note.emoji != null && note.emoji!.isNotEmpty) 'emoji ${note.emoji}',
    'written ${written.year}-${nexPad2(written.month)}-${nexPad2(written.day)}',
  ].join('; ');
}

/// A note's reminder as words a model reads, or null when none is pending.
@visibleForTesting
String? reminderContextLabel(Note note, DateTime now) {
  final due = note.dueAt;
  if (due == null) return null;
  final repeats = note.dueRepeat != NoteRepeat.once;
  if (!repeats && !due.isAfter(now)) return null;
  final local = due.toLocal();
  final at =
      '${local.year}-${nexPad2(local.month)}-${nexPad2(local.day)}'
      'T${nexPad2(local.hour)}:${nexPad2(local.minute)}';
  return [
    'reminder set: $at',
    if (repeats) 'repeats ${note.dueRepeat.wireName}',
    if (note.dueClears) 'removed when done',
  ].join(', ');
}

/// Archive (set-aside) state as words a model reads, or null when active.
@visibleForTesting
String? archiveContextLabel(Note note, DateTime now) {
  if (!note.isSetAside(now)) return null;
  final until = note.setAsideUntil?.toLocal();
  if (until == null) return 'archived';
  return 'archived, back '
      '${until.year}-${nexPad2(until.month)}-${nexPad2(until.day)}'
      'T${nexPad2(until.hour)}:${nexPad2(until.minute)}';
}

/// A recurring item as the assistant reads it.
@visibleForTesting
String commitmentContextLine(NexCommitment item, {DateTime? now}) {
  final clock = now ?? DateTime.now();
  final next = item.dueAt.toLocal();
  final unit = item.cadence.wireName;
  final every = item.every == 1
      ? 'every ${unit.substring(0, unit.length - 1)}'
      : 'every ${item.every} $unit';
  String stamp(DateTime value) {
    final local = value.toLocal();
    return '${local.year}-${nexPad2(local.month)}-${nexPad2(local.day)}'
        'T${nexPad2(local.hour)}:${nexPad2(local.minute)}';
  }

  return [
    '- ${item.title}: $every',
    'next due ${stamp(next)}',
    if (item.paused) 'paused',
    if (!item.notify) 'silent',
    if (item.details['scheduledDue'] != null) 'snoozed',
    if (!item.paused && !item.canComplete(clock))
      'done opens ${stamp(item.completionOpensAt)}',
  ].join(', ');
}

/// A scheduled (waiting) note as the assistant reads it.
@visibleForTesting
String scheduledContextLine(ScheduledNote note) {
  final local = note.releaseAt.toLocal();
  final when =
      '${local.year}-${nexPad2(local.month)}-${nexPad2(local.day)}'
      'T${nexPad2(local.hour)}:${nexPad2(local.minute)}';
  final body = note.content.replaceAll(RegExp(r'\s+'), ' ').trim();
  final preview = body.length <= 160 ? body : '${body.substring(0, 159)}…';
  return '[${note.id}] scheduled for $when: $preview';
}

const _questionStopWords = {
  'the',
  'and',
  'for',
  'with',
  'that',
  'this',
  'from',
  'have',
  'has',
  'had',
  'what',
  'when',
  'where',
  'which',
  'who',
  'whom',
  'why',
  'how',
  'did',
  'does',
  'are',
  'was',
  'were',
  'will',
  'would',
  'could',
  'should',
  'can',
  'about',
  'into',
  'your',
  'mine',
  'note',
  'notes',
  'find',
  'show',
  'list',
  'tell',
  'search',
  'saved',
  'wrote',
  'written',
  'remember',
  'anything',
  'something',
  'از',
  'در',
  'به',
  'با',
  'که',
  'را',
  'این',
  'آن',
  'من',
  'تو',
  'او',
  'ما',
  'شما',
  'هم',
  'یا',
  'اگر',
  'بود',
  'است',
  'هست',
  'شد',
  'شود',
  'کرد',
  'کن',
  'دارم',
  'داشتم',
  'چه',
  'چی',
  'کجا',
  'کی',
  'کدام',
  'چند',
  'چرا',
  'چطور',
  'درباره',
  'راجع',
  'مورد',
  'یادداشت',
  'یادداشتها',
  'یادداشتهای',
  'پیدا',
  'نشان',
  'بگو',
  'بده',
  'نوشتم',
  'نوشته',
  'ذخیره',
};

/// Extracts meaningful keywords from a natural-language English or Persian
/// question so SQLite FTS's implicit AND query does not return `[]`.
@visibleForTesting
List<String> questionKeywords(String question) {
  final folded = nexSearchFold(question.toLowerCase());
  final tokens = folded.split(RegExp(r'[\s,.:;!?،؛؟"«»()\[\]{}/\\|–—-]+'));
  final seen = <String>{};
  final kept = <String>[];
  for (final raw in tokens) {
    final token = raw.trim();
    if (token.length < 2) continue;
    final stripped = token.replaceAll('\u200c', '');
    if (_questionStopWords.contains(token) ||
        _questionStopWords.contains(stripped)) {
      continue;
    }
    if (seen.add(token)) kept.add(token);
  }
  return kept;
}

extension _ChatContext on _AiChatSheetState {
  /// Loads the fresh Home folder index so marks and cards never read stale cache.
  Future<void> _knowFolders() async {
    try {
      _folderIndex = await widget.services.worker.folderIndex();
    } catch (_) {
      // Keep the previous index if the worker fails temporarily.
    }
  }

  /// Reads the notes the assistant is allowed to see.
  Future<void> _loadNotesContext() async {
    await _knowFolders();
    final focused = widget.focus;
    if (focused != null) {
      await _knowThreads([focused]);
      final line = _contextLine(
        focused,
        limit: 6000,
        fileText: await _fileText(focused),
      );
      _remember([focused]);
      if (mounted) {
        _rebuild(() {
          _volunteeredNotes = [focused];
          if (line != null) _notesContext = line;
        });
      }
      return;
    }
    if (widget.scope case final scoped?) {
      _remember(scoped);
      await _knowThreads(scoped);
      final lines = <String>[for (final note in scoped) ?_contextLine(note)];
      if (mounted) {
        _rebuild(() {
          _volunteeredNotes = List.of(scoped);
          _notesContext = lines.join('\n');
        });
      }
      return;
    }
    final count = widget.preferences.aiNotesContextCount;
    if (count == 0) {
      if (mounted) {
        _rebuild(() {
          _volunteeredNotes = const [];
          _notesContext = '';
        });
      }
      return;
    }
    List<Note> notes;
    try {
      notes = await widget.services.timeline(limit: count);
    } catch (_) {
      return;
    }
    _remember(notes);
    await _knowThreads(notes);
    final lines = <String>[for (final note in notes) ?_contextLine(note)];
    if (!mounted) return;
    _rebuild(() {
      _volunteeredNotes = notes;
      _notesContext = lines.join('\n');
    });
  }

  String _focusLabel(Note note) {
    final source = (note.title?.trim().isNotEmpty ?? false)
        ? note.title!.trim()
        : (note.snippetPreview?.code ?? note.displayText ?? '').trim();
    final line = source
        .split('\n')
        .firstWhere(
          (candidate) => candidate.trim().isNotEmpty,
          orElse: () => '',
        );
    return line.length <= 40 ? line : '${line.substring(0, 39)}…';
  }

  String? _contextLine(Note note, {int limit = 400, String? fileText}) {
    final isCode = note.snippetPreview != null;
    final words =
        [
              note.title,
              note.caption,
              if (note.type == NoteType.checklist)
                checklistContextLine(note)
              else if (!isCode)
                note.content,
              note.transcriptText,
              note.ocrText,
              note.linkExcerpt,
              fileText,
            ]
            .whereType<String>()
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty)
            .join(' — ')
            .replaceAll(RegExp(r'\s+'), ' ');
    final text = isCode
        ? [note.content!, if (words.isNotEmpty) words].join('\n')
        : words;
    if (text.isEmpty) return null;
    var end = limit;
    if (text.length > limit &&
        end > 0 &&
        (text.codeUnitAt(end - 1) & 0xfc00) == 0xd800) {
      end--;
    }
    final clipped = text.length > limit ? '${text.substring(0, end)}…' : text;
    final tags = [for (final tag in note.tags) '#${tag.name}'].join(' ');
    final folderId = _folderIndex.owner[note.id];
    final folder = folderId == null ? null : _folderIndex.find(folderId)?.name;
    final marks = noteContextMarks(
      note,
      DateTime.now(),
      threads: _threadsOf[note.id] ?? const [],
      folder: folder,
    );
    return '[${note.id}] ${isCode ? 'code' : note.type.wireName}'
        '${tags.isEmpty ? '' : ' $tags'} ($marks): $clipped';
  }

  Future<void> _knowThreads(Iterable<Note> notes) async {
    for (final note in notes) {
      if (_threadsOf.containsKey(note.id)) continue;
      try {
        _threadsOf[note.id] = [
          for (final thread in await widget.services.threadsForNote(note.id))
            thread.name,
        ];
      } catch (_) {
        _threadsOf[note.id] = const [];
      }
    }
  }

  Future<String?> _fileText(Note note) async {
    final path = note.mediaUri;
    if (path == null || path.isEmpty) return null;
    final kind = NexFileKinds.of(path: path, mimeType: note.mimeType);
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      if (kind == NexFileKind.document) {
        if (NexFileKinds.extensionOf(path) != 'docx') return null;
        if (file.lengthSync() > NexDocx.maxBytes) return null;
        final read = await Isolate.run(
          () => NexDocx.read(File(path).readAsBytesSync()),
        );
        final markdown = read?.markdown.trim();
        return (markdown == null || markdown.isEmpty) ? null : markdown;
      }
      if (kind != NexFileKind.markdown &&
          kind != NexFileKind.plainText &&
          kind != NexFileKind.code &&
          kind != NexFileKind.table) {
        return null;
      }
      if (file.lengthSync() > 512 * 1024) return null;
      final text = file.readAsStringSync().trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  Future<List<NexChatAttachment>> _imagesFor(Note note) async {
    if (!widget.preferences.effectiveAiCapabilities.ocr ||
        !widget.preferences.aiProvider.supportsImages) {
      return const [];
    }
    final path = note.mediaUri;
    if (path == null || path.isEmpty) return const [];
    if (NexFileKinds.of(path: path, mimeType: note.mimeType) !=
        NexFileKind.image) {
      return const [];
    }
    try {
      final file = File(path);
      if (!file.existsSync()) return const [];
      final size = file.lengthSync();
      if (size > 8 * 1024 * 1024) return const [];
      return [
        NexChatAttachment(
          bytes: size <= 8 * 1024
              ? file.readAsBytesSync()
              : await file.readAsBytes(),
          mimeType: note.mimeType?.startsWith('image/') ?? false
              ? note.mimeType!
              : 'image/jpeg',
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  AiChatOptions _options(List<NexChatAttachment> attachments) => AiChatOptions(
    creativity: widget.preferences.aiCreativity,
    length: widget.preferences.aiAnswerLength,
    notesOnly: widget.preferences.aiNotesOnly,
    instruction: widget.preferences.aiResponseStyle == AiResponseStyle.custom
        ? widget.preferences.aiInstruction
        : '',
    responseStyle: widget.preferences.aiResponseStyle,
    userName: widget.preferences.aiUserName,
    userIntroduction: widget.preferences.effectiveAiMemory,
    gentle: _gentle,
    notesContext: _context,
    attachments: widget.preferences.effectiveAiCapabilities.ocr
        ? attachments
        : const [],
    // Always allow actions (e.g. creating a note or changing settings in an
    // empty library or with context set to None).
    canAct: true,
    currentSettings: _currentSettings,
    appGuide: _guide,
  );

  /// Compact `key=value` snapshot of all settable keys so both cloud and
  /// on-device models can answer "what is X set to?" accurately.
  String get _currentSettings {
    final p = widget.preferences;
    String onOff(bool on) => on ? 'on' : 'off';
    final scale = p.uiScale;
    final textSize = scale < 0.95
        ? 'small'
        : scale < 1.1
        ? 'default'
        : scale < 1.25
        ? 'large'
        : 'larger';
    return [
      'theme=${p.appearanceMode.name}',
      'language=${p.locale?.languageCode ?? 'system'}',
      'ai_language=${p.aiOutputLanguage.wireName}',
      'text_size=$textSize',
      'palette=${nexThemePresetsAvailable ? p.effectiveThemePreset : 'classic'}',
      'accent=${p.accentSeed ?? 'default'}',
      'haptics=${onOff(p.haptics)}',
      'solar_calendar=${onOff(p.solarCalendar)}',
      'secondary_calendar=${onOff(p.showSecondaryCalendar)}',
      'show_greeting=${onOff(p.showGreeting)}',
      'show_digest=${onOff(p.showDaySummary)}',
      'show_search=${onOff(p.showSearchField)}',
      'show_tags=${onOff(p.showTagRow)}',
      'show_tool_dates=${onOff(p.showToolDates)}',
      'show_tips=${onOff(p.showTips)}',
      'timeline_grid=${onOff(p.timelineGrid)}',
      'timeline_arrange=${p.timelineArrangement.name}',
      'card_density=${p.cardDensity.name}',
      'daily_nudge=${onOff(p.dailyNudge)}',
      'daily_nudge_time=${nexPad2(p.dailyNudgeMinutes ~/ 60)}:'
          '${nexPad2(p.dailyNudgeMinutes % 60)}',
      'daily_nudge_memories=${onOff(p.dailyNudgeMemories)}',
      'enter_submits_capture=${onOff(p.enterSubmitsCapture)}',
      'edit_photo_before_capture=${onOff(p.editPhotoBeforeCapture)}',
      'thread_suggestions=${onOff(p.threadSuggestions)}',
      'brief_style=${p.briefStyle.wireName}',
      'brief_length=${p.briefLength.wireName}',
      'response_style=${p.aiResponseStyle.wireName}',
      'answer_length=${p.aiAnswerLength.wireName}',
      'creativity=${p.aiCreativity.wireName}',
      'notes_only=${onOff(p.aiNotesOnly)}',
    ].join(', ');
  }

  /// 3-rung ranked search: full query, joined keywords, then top 3 longest
  /// keywords individually ranked by hit count and recency.
  Future<List<Note>> _searchFor(String query, {int limit = 8}) async {
    Future<List<Note>> run(String text) async {
      final filters = SearchFilters(query: text);
      return await widget.services.fusedSearch(filters) ??
          await widget.services.search(filters);
    }

    final exact = await run(query);
    if (exact.isNotEmpty) return exact.take(limit).toList();

    final keywords = questionKeywords(query);
    if (keywords.isEmpty) return const [];
    final joined = await run(keywords.join(' '));
    if (joined.isNotEmpty) return joined.take(limit).toList();
    if (keywords.length < 2) return const [];

    final top = ([
      ...keywords,
    ]..sort((a, b) => b.length.compareTo(a.length))).take(3).toList();
    final hits = <String, int>{};
    final notesById = <String, Note>{};
    for (final word in top) {
      for (final note in (await run(word)).take(4)) {
        hits[note.id] = (hits[note.id] ?? 0) + 1;
        notesById[note.id] = note;
      }
    }
    final ranked = notesById.values.toList()
      ..sort((a, b) {
        final byHits = (hits[b.id] ?? 0).compareTo(hits[a.id] ?? 0);
        if (byHits != 0) return byHits;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return ranked.take(limit).toList();
  }

  Future<void> _retrieveFor(String question) async {
    final generation = _sendGeneration;
    if (widget.focus != null || widget.scope != null) return;
    List<Note> found;
    try {
      found = await _searchFor(
        question,
        limit: _AiChatSheetState._retrievedCount,
      );
    } catch (_) {
      found = const [];
    }
    if (!mounted || generation != _sendGeneration) return;
    await _knowThreads(found);
    if (!mounted || generation != _sendGeneration) return;
    _remember(found);
    _retrievedNotes = found;
    _retrieved = [for (final note in found) ?_contextLine(note)].join('\n');
    if (widget.preferences.aiNotesContextCount > 0) {
      final stats = await _libraryStatistics();
      if (!mounted || generation != _sendGeneration) return;
      _libraryStatsLine = stats;
    } else {
      _libraryStatsLine = '';
    }
  }

  Future<String> _libraryStatistics() async {
    try {
      final counts = await widget.services.worker.libraryNoteCounts();
      return 'Exact live library counts (includes set-aside; excludes trash): '
          'total=${counts.values.fold<int>(0, (a, b) => a + b)}; '
          '${counts.entries.map((e) => '${e.key}=${e.value}').join('; ')}. '
          'These are totals; the note excerpts are only a sample. '
          'A file is not a text note.';
    } catch (_) {
      return 'Exact library counts unavailable; never infer totals from excerpts.';
    }
  }

  /// Sends each note at most once: notes retrieved for the current question
  /// stay in the higher-priority `found` block so `LocalBudget.fitNotes` keeps
  /// them first without repeating them in the volunteered block.
  String get _context {
    final retrievedIds = {for (final note in _retrievedNotes) note.id};
    final recent = (widget.focus != null || widget.scope != null)
        ? _notesContext
        : [
            for (final note in _volunteeredNotes)
              if (!retrievedIds.contains(note.id)) ?_contextLine(note),
          ].join('\n');
    return [
      if (recent.isNotEmpty) recent,
      if (_libraryStatsLine.isNotEmpty || _retrieved.isNotEmpty)
        [
          'Notes matching the latest question, best match first:',
          if (_libraryStatsLine.isNotEmpty) _libraryStatsLine,
          if (_retrieved.isNotEmpty) _retrieved,
        ].join('\n'),
      if (_tools.isNotEmpty) _tools,
    ].join('\n\n');
  }

  Future<void> _resolveCitations() async {
    final missing = <String>{
      for (final turn in _turns)
        if (turn.role == ChatRole.assistant)
          ...NexCitedReply.parse(turn.content).noteIds,
    }.where((id) => !_notes.containsKey(id));
    var changed = false;
    for (final id in missing) {
      try {
        final note = await widget.services.getById(id);
        if (note != null && note.deletedAt == null) {
          _notes[id] = note;
          changed = true;
        }
      } catch (_) {}
    }
    if (changed && mounted) _rebuild(() {});
  }

  Future<void> _openCited(Note note) => nexOpenNoteFromCollection(
    context,
    services: widget.services,
    preferences: widget.preferences,
    note: note,
  );
}
