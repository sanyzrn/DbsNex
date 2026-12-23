import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/nex_preferences.dart';
import '../../platform/nex_services.dart';
import '../../widgets/collection_page.dart';
import '../../widgets/nex_dialog.dart';
import '../note_detail_sheet.dart';

/// Opening a suggested or already-saved note uses the same detail and Undo
/// flow as the rest of the library. Re-read first in case the result went stale.
Future<bool> nexOpenArchiveNote(
  BuildContext context, {
  required NexServices services,
  required NexPreferences? preferences,
  required String id,
  String? expectedUrl,
}) async {
  final note = await services.getById(id);
  if (note == null ||
      (expectedUrl != null && note.linkUrl != expectedUrl) ||
      !context.mounted) {
    return false;
  }
  final details = NoteDetailSheet(
    services: services,
    preferences: preferences,
    noteId: id,
    initialNote: note,
  );
  final result = await nexShowNoteDepthSheet<DetailResult>(
    context: context,
    builder: (_) => details,
  );
  if (context.mounted && result == DetailResult.deleted) {
    await nexDeleteNoteWithUndo(
      context,
      services: services,
      preferences: preferences,
      note: note,
    );
  }
  return true;
}

/// Kept off the reading path. Only a non-empty result draws a section.
class NexRelatedArchive extends StatefulWidget {
  const NexRelatedArchive({
    super.key,
    required this.services,
    required this.preferences,
    required this.title,
    required this.excerpt,
    required this.url,
    this.excludeId,
  });

  final NexServices services;
  final NexPreferences? preferences;
  final String title;
  final String excerpt;
  final String url;
  final String? excludeId;

  @override
  State<NexRelatedArchive> createState() => _NexRelatedArchiveState();
}

class _NexRelatedArchiveState extends State<NexRelatedArchive> {
  List<Note> _notes = const [];
  StreamSubscription<List<Note>>? _library;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _library = widget.services.libraryRefreshes.listen(
      (_) => unawaited(_load()),
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_library?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    final epoch = ++_generation;
    try {
      final notes = await widget.services.worker.relatedArchiveNotes(
        title: widget.title,
        excerpt: widget.excerpt,
        url: widget.url,
        excludeId: widget.excludeId,
      );
      if (mounted && epoch == _generation && !nexSameNotes(_notes, notes)) {
        setState(() => _notes = notes);
      }
    } catch (_) {
      // Keep the last shown suggestions if the library is closing.
    }
  }

  @override
  void didUpdateWidget(NexRelatedArchive oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services != widget.services) {
      unawaited(_library?.cancel());
      _library = widget.services.libraryRefreshes.listen(
        (_) => unawaited(_load()),
      );
    }
    if (oldWidget.services != widget.services ||
        oldWidget.title != widget.title ||
        oldWidget.excerpt != widget.excerpt ||
        oldWidget.url != widget.url ||
        oldWidget.excludeId != widget.excludeId) {
      unawaited(_load());
    }
  }

  Future<void> _open(Note note) async {
    await nexOpenArchiveNote(
      context,
      services: widget.services,
      preferences: widget.preferences,
      id: note.id,
    );
    if (mounted) await _load();
  }

  String _titleFor(Note note, AppLocalizations l10n) {
    final display = note.displayText?.trim();
    if (display != null && display.isNotEmpty) return display;
    return nexNoteHeadline(note, l10n);
  }

  @override
  Widget build(BuildContext context) {
    if (_notes.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const ValueKey('related-archive'),
      padding: const EdgeInsets.only(top: NexSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            headingLevel: 2,
            child: Text(
              l10n.followingRelated,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          for (final note in _notes)
            Builder(
              builder: (context) {
                final title = _titleFor(note, l10n);
                return NexCollectionTile(
                  key: ValueKey('related-note-${note.id}'),
                  margin: const EdgeInsets.only(bottom: NexSpacing.sm),
                  leading: NexNoteKindSquare(type: note.type),
                  title: Text(
                    title,
                    textDirection: nexDominantDirectionOf(title),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => unawaited(_open(note)),
                );
              },
            ),
        ],
      ),
    );
  }
}
