part of '../note_detail_sheet.dart';

extension _DetailFrame on _NoteDetailSheetState {
  List<Widget> _detailHeader(
    BuildContext context,
    Note note,
    AppLocalizations l10n, {
    required bool archived,
  }) => [
    // The type and when it was captured, on one line.
    //
    // The date used to be on the timeline card and the time was
    // nowhere except behind the Details button — so the card
    // carried the half nobody needed at a glance and hid the
    // half you go looking for. It is the other way round now:
    // the card is clean, and this is where you find out when.
    //
    // A wrap, so at the largest text sizes the time moves under
    // the type instead of running off the edge.
    //
    // The type is a chip in its own colour — the colour its
    // card's square wears on the timeline, so the sheet reads
    // as that card opened — and the date has its month in
    // words and stops at the minute; the seconds are in
    // Details for whoever needs them.
    _DetailHeading(
      note: note,
      when: nexReadableDate(
        note.createdAt,
        solar: widget.services.solarCalendar,
        persian: Localizations.localeOf(context).languageCode == 'fa',
        time: true,
      ),
    ),
    if (note.dueAt case final due?)
      Padding(
        key: const ValueKey('detail-reminder-when'),
        padding: const EdgeInsets.only(top: NexSpacing.xs),
        child: InkWell(
          onTap: NexReminders.supported ? _pickReminder : null,
          borderRadius: BorderRadius.circular(NexRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.notifications_none,
                  size: 15,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: NexSpacing.xs),
                Expanded(
                  child: Text(
                    '${l10n.detailsReminder}: '
                    '${nexDueCardDescription(context, due, note.dueRepeat, solarCalendar: widget.services.solarCalendar)}'
                    '${note.dueClears ? ' · ${l10n.remindClearsOnCard}' : ''}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    if (archived)
      _ArchivedStrip(note: note, solar: widget.services.solarCalendar),
    const SizedBox(height: NexSpacing.md),
  ];

  Widget _deferredDetailScroll(
    BuildContext context,
    Note note,
    AppLocalizations l10n, {
    required bool archived,
    required double screenHeight,
  }) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(
      NexSpacing.md,
      NexSpacing.sm,
      NexSpacing.md,
      NexSpacing.md,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._detailHeader(context, note, l10n, archived: archived),
        _DeferredDetailPlaceholder(
          key: const ValueKey('detail-deferred-placeholder'),
          height: _estimatedDeferredBodyHeight(note, screenHeight),
        ),
      ],
    ),
  );

  Widget _detailScroll(
    BuildContext context,
    Note note,
    AppLocalizations l10n, {
    required bool archived,
    required NexCodeSnippet? snippet,
    required bool mediaExists,
    required int mediaBytes,
  }) {
    const contentPadding = EdgeInsets.fromLTRB(
      NexSpacing.md,
      NexSpacing.sm,
      NexSpacing.md,
      NexSpacing.md,
    );
    final header = _detailHeader(context, note, l10n, archived: archived);
    final groupEmptyActions = snippet == null && !archived && _canAttach(note);
    final showCaptionAction =
        groupEmptyActions && (note.caption?.trim().isEmpty ?? true);
    final attachAction = _attachChip(note, l10n);
    final captionAction = showCaptionAction
        ? NexChip(
            key: const ValueKey('detail-caption-add'),
            avatar: const Icon(Icons.notes_rounded, size: 16),
            label: Text(l10n.caption),
            tooltip: l10n.addCaption,
            onPressed: _editCaption,
          )
        : null;
    final hasTags = note.tags.isNotEmpty;
    final canAddTag = note.tags.length < nexMaxTagsPerNote;
    final tagAction = hasTags
        ? NexChip(
            key: const ValueKey('detail-add-another-tag'),
            label: const Icon(Icons.add, size: 16),
            tooltip: l10n.addTag,
            onPressed: canAddTag ? _addTag : null,
          )
        : NexChip(
            avatar: const Icon(Icons.add, size: 16),
            label: Text(l10n.tag),
            onPressed: canAddTag ? _addTag : null,
          );
    final filledTagRow = <Widget>[
      for (final tag in note.tags)
        TagChip(
          tag: tag,
          strings: nexCardStrings(context),
          onRemove: archived ? null : () => unawaited(_removeTag(note, tag)),
        ),
      if (!archived &&
          canAddTag &&
          (!groupEmptyActions || note.tags.isNotEmpty))
        tagAction,
      if (!groupEmptyActions) ?attachAction,
      // Threads stay with the tags, never in the empty-actions row.
      for (final thread in _threads)
        NexChip(
          avatar: const Icon(Icons.timeline_outlined, size: 16),
          label: Text(thread.name, textDirection: nexDirectionOf(thread.name)),
          onPressed: () => unawaited(_openThread(thread)),
        ),
    ];
    final emptyActions = <Widget>[
      if (groupEmptyActions) ...[
        ?captionAction,
        if (note.tags.isEmpty) tagAction,
        ?attachAction,
      ],
    ];
    final metadata = <Widget>[
      ..._attachmentStrip(context, note, l10n),
      const SizedBox(height: NexSpacing.md),
      if (hasTags) ...[
        Text(l10n.tags, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: NexSpacing.xs),
      ],
      if (filledTagRow.isNotEmpty)
        Wrap(spacing: NexSpacing.xs, children: filledTagRow),
      if (emptyActions.isNotEmpty) ...[
        if (filledTagRow.isNotEmpty) const SizedBox(height: NexSpacing.xs),
        if (emptyActions.length == 3)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _EmptyDetailActions(children: emptyActions),
          )
        else
          Wrap(spacing: NexSpacing.xs, children: emptyActions),
      ],
    ];
    final footer = <Widget>[
      if (snippet == null && note.type == NoteType.text)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: _noteBodyInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: metadata,
          ),
        )
      else
        ...metadata,
      // Nothing to ask of a note put away (2.3.3): the AI
      // workspace comes back with the note.
      if (!archived) _aiPanel(note, l10n),
    ];
    return snippet == null
        ? SingleChildScrollView(
            padding: contentPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...header,
                ..._typeBody(
                  context,
                  note,
                  l10n,
                  showCaption: !showCaptionAction,
                  mediaExists: mediaExists,
                  mediaBytes: mediaBytes,
                ),
                ...footer,
              ],
            ),
          )
        : _snippetScroll(
            context,
            note,
            snippet,
            l10n,
            contentPadding,
            header,
            footer,
          );
  }
}

/// Keep the three empty-state actions close together. Give each a ceiling,
/// not a fixed width, so short labels don't leave gaps between their chips.
class _EmptyDetailActions extends StatelessWidget {
  const _EmptyDetailActions({required this.children});

  final List<Widget> children;

  Widget _singleRow(BuildContext context) => ChipTheme(
    // The default avatar reserves a full chip-height slot for a 16dp
    // icon, which clips the English label in equal-width cells.
    data: ChipTheme.of(context).copyWith(
      avatarBoxConstraints: const BoxConstraints.tightFor(width: 16),
      labelPadding: const EdgeInsets.symmetric(horizontal: NexSpacing.xs),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 7 * nexMinTapTarget),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: NexSpacing.xs),
            Flexible(child: child),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (scale > 1.3) {
      return Wrap(spacing: NexSpacing.xs, children: children);
    }
    // Skip LayoutBuilder on normal phone widths so chips inflate during build
    // rather than inside flushLayout() on the sheet's opening frame.
    if (!NexDesktopScope.isDesktop(context) &&
        MediaQuery.sizeOf(context).width >= 320) {
      return _singleRow(context);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 5 * nexMinTapTarget + NexSpacing.sm) {
          return Wrap(spacing: NexSpacing.xs, children: children);
        }
        return _singleRow(context);
      },
    );
  }
}

/// Keeps the note's own primary actions visible when available. Secondary note actions
/// live in the More menu; AI has its own workspace below the content.
class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.groups});

  final List<List<_DetailAction>> groups;

  @override
  Widget build(BuildContext context) {
    final all = groups.expand((group) => group).toList();
    // The short toolbar takes the three highest-ranked actions — the ones
    // the note's own kind is opened to do: a link's Open, a file's Open, a
    // text's Edit, and Share and Copy after them. Finding them by comparing
    // translated labels and icon codes is why a link's Open — the one thing
    // a link is for — always fell into More: its icon was never one the
    // picker looked for, in any language.
    final ranked =
        <({int rank, int at, _DetailAction action})>[
          for (final (at, action) in all.indexed)
            if (action.primaryRank < _DetailAction.unranked)
              (rank: action.primaryRank, at: at, action: action),
        ]..sort(
          (a, b) => a.rank == b.rank
              ? a.at.compareTo(b.at)
              : a.rank.compareTo(b.rank),
        );
    final visible = [for (final each in ranked.take(3)) each.action];
    final remaining = all.where((action) => !visible.contains(action)).toList();
    final actions = <Widget>[
      ...visible,
      if (remaining.isNotEmpty)
        Builder(
          builder: (anchor) => _DetailAction(
            icon: Icons.more_horiz,
            label: AppLocalizations.of(context).moreActions,
            onPressed: () => _showMore(anchor, remaining),
          ),
        ),
    ];
    final largeText = MediaQuery.textScalerOf(context).scale(12) >= 19;
    if (!largeText || actions.length <= 2) {
      return Row(
        children: [for (final action in actions) Expanded(child: action)],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 400) {
          return Wrap(
            children: [
              for (final action in actions)
                SizedBox(width: constraints.maxWidth / 2, child: action),
            ],
          );
        }
        return Row(
          children: [for (final action in actions) Expanded(child: action)],
        );
      },
    );
  }

  Future<void> _showMore(
    BuildContext context,
    List<_DetailAction> actions,
  ) async {
    final selected = await nexShowMenuAbove<_DetailAction>(
      context: context,
      items: [
        for (final action in actions)
          nexMenuItem(
            value: action,
            icon: action.icon,
            label: action.label,
            destructive: action.destructive,
            enabled: action.onPressed != null,
          ),
      ],
    );
    if (context.mounted) selected?.onPressed?.call();
  }
}

/// A labelled, thumb-sized action on the detail sheet's short toolbar.
class _DetailAction extends StatelessWidget {
  const _DetailAction({
    this.icon,
    this.glyph,
    required this.label,
    required this.onPressed,
    this.destructive = false,
    this.primaryRank = unranked,
  }) : assert(
         icon != null || glyph != null,
         'an action needs something to show',
       );

  /// Above this rank an action is a candidate for the sheet's short
  /// toolbar; at it, the action belongs to the More menu only.
  static const unranked = 4;

  /// Where this action stands when the short toolbar picks its three.
  ///
  /// The note's own kind decides what is primary: opening is what a link or
  /// a file is *for*, editing is what a text is opened to do — so those take
  /// the first slot, Share follows, and Copy or Save the third. Everything
  /// else is a setting or a rarity, and lives behind More.
  final int primaryRank;

  final IconData? icon;

  /// For the one action whose meaning no Material glyph carries. Rendered
  /// inside this row's own [IconTheme], so it is sized and coloured with the
  /// rest rather than having to be told twice.
  final Widget? glyph;

  final String label;
  final VoidCallback? onPressed;

  /// Delete's own colour: the row is otherwise neutral, and this is the one
  /// action here that cannot be undone by repeating it.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = onPressed == null
        ? theme.disabledColor
        : destructive
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    final labelColor = color;
    final largeText = MediaQuery.textScalerOf(context).scale(12) >= 19;
    return Tooltip(
      message: label,
      child: NexPress(
        enabled: onPressed != null,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            // The theme is for [glyph], which has no parameters of its own
            // to be told with; the [Icon] keeps being told directly, because
            // "is this one red" is a thing the tests read off the widget.
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (glyph != null)
                    IconTheme.merge(
                      data: IconThemeData(size: 22, color: color),
                      child: glyph!,
                    )
                  else
                    Icon(icon, size: 22, color: color),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    textAlign: largeText ? TextAlign.center : null,
                    maxLines: largeText ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: labelColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The top of a note: what kind it is, in its colour, and when it was made.
class _DetailHeading extends StatelessWidget {
  const _DetailHeading({required this.note, required this.when});

  final Note note;
  final String when;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final type = note.type.wireName;
    final tint = nexNoteTypeTint(type, scheme);
    // A wrap, so at the largest text sizes the time moves under the type
    // instead of running off the edge.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: NexSpacing.md,
      runSpacing: NexSpacing.xs,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: nexNoteTypeWash(type, scheme),
            borderRadius: BorderRadius.circular(NexRadius.pill),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                NexNoteCardGlyph(note, size: 16, color: tint),
                const SizedBox(width: 6),
                // The word in the page's ink; the colour is the glyph's and
                // the wash's. The accent itself on its own wash is under
                // 3:1 for text.
                Flexible(
                  child: Text(
                    note.snippetPreview != null
                        ? l10n.code
                        : l10n.noteType(type),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                if (note.pinnedAt != null) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.push_pin, size: 13, color: tint),
                ],
              ],
            ),
          ),
        ),
        // One run of text with the clock inside it, so at the largest sizes
        // it wraps rather than running off the sheet.
        Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(
                  Icons.schedule,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              TextSpan(text: ' $when'),
            ],
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Says why an archived note offers so little (2.3.3): it is read, not worked
/// on, until it is unarchived — and, when it has one, when it comes back.
class _ArchivedStrip extends StatelessWidget {
  const _ArchivedStrip({required this.note, required this.solar});

  final Note note;
  final bool solar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final hue = NexHue.amber.on(context);
    final until = note.setAsideUntil;
    return Padding(
      padding: const EdgeInsets.only(top: NexSpacing.sm),
      child: Container(
        key: const ValueKey('detail-archived'),
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.md,
          vertical: NexSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: hue.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(NexRadius.md),
        ),
        child: Row(
          children: [
            Icon(Icons.archive_outlined, size: 18, color: hue),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Text(
                until == null
                    ? l10n.archiveReadOnly
                    : '${l10n.archiveReadOnly} '
                          '${l10n.setAsideBackOn(nexReadableDate(until, solar: solar, persian: l10n.localeName == 'fa'))}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

double _estimatedDeferredBodyHeight(Note note, double screenHeight) {
  final cap = math.max(96.0, screenHeight * 0.42);
  final raw = switch (note.type) {
    NoteType.photo || NoteType.video || NoteType.file => 220.0,
    NoteType.voice => 112.0,
    NoteType.checklist => (note.checklistItems.length * 48.0).clamp(
      96.0,
      220.0,
    ),
    NoteType.text || NoteType.link => () {
      final length = (note.content ?? note.linkExcerpt ?? '').length;
      if (length <= 120) return 96.0;
      if (length <= 400) return 160.0;
      return 220.0;
    }(),
  };
  return raw.clamp(96.0, cap);
}

/// Lightweight placeholder shown during the opening animation when the
/// Smoothness lab's deferred loading mode is active.
class _DeferredDetailPlaceholder extends StatelessWidget {
  const _DeferredDetailPlaceholder({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final media = height >= 200;
    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (media) ...[
            const Expanded(child: NexSkeleton(height: 120)),
            const SizedBox(height: NexSpacing.sm),
          ] else ...[
            const NexSkeleton(height: 16),
            const SizedBox(height: NexSpacing.sm),
            const FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 0.78,
              child: NexSkeleton(height: 16),
            ),
            if (height >= 140) ...[
              const SizedBox(height: NexSpacing.sm),
              const FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 0.9,
                child: NexSkeleton(height: 16),
              ),
              const SizedBox(height: NexSpacing.sm),
              const FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 0.62,
                child: NexSkeleton(height: 16),
              ),
            ],
            const Spacer(),
          ],
          const FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 0.45,
            child: NexSkeleton(height: 24),
          ),
        ],
      ),
    );
  }
}
