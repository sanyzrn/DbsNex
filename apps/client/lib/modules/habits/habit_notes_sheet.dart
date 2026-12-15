import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_model.dart';
import 'habit_notes.dart';
import 'module.dart';

/// The day's note and photo sheet: opened from Today's note card on the
/// habit page or by tapping a day in the history. Saving writes the separate
/// `dayNote` record, leaving the check-in untouched.
Future<void> showHabitDayNoteSheet(
  BuildContext context, {
  required NexModuleStore store,
  required Habit habit,
  required String day,
  HabitDayNote? note,
}) => nexShowSheet<void>(
  context: context,
  builder: (_) =>
      _DayNoteSheet(store: store, habit: habit, day: day, note: note),
);

class _DayNoteSheet extends StatefulWidget {
  const _DayNoteSheet({
    required this.store,
    required this.habit,
    required this.day,
    required this.note,
  });

  final NexModuleStore store;
  final Habit habit;
  final String day;
  final HabitDayNote? note;

  @override
  State<_DayNoteSheet> createState() => _DayNoteSheetState();
}

class _DayNoteSheetState extends State<_DayNoteSheet> {
  late final TextEditingController _note;
  late String _photo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: widget.note?.note ?? '');
    _photo = widget.note?.photo ?? '';
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String get _dateLabel {
    final civil = civilOfKey(widget.day);
    return civil == null ? widget.day : nexModuleDateLabel(context, civil);
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final strings = habitsStrings;
    final saved = strings(context, 'noteSaved');
    final failed = strings(context, 'saveError');
    try {
      await saveHabitDayNote(
        widget.store,
        widget.habit.id,
        widget.day,
        note: _note.text,
        photo: _photo,
      );
      if (!mounted) return;
      final host = NexBannerHost.of(context);
      Navigator.of(context).pop();
      host?.show(message: saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      nexShowBanner(context, message: failed, kind: NexBannerKind.failed);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    setState(() => _busy = true);
    final strings = habitsStrings;
    final deleted = strings(context, 'noteDeleted');
    final failed = strings(context, 'saveError');
    final host = NexBannerHost.of(context);
    final undoLabel = AppLocalizations.of(context).undo;
    try {
      final id = HabitDayNote.idFor(widget.habit.id, widget.day);
      final old = await widget.store.get(habitDayNoteKind, id);
      await widget.store.delete(habitDayNoteKind, id);
      if (!mounted) return;
      Navigator.of(context).pop();
      host?.show(
        message: deleted,
        actionLabel: undoLabel,
        onAction: () => unawaited(
          (old == null
                  ? widget.store.delete(habitDayNoteKind, id)
                  : widget.store.put(habitDayNoteKind, id, old))
              .catchError((Object _) {
                host.show(kind: NexBannerKind.failed, message: failed);
              }),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      nexShowBanner(context, message: failed, kind: NexBannerKind.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final hasSaved = widget.note != null && !widget.note!.isEmpty;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings(context, 'noteSheetTitle', {'date': _dateLabel}),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            widget.habit.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          NexAutoDirection(
            controller: _note,
            builder: (context, _) => TextField(
              key: const ValueKey('habit-note-field'),
              controller: _note,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: strings(context, 'noteFieldLabel'),
                hintText: strings(context, 'noteFieldHint'),
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          Text(
            strings(context, 'photoLabel'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.xs),
          NexModulePhotoField(
            store: widget.store,
            reference: _photo,
            onChanged: (value) => setState(() => _photo = value),
            fieldKey: 'habit-note-photo',
            galleryLabel: strings(context, 'photoAddGallery'),
            cameraLabel: strings(context, 'photoAddCamera'),
            removeLabel: strings(context, 'photoRemove'),
            openLabel: strings(context, 'photoOpen'),
            missingLabel: strings(context, 'photoMissing'),
          ),
          const SizedBox(height: NexSpacing.lg),
          FilledButton(
            key: const ValueKey('habit-note-save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _busy ? null : () => unawaited(_save()),
            child: Text(strings(context, 'noteSave')),
          ),
          if (hasSaved) ...[
            const SizedBox(height: NexSpacing.xs),
            TextButton.icon(
              key: const ValueKey('habit-note-delete'),
              onPressed: _busy ? null : () => unawaited(_delete()),
              icon: const Icon(Icons.delete_outline),
              label: Text(strings(context, 'noteDelete')),
            ),
          ],
          const SizedBox(height: NexSpacing.sm),
        ],
      ),
    );
  }
}
