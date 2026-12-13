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
  final result = await nexShowSheet<DetailResult>(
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
  late Future<List<Note>> _notes = _load();

  Future<List<Note>> _load() => widget.services.worker.relatedArchiveNotes(
    title: widget.title,
    excerpt: widget.excerpt,
    url: widget.url,
    excludeId: widget.excludeId,
  );

  @override
  void didUpdateWidget(NexRelatedArchive oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services != widget.services ||
        oldWidget.title != widget.title ||
        oldWidget.excerpt != widget.excerpt ||
        oldWidget.url != widget.url ||
        oldWidget.excludeId != widget.excludeId) {
      _notes = _load();
    }
  }

  Future<void> _open(Note note) async {
    await nexOpenArchiveNote(
      context,
      services: widget.services,
      preferences: widget.preferences,
      id: note.id,
    );
    if (!mounted) return;
    final updated = _load();
    setState(() {
      _notes = updated;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<Note>>(
      future: _notes,
      builder: (context, snapshot) {
        final notes = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done ||
            notes == null ||
            notes.isEmpty) {
          return const SizedBox.shrink();
        }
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
              for (final note in notes) ...[
                const SizedBox(height: NexSpacing.sm),
                NexCollectionTile(
                  key: ValueKey('related-note-${note.id}'),
                  leading: NexNoteKindSquare(type: note.type),
                  title: Text(
                    nexNoteHeadline(note, l10n),
                    textDirection: nexDominantDirectionOf(
                      nexNoteHeadline(note, l10n),
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => unawaited(_open(note)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
