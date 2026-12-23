import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'draft_guard.dart';

import 'package:nex_ai/cloud.dart';

import '../platform/nex_preferences.dart';
import '../platform/crash_reporter.dart';
import 'nex_banner.dart';
import 'nex_dialog.dart';
import 'keyboard_dismisser.dart';
import 'nex_paragraph_editor.dart';

/// Editing a note's words.
///
/// This was an `AlertDialog` with a three-line field in it, which is the
/// shape a *confirmation* has: a question, and two buttons under it. Editing
/// is not a question — it is the app's second-longest-running activity after
/// writing, and it was being done through a letterbox, in a box that could
/// not grow, on a surface nothing else in the app uses.
///
/// So it is a sheet, like everything else that opens here, and it can become
/// as tall as the screen when the note is long enough to need it. The size is
/// a `setState`, not a second route: expanding is a change of how much room
/// the same editor has, and pushing a page to say that would mean two editors
/// with two copies of the text, a result to hand back, and a question about
/// what the back gesture means that has no good answer.
///
/// With a model available — a provider, or one downloaded onto the phone —
/// the editor can also hand the whole note to it. See [NexRewriteStyle] for
/// what each action is allowed to do; the rule that matters here is that
/// nothing it returns is saved until Save, and everything it returns can be
/// put back with one tap.
class NoteEditorSheet extends StatefulWidget {
  const NoteEditorSheet({
    super.key,
    required this.initial,
    required this.preferences,
    this.client,
    this.draftKey,
    this.allowEmpty = false,
    this.noteId,
    this.initialSelection,
  });

  final String initial;

  /// Where the caret opens on the text: an offset into [initial], clamped to
  /// it, or null for its end so typing continues after the existing words.
  /// The AI rewrite keeps its own caret placement (end of the new text) and
  /// does not pass through here.
  final int? initialSelection;

  /// The note being edited, named in the log of what left the phone when
  /// the text is sent for a rewrite.
  final String? noteId;
  final String? draftKey;
  final bool allowEmpty;
  final NexPreferences preferences;

  /// Test seam for the AI calls, the same one the assistant sheet takes.
  final CloudAIAdapter Function()? client;

  /// Resolves to the edited text, or null when the editor was dismissed.
  static Future<String?> show(
    BuildContext context, {
    required String initial,
    required NexPreferences preferences,
    CloudAIAdapter Function()? client,
    String? draftKey,
    bool allowEmpty = false,
    String? noteId,
    int? initialSelection,
  }) async {
    try {
      return await nexShowSheet<String>(
        context: context,
        dismissible: false,
        // Keep the sheet handle while the editor owns drags inside its body.
        swipeToClose: true,
        swipeFromContent: false,
        builder: (_) => NoteEditorSheet(
          initial: initial,
          preferences: preferences,
          client: client,
          draftKey: draftKey,
          allowEmpty: allowEmpty,
          noteId: noteId,
          initialSelection: initialSelection,
        ),
      );
    } finally {
      if (context.mounted) nexDismissKeyboard(context);
    }
  }

  @override
  State<NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends State<NoteEditorSheet>
    with NexDraftGuard<NoteEditorSheet> {
  // Compare with the editor's normalized baseline to avoid phantom edits.
  late final String _savedText = nexNormalizedEditorText(widget.initial);

  @override
  bool get hasUnsavedChanges => _text.text != _savedText;
  late final TextEditingController _text = TextEditingController(
    text: _savedText,
  );

  /// What the text was before each AI edit, newest last.
  ///
  /// A stack rather than one slot: people try two styles in a row, and the
  /// way back from that should be the way they came. It is also the only
  /// record of the original — nothing here is saved until Save, so an edit
  /// that made the note worse costs one tap, not a re-typing.
  final _undo = <TextEditingValue>[];
  final _focus = FocusNode();
  bool _aiTrayOpen = false;
  int _editRevision = 0;

  bool _expanded = false;
  bool _saving = false;
  NexRewriteStyle? _running;

  /// True once the sheet has handed its text back or thrown it away.
  ///
  /// The sheet stays mounted through its exit animation, and the keyboard
  /// can still deliver one more delta in that time — a word it was
  /// composing, committed when the field lost focus. That would queue the
  /// draft again, and `dispose` flushes it, so a note that was just saved
  /// came back as a recovered draft the next time it opened. After the
  /// sheet has closed, the caller owns the draft key.
  bool _closed = false;

  /// Whether this much text is what the small box was hiding.
  ///
  /// More than about eight lines and the editor opens owning the screen
  /// outright: a tall note in the 220px box started life already scrolling,
  /// most of itself out of view, its Save a thumb-stretch below the fold.
  static bool _ownsTheScreen(String text) {
    if (text.isEmpty) return false;
    final lines = '\n'.allMatches(text).length + 1;
    return lines > 8 || text.length > 640;
  }

  /// Keeps the one field — and Android's editor under it, with its caret,
  /// selection and keyboard — when it moves between the two layouts. Typed
  /// so the chrome can also reach the editor's history through it.
  final _fieldKey = GlobalKey<NexParagraphEditorState>();

  @override
  void initState() {
    super.initState();
    final draftKey = widget.draftKey;
    final recovered = draftKey == null
        ? null
        : widget.preferences.editorDrafts?.read(draftKey)?['text'];
    if (recovered is String && recovered != _savedText) {
      _text.value = TextEditingValue(
        text: recovered,
        selection: TextSelection.collapsed(offset: recovered.length),
      );
    } else {
      if (draftKey != null && recovered == _savedText) {
        widget.preferences.editorDrafts?.clear(draftKey);
      }
      final offset = (widget.initialSelection ?? _savedText.length).clamp(
        0,
        _savedText.length,
      );
      _text.value = TextEditingValue(
        text: _savedText,
        selection: TextSelection.collapsed(offset: offset),
      );
    }
    _lastText = _text.text;
    _hasText = _hasNonWhitespace(_lastText);
    _dirty = _lastText != _savedText;
    _text.addListener(_onChanged);
    if (_ownsTheScreen(_text.text)) _expanded = true;
  }

  @override
  void dispose() {
    _text.removeListener(_onChanged);
    // A note can be closed before the 300 ms debounce. Persist the last
    // pending draft and cancel its timer so recovery survives app shutdown.
    widget.preferences.editorDrafts?.flushPending();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  /// The text as the chrome below last saw it.
  ///
  /// A `TextEditingController` notifies its listeners when the **selection**
  /// moves as well as when the text does, and this listener rebuilt the whole
  /// sheet on every one of them. Dragging a selection handle is a stream of
  /// selection changes, so the field was being rebuilt underneath the drag,
  /// frame after frame — which is what made selecting text in here feel like
  /// it was fighting back, in both languages.
  ///
  /// Nothing the rebuild is for depends on the selection: it is whether Save
  /// is allowed, and whether there is anything for the AI actions to work on.
  /// So the text is what is watched.
  String _lastText = '';
  bool _hasText = false;
  bool _dirty = false;

  static bool _hasNonWhitespace(String text) {
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit > 0x20 && unit < 0x85) return true;
      if (unit > 0xA0 && unit < 0x1680) return true;
      if (unit > 0x3000 && unit != 0xFEFF) return true;
      final space =
          (unit >= 0x09 && unit <= 0x0D) ||
          unit == 0x20 ||
          unit == 0x85 ||
          unit == 0xA0 ||
          unit == 0x1680 ||
          (unit >= 0x2000 && unit <= 0x200A) ||
          unit == 0x2028 ||
          unit == 0x2029 ||
          unit == 0x202F ||
          unit == 0x205F ||
          unit == 0x3000 ||
          unit == 0xFEFF;
      if (!space) return true;
    }
    return false;
  }

  /// Only the things the chrome shows: whether Save is allowed, and whether
  /// there is text to rewrite. Direction is [NexAutoDirection]'s job now.
  void _onChanged() {
    if (_closed) return;
    final text = _text.text;
    if (text == _lastText) return;
    _lastText = text;
    if (widget.draftKey case final key?) {
      if (text == _savedText) {
        // Back to the saved words: there is nothing unsaved to recover, and a
        // draft left behind here would resurface the next time the note is
        // opened — even if the note had been edited somewhere else since.
        widget.preferences.editorDrafts?.clear(key);
      } else {
        widget.preferences.editorDrafts?.writeSoon(key, {'text': text});
      }
    }
    final nextHasText = _hasNonWhitespace(text);
    final nextDirty = text != _savedText;
    if (nextHasText != _hasText || nextDirty != _dirty) {
      setState(() {
        _hasText = nextHasText;
        _dirty = nextDirty;
      });
    }
  }

  @override
  void discardDraft() {
    _closed = true;
    if (widget.draftKey case final key?) {
      widget.preferences.editorDrafts?.clear(key);
    }
  }

  bool get _aiAvailable =>
      widget.preferences.aiEnabled &&
      aiTextAvailableWith(widget.preferences.aiProvider);

  CloudAIAdapter _adapter() =>
      widget.client?.call() ??
      CloudAIAdapter(
        config: widget.preferences.aiProvider,
        outputLanguage: widget.preferences.aiOutputLanguage,
      );

  static final _rewriteLineEnding = RegExp(r'\r\n?');

  Future<void> _apply(NexRewriteStyle style) async {
    if (_running != null) return;
    final original = _text.value;
    final before = original.text.trim().replaceAll(_rewriteLineEnding, '\n');
    if (before.isEmpty) return;
    setState(() => _running = style);
    final adapter = _adapter();
    String? edited;
    var tooLong = false;
    try {
      edited = await NexDisclosureLog.about(
        notes: [?widget.noteId],
        () => adapter.rewrite(before, style: style),
      );
    } catch (error) {
      tooLong =
          error is AiUnavailableException &&
          error.kind == AiFailureKind.tooLarge;
      if (!tooLong) unawaited(NexCrashLog.handled('editor.rewrite', error));
      edited = null;
    } finally {
      adapter.close();
    }
    if (!mounted) return;
    setState(() => _running = null);
    if (_text.text != original.text) return;
    if (edited == null) {
      NexBannerHost.of(context)?.show(
        message: tooLong
            ? AppLocalizations.of(context).aiEditTooLong
            : adapter.lastReplyTruncated
            ? AppLocalizations.of(context).aiIncompleteReply
            : AppLocalizations.of(context).aiEditFailed,
        kind: NexBannerKind.failed,
      );
      return;
    }
    final result = edited.replaceAll(_rewriteLineEnding, '\n');
    if (result.trim() == before) {
      // Said out loud rather than left as a button that did nothing. "Fix
      // writing" on text with nothing wrong with it is a success, and silence
      // is what a broken button looks like.
      NexBannerHost.of(context)
          ?.show(message: AppLocalizations.of(context).aiEditUnchanged);
      return;
    }
    setState(() {
      _undo.add(original);
      _editRevision++;
      // The caret goes to the end rather than staying where it was: the text
      // under it is not the text it was in.
      _text.value = TextEditingValue(
        text: result,
        selection: TextSelection.collapsed(offset: result.length),
      );
    });
  }

  void _undoLast() {
    if (_undo.isEmpty) return;
    final previous = _undo.removeLast();
    setState(() {
      _editRevision++;
      _text.value = previous;
    });
  }

  void _save() {
    if (_saving) return;
    _saving = true;
    // From here the text is the caller's; a late keystroke must not bring
    // the draft back under the save that just removed it.
    _closed = true;
    nexDismissKeyboard(context);
    if (mounted) Navigator.pop(context, _text.text);
  }

  bool get _canSave => (widget.allowEmpty || _hasText) && _running == null;
  void _toggleSize() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Keep the Android texture view in one hierarchy and one expanding mode.
    // Reparenting it between two layouts can detach its drawing surface.
    final field = NexBorderBeam(
      token: _editRevision,
      active: _editRevision > 0,
      laps: 1,
      period: NexMotion.morph * 2,
      strength: 0.3,
      thickness: 0.6,
      colors: [
        scheme.primary.withValues(alpha: 0.05),
        scheme.primary,
        scheme.primary.withValues(alpha: 0.05),
      ],
      child: TextFieldTapRegion(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onTap: _running == null ? _focus.requestFocus : null,
          child: ListenableBuilder(
            listenable: _focus,
            builder: (context, child) => AnimatedContainer(
              key: const ValueKey('note-editor-surface'),
              duration: NexMotion.of(context, NexMotion.fast),
              curve: NexMotion.curve,
              padding: const EdgeInsets.all(NexSpacing.sm),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(NexRadius.md),
                border: Border.all(
                  color: _focus.hasFocus
                      ? scheme.primary
                      : scheme.outlineVariant,
                ),
              ),
              child: child,
            ),
            child: NexParagraphEditor(
              key: _fieldKey,
              controller: _text,
              focusNode: _focus,
              autofocus: true,
              readOnly: _running != null,
              formatting: true,
            ),
          ),
        ),
      ),
    );
    return guardDraft(
      NexSheetBody(
        padding: const EdgeInsets.fromLTRB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.md,
          NexSpacing.sm,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final room = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height * 0.85;
            final showStyles =
                _aiAvailable && (!_expanded || _aiTrayOpen) && room > 420;
            // Very short windows cannot reliably hit the bottom controls;
            // keep Undo next to the header action in that layout instead.
            final compactControls =
                room <= 420 || MediaQuery.sizeOf(context).height <= 420;
            final showUndo = _undo.isNotEmpty && !compactControls;
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final chrome =
                124.0 +
                (showStyles ? 100 * scale : 0) +
                (showUndo ? 56 * scale : 0);
            return AnimatedContainer(
              key: const ValueKey('note-editor-frame'),
              duration: NexMotion.of(context, NexMotion.morph),
              curve: NexMotion.curve,
              height: _expanded ? room : math.min(room, chrome + 220),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: NexMotion.of(context, NexMotion.fast),
                          child: _expanded
                              ? const SizedBox.shrink(
                                  key: ValueKey('editor-no-title'),
                                )
                              : Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    l10n.editNote,
                                    style: theme.textTheme.titleLarge,
                                  ),
                                ),
                        ),
                      ),
                      if (_undo.isNotEmpty && compactControls)
                        IconButton(
                          onPressed: _running == null ? _undoLast : null,
                          tooltip: l10n.undo,
                          icon: const Icon(Icons.undo),
                        ),
                      IconButton(
                        onPressed: _toggleSize,
                        tooltip: _expanded
                            ? l10n.editorSmaller
                            : l10n.editorFullScreen,
                        icon: AnimatedRotation(
                          turns: _expanded ? 0.5 : 0,
                          duration: NexMotion.of(context, NexMotion.slow),
                          curve: NexMotion.curve,
                          child: Icon(
                            _expanded
                                ? Icons.close_fullscreen
                                : Icons.open_in_full,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  Expanded(child: field),
                  NexReveal(
                    visible: showUndo,
                    child: Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.sm),
                      child: _UndoBar(
                        onUndo: _running == null ? _undoLast : null,
                      ),
                    ),
                  ),
                  NexReveal(
                    visible: showStyles,
                    child: Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.md),
                      child: _AiActions(
                        running: _running,
                        enabled: _hasText,
                        onPick: (style) => unawaited(_apply(style)),
                      ),
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  Row(
                    children: [
                      // Typing has its own history, separate from the AI
                      // bar above: these take back the last keystrokes the
                      // way Ctrl+Z does, on a phone that has no such key.
                      _HistoryButtons(
                        editorKey: _fieldKey,
                        enabled: _running == null,
                      ),
                      if (_aiAvailable && (_expanded || !showStyles))
                        IconButton(
                          tooltip: l10n.aiEditTools,
                          isSelected: _aiTrayOpen,
                          onPressed: _running != null
                              ? null
                              : () {
                                  if (room <= 420) {
                                    nexDismissKeyboard(context);
                                  }
                                  setState(() => _aiTrayOpen = !_aiTrayOpen);
                                },
                          icon: AnimatedSwitcher(
                            duration: NexMotion.of(context, NexMotion.fast),
                            child: _running != null
                                ? _busySpinner(
                                    context,
                                    22,
                                    key: const ValueKey('editor-working'),
                                  )
                                : Icon(
                                    _aiTrayOpen
                                        ? Icons.auto_awesome
                                        : Icons.auto_awesome_outlined,
                                    key: ValueKey(_aiTrayOpen),
                                    color: scheme.primary,
                                  ),
                          ),
                        ),
                      const Spacer(),
                      // A centred desktop panel does not have the swipe
                      // handle. Keep an explicit guarded exit there.
                      if (NexDesktopScope.isDesktop(context)) ...[
                        IconButton(
                          onPressed: requestDiscard,
                          tooltip: l10n.cancel,
                          icon: const Icon(Icons.close),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                      ],
                      IconButton.filled(
                        onPressed: _canSave ? _save : null,
                        tooltip: l10n.save,
                        icon: const Icon(Icons.check),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Undo and Redo for the note's own typing.
///
/// Reads the editor's published history rather than the controller's text:
/// whether there is anything to take back is the engine's knowledge, and it
/// moves with every keystroke. The editor's state is reached through the
/// same key that keeps it alive across the sheet's two layouts, so the
/// buttons follow whichever editor is on screen.
class _HistoryButtons extends StatefulWidget {
  const _HistoryButtons({required this.editorKey, required this.enabled});

  final GlobalKey<NexParagraphEditorState> editorKey;
  final bool enabled;

  @override
  State<_HistoryButtons> createState() => _HistoryButtonsState();
}

class _HistoryButtonsState extends State<_HistoryButtons> {
  NexEditorHistory? _history;

  @override
  void initState() {
    super.initState();
    _attach(rebuild: false);
    // The editor may be built after this row in the same frame; look again
    // once it exists.
    WidgetsBinding.instance.addPostFrameCallback((_) => _attach());
  }

  @override
  void didUpdateWidget(_HistoryButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.editorKey, widget.editorKey)) _attach();
  }

  @override
  void dispose() {
    _history?.removeListener(_changed);
    super.dispose();
  }

  void _attach({bool rebuild = true}) {
    final history = widget.editorKey.currentState?.history;
    if (identical(history, _history)) return;
    _history?.removeListener(_changed);
    _history = history?..addListener(_changed);
    if (rebuild && mounted) setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // The stack moved while the tree was building (the editor being
      // rebuilt for a new controller); a sibling cannot rebuild in there.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final history = _history;
    final enabled = widget.enabled;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Not the AI bar's "Undo": that one takes back a rewrite. These
        // are named for what they do so a screen reader tells them apart.
        IconButton(
          tooltip: l10n.undoLastEdit,
          onPressed: enabled && history != null && history.canUndo
              ? () => widget.editorKey.currentState?.undo()
              : null,
          icon: const Icon(Icons.undo),
        ),
        IconButton(
          tooltip: l10n.redoEdit,
          onPressed: enabled && history != null && history.canRedo
              ? () => widget.editorKey.currentState?.redo()
              : null,
          icon: const Icon(Icons.redo),
        ),
      ],
    );
  }
}

/// "Edited by AI — Undo", over the field it changed.
class _UndoBar extends StatelessWidget {
  const _UndoBar({required this.onUndo});

  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.only(
        start: NexSpacing.md,
        end: NexSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              l10n.aiEditApplied,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton(onPressed: onUndo, child: Text(l10n.aiEditUndo)),
        ],
      ),
    );
  }
}

/// The edits a model can make, as one row of chips scrolling sideways.
///
/// Full screen reveals the same tray on demand to leave room for the note.
class _AiActions extends StatelessWidget {
  const _AiActions({
    required this.running,
    required this.enabled,
    required this.onPick,
  });

  final NexRewriteStyle? running;
  final bool enabled;
  final ValueChanged<NexRewriteStyle> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.aiEditTools,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: NexSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final style in NexRewriteStyle.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
                  child: _styleChip(context, l10n, style),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _styleChip(
    BuildContext context,
    AppLocalizations l10n,
    NexRewriteStyle style,
  ) {
    final busy = running == style;
    // One at a time: avoid two rewrites racing for the field.
    final onTap = !enabled || running != null ? null : () => onPick(style);
    return NexPress(
      key: ValueKey(style),
      enabled: onTap != null,
      child: AnimatedScale(
        scale: busy ? 1.035 : 1,
        duration: NexMotion.of(context, NexMotion.standard),
        curve: NexMotion.curve,
        child: ActionChip(
          avatar: AnimatedSwitcher(
            duration: NexMotion.of(context, NexMotion.fast),
            child: busy
                ? _busySpinner(context, 14)
                : Icon(
                    _icon(style),
                    size: 18,
                    key: const ValueKey('style-icon'),
                  ),
          ),
          label: Text(_label(l10n, style)),
          onPressed: onTap,
        ),
      ),
    );
  }

  static String _label(AppLocalizations l10n, NexRewriteStyle style) =>
      switch (style) {
        NexRewriteStyle.autoStyle => l10n.aiEditAutoStyle,
        NexRewriteStyle.fix => l10n.aiEditFix,
        NexRewriteStyle.formal => l10n.aiEditFormal,
        NexRewriteStyle.friendly => l10n.aiEditFriendly,
        NexRewriteStyle.concise => l10n.aiEditConcise,
        NexRewriteStyle.simple => l10n.aiEditSimple,
      };

  static IconData _icon(NexRewriteStyle style) => switch (style) {
    NexRewriteStyle.autoStyle => Icons.auto_fix_high_outlined,
    NexRewriteStyle.fix => Icons.spellcheck,
    NexRewriteStyle.formal => Icons.work_outline,
    NexRewriteStyle.friendly => Icons.chat_bubble_outline,
    NexRewriteStyle.concise => Icons.compress,
    NexRewriteStyle.simple => Icons.wb_sunny_outlined,
  };
}

Widget _busySpinner(BuildContext context, double size, {Key? key}) =>
    SizedBox.square(
      key: key,
      dimension: size,
      child: CircularProgressIndicator(
        value: MediaQuery.disableAnimationsOf(context) ? 0.5 : null,
        strokeWidth: 2,
      ),
    );
