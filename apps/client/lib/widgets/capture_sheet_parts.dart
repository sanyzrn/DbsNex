part of 'capture_sheet.dart';

/// The note type each kind is written as, for its colour and its glyph.
String _wire(CaptureKind kind) => switch (kind) {
  CaptureKind.note || CaptureKind.code => 'text',
  CaptureKind.checklist => 'checklist',
  CaptureKind.voice => 'voice',
  CaptureKind.link => 'link',
};

IconData _kindIcon(CaptureKind kind) => switch (kind) {
  CaptureKind.note => Icons.notes_outlined,
  CaptureKind.code => Icons.code,
  CaptureKind.voice => Icons.mic_none,
  CaptureKind.checklist => Icons.checklist_rtl_outlined,
  CaptureKind.link => Icons.link_outlined,
};

String _kindLabel(AppLocalizations l10n, CaptureKind kind) => switch (kind) {
  CaptureKind.note => l10n.captureKindNote,
  CaptureKind.code => l10n.code,
  CaptureKind.voice => l10n.voice,
  CaptureKind.checklist => l10n.checklist,
  CaptureKind.link => l10n.link,
};

/// What is being captured, chosen at the top of the sheet.
///
/// The ways of using the same text field. Media lives below it.
class _KindBar extends StatelessWidget {
  const _KindBar({
    required this.shown,
    required this.recording,
    required this.onSelect,
  });

  final CaptureKind shown;
  final bool recording;
  final ValueChanged<CaptureKind> onSelect;

  static const _order = [
    CaptureKind.note,
    CaptureKind.checklist,
    CaptureKind.link,
    CaptureKind.code,
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: AppLocalizations.of(context).captureKinds,
    // Keep every capture kind visible at larger text sizes.
    child: Wrap(
      children: [
        for (final kind in _order)
          _KindChip(
            kind: kind,
            selected: kind == shown,
            // While recording, only the recorder's own buttons decide.
            enabled: !recording,
            onTap: () => onSelect(kind),
          ),
      ],
    ),
  );
}

class _KindChip extends StatelessWidget {
  const _KindChip({
    required this.kind,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final CaptureKind kind;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = nexNoteTypeTint(_wire(kind), scheme);
    final label = _kindLabel(AppLocalizations.of(context), kind);
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The empty margin remains tappable, with the same tap feedback.
          // Only the visible capsule below owns ink and keyboard activation.
          onTap: enabled
              ? () {
                  unawaited(Feedback.forTap(context));
                  onTap();
                }
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: nexMinTapTarget,
              minHeight: nexMinTapTarget,
            ),
            child: Center(
              widthFactor: 1,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: selected ? 1 : 0),
                duration: NexMotion.of(context, NexMotion.morph),
                curve: NexMotion.moveCurve,
                builder: (context, t, _) {
                  final glyph = Color.lerp(
                    scheme.onSurfaceVariant,
                    tint,
                    t,
                  )!.withValues(alpha: enabled ? 1 : 0.38);
                  return Material(
                    type: MaterialType.transparency,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: enabled ? onTap : null,
                      customBorder: const StadiumBorder(),
                      // The outer target owns the full accessible tap area.
                      excludeFromSemantics: true,
                      child: Ink(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: NexSpacing.sm + NexSpacing.xs,
                          vertical: NexSpacing.sm,
                        ),
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: tint.withValues(alpha: 0.16 * t),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_kindIcon(kind), size: 20, color: glyph),
                            const SizedBox(width: NexSpacing.xs),
                            Flexible(
                              child: ExcludeSemantics(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: scheme.onSurface.withValues(
                                      alpha: enabled ? 1 : 0.38,
                                    ),
                                    // One weight for every chip: a bolder selected
                                    // label was wider, so the row jumped sideways the
                                    // instant a kind was tapped while its colour was
                                    // still fading in.
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The composer's height transition — and nothing at all with reduced
/// motion, where a zero-length `AnimatedSize` re-dirties itself inside its
/// own layout (Flutter's own assertion) as the box changes height.
class _ComposerSize extends StatelessWidget {
  const _ComposerSize({
    required this.duration,
    required this.child,
    this.curve = NexMotion.moveCurve,
  });

  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) => duration == Duration.zero
      ? child
      : AnimatedSize(
          duration: duration,
          curve: curve,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// The box the words are written in, in the colour of what they will be.
///
/// It changes colour as the kind does, and when the microphone is chosen
/// the field inside it gives way to the recorder — the box itself is what
/// turns into one, rather than a sheet rising over it.
class _ComposerBox extends StatelessWidget {
  const _ComposerBox({
    required this.kind,
    required this.textField,
    required this.child,
  });

  final CaptureKind kind;
  final bool textField;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = nexNoteTypeTint(_wire(kind), scheme);
    final dark = scheme.brightness == Brightness.dark;
    final morph = NexMotion.of(context, NexMotion.morph);
    return AnimatedContainer(
      duration: morph,
      curve: NexMotion.moveCurve,
      padding: EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        textField ? NexSpacing.xs : NexSpacing.md,
        NexSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: dark ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        border: Border.all(color: tint.withValues(alpha: 0.3)),
      ),
      child: _ComposerSize(
        duration: morph,
        child: AnimatedSwitcher(
          duration: morph,
          switchInCurve: NexMotion.curve,
          switchOutCurve: NexMotion.exitCurve,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
              child: child,
            ),
          ),
          // Sized by what is arriving; what is leaving fades over it,
          // clipped, rather than holding the box at the larger of the two.
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [
              for (final leaving in previous)
                Positioned(left: 0, right: 0, top: 0, child: leaving),
              ?current,
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The recorder the box turns into: the time, the pulse, and the voice as
/// it is heard.
class _ComposerRecorder extends StatefulWidget {
  const _ComposerRecorder({
    super.key,
    required this.recorder,
    required this.watch,
    required this.color,
  });

  /// Null while the microphone is still being asked for.
  final AudioRecorder? recorder;
  final Stopwatch watch;
  final Color color;

  @override
  State<_ComposerRecorder> createState() => _ComposerRecorderState();
}

class _ComposerRecorderState extends State<_ComposerRecorder> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _elapsed(BuildContext context) {
    final elapsed = widget.watch.elapsed;
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return nexDigits(
      '$minutes:$seconds',
      persian: Localizations.localeOf(context).languageCode == 'fa',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final elapsed = _elapsed(context);
    final recorder = widget.recorder;
    return SizedBox(
      height: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: NexSpacing.sm),
          Row(
            children: [
              const NexRecordingDot(),
              const SizedBox(width: NexSpacing.sm),
              Semantics(
                liveRegion: true,
                label: l10n.recordingElapsed(elapsed),
                child: ExcludeSemantics(
                  child: Text(
                    elapsed,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                l10n.captureRecording,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          Expanded(
            child: recorder == null
                // Asking for the microphone: the line the voice will rise
                // from, not an empty box.
                ? Center(
                    child: Container(
                      height: 2,
                      decoration: BoxDecoration(
                        color: widget.color.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(NexRadius.xs),
                      ),
                    ),
                  )
                : NexLiveWaveform(recorder: recorder, color: widget.color),
          ),
          const SizedBox(height: NexSpacing.sm),
        ],
      ),
    );
  }
}

/// The line under the box: what the words will become, in so many words.
///
/// A list's item count, a link's site or validation message, and the note's
/// hint that holding Send schedules it.
///
/// The link verdict waits for the words to be still — see [_verdictAfter].
/// The controller lets this line update independently of the sheet chrome.
class _ComposerFootnote extends StatefulWidget {
  const _ComposerFootnote({
    required this.kind,
    required this.controller,
    required this.scheduleHint,
  });

  final CaptureKind kind;

  /// The capture box's own text, read live.
  final TextEditingController controller;

  final bool scheduleHint;

  @override
  State<_ComposerFootnote> createState() => _ComposerFootnoteState();
}

class _ComposerFootnoteState extends State<_ComposerFootnote> {
  /// How long the words must be still before the link box passes judgement.
  ///
  /// The red line used to arrive with the first character of a paste that was
  /// not an address — before the person had even seen what landed — and
  /// `www.exa` is "not a link" only until the rest of it arrives. Judgement
  /// waits for a pause; the site line, which says something useful the moment
  /// it is true, does not.
  static const _verdictAfter = Duration(milliseconds: 600);

  bool _typedRecently = true;
  Timer? _verdict;

  late String _text;
  (String, Object?)? _shown;

  @override
  void initState() {
    super.initState();
    _text = widget.controller.text;
    widget.controller.addListener(_onText);
    _shown = _lineFor(_text);
    _arm();
  }

  void _onText() {
    final text = widget.controller.text;
    if (text == _text) return;
    _text = text;
    _arm();
    _refresh();
  }

  void _arm() {
    _verdict?.cancel();
    _typedRecently = true;
    _verdict = Timer(_verdictAfter, () {
      _typedRecently = false;
      _refresh();
    });
  }

  void _refresh() {
    final next = _lineFor(_text);
    if (next != _shown) setState(() => _shown = next);
  }

  @override
  void didUpdateWidget(_ComposerFootnote old) {
    super.didUpdateWidget(old);
    if (widget.controller != old.controller) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
      _text = widget.controller.text;
      _arm();
    }
    _shown = _lineFor(_text);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _verdict?.cancel();
    super.dispose();
  }

  (String, Object?)? _lineFor(String text) {
    switch (widget.kind) {
      case CaptureKind.note:
        return widget.scheduleHint && !_typedRecently ? ('hint', null) : null;
      case CaptureKind.checklist:
        final count = parseChecklist(text).length;
        return count > 0 ? ('items', count) : null;
      case CaptureKind.link:
        final trimmed = text.trim();
        if (trimmed.isEmpty) return null;
        final link = writtenLink(trimmed);
        if (link == null) return _typedRecently ? null : ('invalid', null);
        return ('host', [?urlHost(link.url), ?link.words].join(' · '));
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quiet = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final tint = nexNoteTypeTint(_wire(widget.kind), scheme);
    final line = switch (_shown) {
      ('hint', _) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          l10n.scheduleHint,
          key: const ValueKey('schedule-hint'),
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      ('items', final int count) => Row(
        children: [
          Icon(Icons.checklist_rtl_outlined, size: 16, color: tint),
          const SizedBox(width: NexSpacing.xs),
          Text(l10n.checklistItemCount(count), style: quiet),
        ],
      ),
      ('host', final String label) => Row(
        children: [
          Icon(Icons.public, size: 16, color: tint),
          const SizedBox(width: NexSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: quiet,
            ),
          ),
        ],
      ),
      ('invalid', _) => Text(
        l10n.linkNotValid,
        style: theme.textTheme.labelMedium?.copyWith(color: scheme.error),
      ),
      _ => null,
    };
    final standard = NexMotion.of(context, NexMotion.standard);
    return _ComposerSize(
      duration: standard,
      curve: NexMotion.curve,
      child: AnimatedSwitcher(
        duration: standard,
        child: line == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                key: ValueKey(_shown!.$1),
                padding: const EdgeInsetsDirectional.only(
                  top: NexSpacing.xs,
                  start: NexSpacing.sm,
                ),
                child: line,
              ),
      ),
    );
  }
}

/// Media actions, each in the same type colour used in Settings.
class _Tool extends StatelessWidget {
  const _Tool({
    required this.icon,
    required this.label,
    required this.type,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final String type;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: IconButton(
      tooltip: label,
      constraints: const BoxConstraints.tightFor(
        width: nexMinTapTarget,
        height: nexMinTapTarget,
      ),
      onPressed: onTap,
      style: IconButton.styleFrom(
        foregroundColor: nexNoteTypeTint(type, Theme.of(context).colorScheme),
        backgroundColor: selected
            ? nexNoteTypeTint(
                type,
                Theme.of(context).colorScheme,
              ).withValues(alpha: 0.16)
            : null,
      ),
      icon: Icon(icon, size: 22),
    ),
  );
}

/// Beside Send: the reminder while writing, daily plan template in an empty
/// checklist, or the bin while recording.
class _SideAction extends StatelessWidget {
  const _SideAction({
    required this.recording,
    required this.canRemind,
    required this.hasReminder,
    required this.onRemind,
    required this.onDiscard,
    this.onDailyPlan,
  });

  final bool recording;
  final bool canRemind;
  final bool hasReminder;
  final VoidCallback onRemind;
  final VoidCallback? onDiscard;
  final VoidCallback? onDailyPlan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    const tight = BoxConstraints.tightFor(
      width: nexMinTapTarget,
      height: nexMinTapTarget,
    );
    return AnimatedSwitcher(
      duration: NexMotion.of(context, NexMotion.pop),
      switchInCurve: NexMotion.popCurve,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: animation, child: child),
      ),
      child: recording
          ? IconButton(
              key: const ValueKey('capture-discard'),
              constraints: tight,
              onPressed: onDiscard,
              tooltip: l10n.discard,
              icon: Icon(Icons.delete_outline, size: 22, color: scheme.error),
            )
          : onDailyPlan != null
          ? IconButton(
              key: const ValueKey('capture-daily-plan'),
              constraints: tight,
              onPressed: onDailyPlan,
              tooltip: l10n.captureDailyPlanTemplate,
              icon: Icon(
                Icons.today_outlined,
                size: 22,
                color: nexNoteTypeTint('checklist', scheme),
              ),
            )
          : IconButton(
              key: const ValueKey('capture-remind'),
              constraints: tight,
              onPressed: canRemind ? onRemind : null,
              tooltip: l10n.remind,
              icon: Icon(
                hasReminder ? Icons.alarm_on : Icons.alarm_add_outlined,
                size: 20,
                color: hasReminder ? scheme.primary : null,
              ),
            ),
    );
  }
}

/// Send — or, while recording, Stop, which keeps the recording. Held in a
/// note, it schedules. In a link box whose words are not an address, it
/// becomes the note glyph: the send that keeps them as the note they already
/// are, the same route back and swipe always took.
///
/// In an empty box with something on the clipboard it is **Paste** instead
/// (2.9.0, step 6): the one place Paste lives now that the field has its
/// whole width back. Pressing it inserts and never saves, and the next frame
/// — with words in the box — is Send again. Same size, same place, so the
/// row does not move under a thumb.
class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.kind,
    required this.showSaved,
    required this.ready,
    required this.onSend,
    required this.onSchedule,
    required this.onPaste,
    this.paste = false,
    this.keepingAsNote = false,
  });

  final CaptureKind kind;
  final bool showSaved;
  final bool ready;
  final VoidCallback? onSend;
  final VoidCallback? onSchedule;

  /// Null unless the box is empty and the clipboard holds something this
  /// kind can take.
  final VoidCallback? onPaste;
  final bool paste;

  /// The words are not a link, so Send keeps them as a note — see
  /// [_CaptureSheetState._keepingAsNote].
  final bool keepingAsNote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final voice = kind == CaptureKind.voice;
    // Tap sends; hold schedules. The tooltip keeps its label for screen
    // readers and tests but no longer claims the hold, which belongs to
    // scheduling.
    return Semantics(
      onLongPressHint: onSchedule == null || paste ? null : l10n.scheduleTitle,
      child: GestureDetector(
        key: const ValueKey('capture-send'),
        onLongPress: paste ? null : onSchedule,
        child: TooltipTheme(
          data: const TooltipThemeData(triggerMode: TooltipTriggerMode.manual),
          child: IconButton.filled(
            // The primary action stays anchored at the end of the row; the
            // quieter actions keep a full 48px touch target beside it.
            constraints: const BoxConstraints.tightFor(width: 60, height: 60),
            style: ready
                ? null
                : IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHighest,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
            onPressed: paste ? onPaste : onSend,
            tooltip: voice
                ? l10n.stopRecording
                : paste
                ? MaterialLocalizations.of(context).pasteButtonLabel
                : l10n.capture,
            icon: showSaved
                ? const Icon(
                    Icons.check_rounded,
                    key: ValueKey('sent'),
                    size: 32,
                  )
                : AnimatedSwitcher(
                    duration: NexMotion.of(context, NexMotion.pop),
                    switchInCurve: NexMotion.popCurve,
                    // Paste arrives with a turn of its own — a fade and a
                    // small scale, the same shape the side action uses — so
                    // the arrow does not appear to spin into a paste glyph.
                    transitionBuilder: (child, animation) =>
                        child.key == const ValueKey('paste')
                        ? FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 0.86,
                                end: 1,
                              ).animate(animation),
                              child: child,
                            ),
                          )
                        : RotationTransition(
                            turns: Tween<double>(
                              begin: -0.25,
                              end: 0,
                            ).animate(animation),
                            child: ScaleTransition(
                              scale: animation,
                              child: child,
                            ),
                          ),
                    child: paste
                        ? const _CapturePasteIcon(key: ValueKey('paste'))
                        : Icon(
                            voice
                                ? Icons.stop_rounded
                                : keepingAsNote
                                ? Icons.notes_outlined
                                : Icons.arrow_upward,
                            key: ValueKey(
                              voice
                                  ? 'stop'
                                  : keepingAsNote
                                  ? 'note'
                                  : 'up',
                            ),
                            size: 32,
                          ),
                  ),
          ),
        ),
      ),
    );
  }
}
