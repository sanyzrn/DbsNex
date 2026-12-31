part of '../ai_chat_sheet.dart';

/// Whether a batch contains sensitive actions whose exact affected counts must
/// be loaded before enabling confirmation and revalidated before execution.
bool _needsSensitiveMeta(List<AssistantAction> actions) => actions.any(
  (a) =>
      a.kind == AssistantActionKind.deleteTag ||
      a.kind == AssistantActionKind.mergeTag ||
      a.kind == AssistantActionKind.deleteFolder,
);

/// Snapshot of live counts and folder metadata shown on `_ActionCard`.
@immutable
class _PendingImpact {
  const _PendingImpact({
    required this.ready,
    required this.failed,
    this.tagCounts = const {},
    this.folderIndex,
    this.confirmedFolders = const {},
    this.waiting = const [],
  });

  final bool ready;
  final bool failed;

  /// Lowercased tag name -> live note count for every existing tag. An absent
  /// key means the tag does not exist (never assumed to be 0).
  final Map<String, int> tagCounts;

  final FolderIndex? folderIndex;

  /// Lowercased `action.folderName` -> exact [HomeFolder] snapshot shown on
  /// the confirmation card.
  final Map<String, HomeFolder> confirmedFolders;

  final List<ScheduledNote> waiting;

  _PendingImpact copyWith({
    bool? ready,
    bool? failed,
    Map<String, int>? tagCounts,
    FolderIndex? folderIndex,
    Map<String, HomeFolder>? confirmedFolders,
    List<ScheduledNote>? waiting,
  }) => _PendingImpact(
    ready: ready ?? this.ready,
    failed: failed ?? this.failed,
    tagCounts: tagCounts ?? this.tagCounts,
    folderIndex: folderIndex ?? this.folderIndex,
    confirmedFolders: confirmedFolders ?? this.confirmedFolders,
    waiting: waiting ?? this.waiting,
  );
}

/// Confirmation card shown before executing any assistant write or unrequested
/// read. Sensitive actions (`delete_tag`, `merge_tag`, `delete_folder`) keep
/// confirmation disabled until live affected counts are loaded.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.solar,
    required this.persian,
    required this.actions,
    required this.notes,
    required this.impact,
    required this.onApply,
    required this.onDismiss,
    required this.onDismissIndices,
    this.onRetryImpact,
  });

  final bool solar, persian;
  final List<AssistantAction> actions;
  final Map<String, Note> notes;
  final _PendingImpact impact;
  final VoidCallback onApply;
  final VoidCallback onDismiss;
  final ValueChanged<List<int>> onDismissIndices;
  final VoidCallback? onRetryImpact;

  bool get _hasSensitive => _needsSensitiveMeta(actions);

  bool _missingTarget(AssistantAction action) {
    if (!_hasSensitive || !impact.ready || impact.failed) return false;
    return switch (action.kind) {
      AssistantActionKind.deleteTag => !impact.tagCounts.containsKey(
        action.tagName!.toLowerCase(),
      ),
      AssistantActionKind.mergeTag =>
        !impact.tagCounts.containsKey(action.tagName!.toLowerCase()) ||
            !impact.tagCounts.containsKey(action.text!.toLowerCase()),
      AssistantActionKind.deleteFolder => !impact.confirmedFolders.containsKey(
        action.folderName!.toLowerCase(),
      ),
      _ => false,
    };
  }

  bool get _canConfirm {
    if (!_hasSensitive) return true;
    if (!impact.ready || impact.failed) return false;
    return !actions.any(_missingTarget);
  }

  String _question(AppLocalizations l10n, AssistantAction action) {
    final folderIndex = impact.folderIndex ?? FolderIndex.empty;
    return switch (action.kind) {
      AssistantActionKind.create =>
        action.deliverAt != null
            ? l10n.assistantConfirmCreateScheduled(
                _whenLabel(action.deliverAt!),
              )
            : l10n.assistantConfirmCreate,
      AssistantActionKind.edit => l10n.assistantConfirmEdit,
      AssistantActionKind.append => l10n.assistantConfirmAppend,
      AssistantActionKind.caption =>
        action.text == null
            ? l10n.assistantConfirmClearCaption
            : l10n.assistantConfirmCaption,
      AssistantActionKind.emoji =>
        action.emoji == null
            ? l10n.assistantConfirmClearEmoji
            : l10n.assistantConfirmEmoji(action.emoji!),
      AssistantActionKind.delete => l10n.assistantConfirmDelete,
      AssistantActionKind.archive =>
        action.at == null
            ? l10n.assistantConfirmArchive
            : l10n.assistantConfirmArchiveUntil(_whenLabel(action.at!)),
      AssistantActionKind.unarchive => l10n.assistantConfirmUnarchive,
      AssistantActionKind.schedule => l10n.assistantConfirmSchedule(
        _whenLabel(action.at!),
      ),
      AssistantActionKind.sendNow => l10n.assistantConfirmSendNow,
      AssistantActionKind.discardScheduled =>
        l10n.assistantConfirmDiscardScheduled,
      AssistantActionKind.tag => l10n.assistantConfirmTags,
      AssistantActionKind.merge => l10n.assistantConfirmMerge,
      AssistantActionKind.toChecklist => l10n.assistantConfirmChecklist,
      AssistantActionKind.check =>
        action.flag == false
            ? l10n.assistantConfirmUncheck
            : l10n.assistantConfirmCheck,
      AssistantActionKind.setting => l10n.assistantConfirmSetting,
      AssistantActionKind.remind =>
        action.at == null
            ? l10n.assistantConfirmRemindClear
            : l10n.assistantConfirmRemind,
      AssistantActionKind.pin =>
        (action.flag ?? true)
            ? l10n.assistantConfirmPin
            : l10n.assistantConfirmUnpin,
      AssistantActionKind.title =>
        action.text == null
            ? l10n.assistantConfirmTitleClear
            : l10n.assistantConfirmTitle,
      AssistantActionKind.restore => l10n.assistantConfirmRestore,
      AssistantActionKind.folder =>
        _resolveFolder(folderIndex, action.folderName!) == null
            ? l10n.assistantConfirmCreateFolder(
                _clampFolderName(action.folderName!),
              )
            : l10n.assistantConfirmFolder(
                _resolveFolder(folderIndex, action.folderName!)!.name,
              ),
      AssistantActionKind.unfolder => l10n.assistantConfirmUnfolder,
      AssistantActionKind.renameFolder => l10n.assistantConfirmRenameFolder(
        action.folderName!,
        _clampFolderName(action.text!),
      ),
      AssistantActionKind.pinFolder =>
        (action.flag ?? true)
            ? l10n.assistantConfirmPinFolder(action.folderName!)
            : l10n.assistantConfirmUnpinFolder(action.folderName!),
      AssistantActionKind.deleteFolder => _deleteFolderQuestion(l10n, action),
      AssistantActionKind.renameTag => l10n.assistantConfirmRenameTag,
      AssistantActionKind.tagColor => l10n.assistantConfirmTagColor,
      AssistantActionKind.deleteTag => _deleteTagQuestion(l10n, action),
      AssistantActionKind.mergeTag => _mergeTagQuestion(l10n, action),
      AssistantActionKind.commitment => l10n.assistantConfirmCommitment,
      AssistantActionKind.commitmentMet => l10n.assistantConfirmCommitmentMet,
      AssistantActionKind.commitmentSkip => l10n.assistantConfirmCommitmentSkip(
        action.commitmentName!,
      ),
      AssistantActionKind.commitmentSnooze =>
        l10n.assistantConfirmCommitmentSnooze(
          action.commitmentName!,
          _whenLabel(action.at!),
        ),
      AssistantActionKind.commitmentPause =>
        (action.flag ?? true)
            ? l10n.assistantConfirmCommitmentPause(action.commitmentName!)
            : l10n.assistantConfirmCommitmentResume(action.commitmentName!),
      AssistantActionKind.commitmentDelete =>
        l10n.assistantConfirmCommitmentDelete,
      AssistantActionKind.thread => l10n.assistantConfirmThread,
      AssistantActionKind.threadRemove => l10n.assistantConfirmThreadRemove(
        action.threadName!,
      ),
      AssistantActionKind.threadRename => l10n.assistantConfirmThreadRename(
        action.threadName!,
        action.text!,
      ),
      AssistantActionKind.threadDelete => l10n.assistantConfirmThreadDelete(
        action.threadName!,
      ),
      AssistantActionKind.search =>
        action.folderName != null
            ? l10n.assistantConfirmSearchFolder(action.folderName!)
            : l10n.assistantConfirmSearch,
      AssistantActionKind.folders => l10n.assistantConfirmFolders,
      AssistantActionKind.archived => l10n.assistantConfirmArchived,
      AssistantActionKind.scheduled => l10n.assistantConfirmScheduled,
      AssistantActionKind.deleted => l10n.assistantConfirmDeleted,
      AssistantActionKind.commitments => l10n.assistantConfirmCommitments,
      AssistantActionKind.threads ||
      AssistantActionKind.cycle ||
      AssistantActionKind.tags => '',
    };
  }

  String _sensitiveStatus(AppLocalizations l10n) => impact.failed
      ? l10n.assistantImpactLoadFailed
      : l10n.assistantCheckingImpact;

  String _deleteTagQuestion(AppLocalizations l10n, AssistantAction action) {
    if (!impact.ready || impact.failed) return _sensitiveStatus(l10n);
    final count = impact.tagCounts[action.tagName!.toLowerCase()];
    if (count == null) return l10n.assistantTargetMissing;
    return l10n.assistantConfirmDeleteTag(action.tagName!, count);
  }

  String _mergeTagQuestion(AppLocalizations l10n, AssistantAction action) {
    if (!impact.ready || impact.failed) return _sensitiveStatus(l10n);
    final count = impact.tagCounts[action.tagName!.toLowerCase()];
    final hasTarget = impact.tagCounts.containsKey(action.text!.toLowerCase());
    if (count == null || !hasTarget) return l10n.assistantTargetMissing;
    return l10n.assistantConfirmMergeTag(action.tagName!, action.text!, count);
  }

  String _deleteFolderQuestion(AppLocalizations l10n, AssistantAction action) {
    if (!impact.ready || impact.failed) return _sensitiveStatus(l10n);
    final folder = impact.confirmedFolders[action.folderName!.toLowerCase()];
    if (folder == null) return l10n.assistantTargetMissing;
    return (action.flag ?? false)
        ? l10n.assistantConfirmDeleteFolderTrash(
            folder.name,
            folder.members.length,
          )
        : l10n.assistantConfirmDeleteFolderKeep(
            folder.name,
            folder.members.length,
          );
  }

  String _detail(AppLocalizations l10n, AssistantAction action) {
    String when(DateTime at, NoteRepeat repeat, {bool clears = false}) => [
      '⏰ ${_whenLabel(at)}',
      if (repeat != NoteRepeat.once) nexRepeatLabel(l10n, repeat),
      if (clears) l10n.assistantReminderClearsHint,
      if (repeat == NoteRepeat.once && !at.isAfter(DateTime.now()))
        l10n.assistantReminderPast,
    ].join(' · ');

    switch (action.kind) {
      case AssistantActionKind.create:
        return [
          ?action.title,
          action.text ?? action.items.join('\n'),
          if (action.addTags.isNotEmpty)
            [for (final tag in action.addTags) '+$tag'].join('  '),
          if (action.folderName case final folder?)
            l10n.assistantCreateWithFolder(_clampFolderName(folder)),
          if (action.at case final at?)
            when(at, action.repeat, clears: action.clears),
        ].where((line) => line.isNotEmpty).join('\n');
      case AssistantActionKind.edit ||
          AssistantActionKind.append ||
          AssistantActionKind.caption ||
          AssistantActionKind.merge ||
          AssistantActionKind.toChecklist:
        return action.text ?? '';
      case AssistantActionKind.schedule:
        final noteId = action.noteId;
        final isWaiting =
            noteId != null && impact.waiting.any((item) => item.id == noteId);
        final existing = noteId == null ? null : notes[noteId.toLowerCase()];
        final losesMeta =
            existing != null &&
            !isWaiting &&
            (existing.pinnedAt != null || existing.dueAt != null);
        return [
          ?action.text,
          if (!action.at!.isAfter(DateTime.now())) l10n.assistantReminderPast,
          if (losesMeta) l10n.assistantScheduleSideEffectNote,
        ].join('\n');
      case AssistantActionKind.deleteFolder:
        if (!impact.ready || impact.failed || !(action.flag ?? false)) {
          return '';
        }
        final folder =
            impact.confirmedFolders[action.folderName!.toLowerCase()];
        if (folder == null || (folder.archived == 0 && folder.scheduled == 0)) {
          return '';
        }
        String digit(int n) => nexDigits('$n', persian: persian);
        return l10n.homeFolderTrashSummary(
          digit(folder.members.length),
          digit(folder.archived),
          digit(folder.scheduled),
        );
      case AssistantActionKind.deleteTag:
        return (!impact.ready || impact.failed) ? '#${action.tagName}' : '';
      case AssistantActionKind.mergeTag:
        return (!impact.ready || impact.failed)
            ? '#${action.tagName} → #${action.text}'
            : '';
      case AssistantActionKind.tag:
        return [
          for (final tag in action.addTags) '+$tag',
          for (final tag in action.removeTags) '−$tag',
        ].join('  ');
      case AssistantActionKind.setting:
        return '${_assistantSettingName(l10n, action.settingKey)}: '
            '${_assistantSettingValue(l10n, action.settingKey, action.settingValue, persian: persian)}';
      case AssistantActionKind.remind:
        return action.at == null
            ? ''
            : when(action.at!, action.repeat, clears: action.clears);
      case AssistantActionKind.title:
        return action.text ?? '';
      case AssistantActionKind.renameTag:
        return '${action.tagName} → ${action.text}';
      case AssistantActionKind.tagColor:
        return '${action.tagName} → ${action.text ?? l10n.defaultColor}';
      case AssistantActionKind.commitment:
        return [
          action.commitmentName ?? '',
          if (action.cadence case final cadence?)
            nexCadenceLabel(l10n, cadence, action.every ?? 1),
          if (action.at case final at?) _whenLabel(at),
        ].where((part) => part.isNotEmpty).join(' · ');
      case AssistantActionKind.commitmentMet ||
          AssistantActionKind.commitmentDelete:
        return action.commitmentName ?? '';
      case AssistantActionKind.thread:
        return action.threadName ?? '';
      case AssistantActionKind.search:
        return action.folderName != null
            ? ''
            : _quoted(action.text ?? action.tagName ?? action.threadName ?? '');
      default:
        return '';
    }
  }

  List<String> _noteLabels(AppLocalizations l10n, AssistantAction action) {
    final ids = action.kind == AssistantActionKind.create
        ? const <String>[]
        : action.noteTargets;
    final labels = <String>[];
    for (final id in ids) {
      if (notes[id.toLowerCase()] case final note?) {
        labels.add(_Grounding._label(note, l10n));
      } else {
        final scheduled = impact.waiting
            .where((item) => item.id == id)
            .firstOrNull;
        if (scheduled != null) {
          labels.add(scheduled.content.split('\n').first.trim());
        }
      }
    }
    return labels;
  }

  List<
    ({
      String question,
      String detail,
      int count,
      List<String> notes,
      List<int> indices,
    })
  >
  _lines(AppLocalizations l10n) {
    final lines =
        <
          ({
            String question,
            String detail,
            int count,
            List<String> notes,
            List<int> indices,
          })
        >[];
    for (var i = 0; i < actions.length; i++) {
      final action = actions[i];
      final question = _question(l10n, action);
      final detail = _detail(l10n, action);
      final labels = _noteLabels(l10n, action);
      if (lines.isNotEmpty &&
          lines.last.question == question &&
          lines.last.detail == detail) {
        final last = lines.removeLast();
        lines.add((
          question: question,
          detail: detail,
          count: last.count + 1,
          notes: [...last.notes, ...labels],
          indices: [...last.indices, i],
        ));
      } else {
        lines.add((
          question: question,
          detail: detail,
          count: 1,
          notes: labels,
          indices: [i],
        ));
      }
    }
    return lines;
  }

  String _whenLabel(DateTime when) =>
      nexDisplayDate(when, solar: solar, persian: persian, time: true);

  String _quoted(String text) => persian ? '«$text»' : '“$text”';

  String _noteList(AppLocalizations l10n, List<String> labels) {
    const shown = 3;
    String clip(String label) =>
        label.length > 40 ? '${label.substring(0, 39)}…' : label;
    return [
      for (final label in labels.take(shown)) _quoted(clip(label)),
      if (labels.length > shown) l10n.assistantMoreNotes(labels.length - shown),
    ].join(persian ? '، ' : ', ');
  }

  static bool _isDestructive(AssistantAction action) =>
      action.kind == AssistantActionKind.delete ||
      action.kind == AssistantActionKind.merge ||
      action.kind == AssistantActionKind.discardScheduled ||
      action.kind == AssistantActionKind.deleteTag ||
      action.kind == AssistantActionKind.commitmentDelete ||
      (action.kind == AssistantActionKind.deleteFolder &&
          (action.flag ?? false));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final destructive = actions.any(_isDestructive);
    final accent = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    final lines = _lines(l10n);
    final canDismissLine = lines.length >= 2;
    final canConfirm = _canConfirm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        0,
        NexSpacing.md,
        NexSpacing.sm,
      ),
      child: NexSurface(
        padding: const EdgeInsets.all(NexSpacing.md),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        border: BorderSide(color: accent.withValues(alpha: 0.5)),
        color: accent.withValues(alpha: 0.06),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.3,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final line in lines) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                line.count > 1
                                    ? '${line.question}  '
                                          '×${nexDigits('${line.count}', persian: persian)}'
                                    : line.question,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (canDismissLine)
                              IconButton(
                                tooltip: l10n.assistantActionCardDismissLine,
                                visualDensity: VisualDensity.compact,
                                iconSize: 16,
                                onPressed: () => onDismissIndices(line.indices),
                                icon: const Icon(Icons.close),
                              ),
                          ],
                        ),
                        if (line.notes.isNotEmpty) ...[
                          const SizedBox(height: NexSpacing.xs),
                          Text(
                            _noteList(l10n, line.notes),
                            style: theme.textTheme.bodySmall,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (line.detail case final detail
                            when detail.isNotEmpty) ...[
                          const SizedBox(height: NexSpacing.xs),
                          Text(
                            detail,
                            style: theme.textTheme.bodySmall,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            textDirection: nexDirectionOf(detail),
                            textAlign: TextAlign.start,
                          ),
                        ],
                        const SizedBox(height: NexSpacing.sm),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_hasSensitive && impact.failed && onRetryImpact != null)
                  TextButton(onPressed: onRetryImpact, child: Text(l10n.retry)),
                TextButton(onPressed: onDismiss, child: Text(l10n.cancel)),
                const SizedBox(width: NexSpacing.sm),
                FilledButton(
                  onPressed: canConfirm ? onApply : null,
                  style: destructive
                      ? FilledButton.styleFrom(backgroundColor: accent)
                      : null,
                  child: Text(l10n.assistantApply),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
