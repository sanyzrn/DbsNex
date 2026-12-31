import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart'
    show FolderAction, FolderChange, FolderIndex, HomeFolder;
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../documents/docx_markdown.dart';
import 'collection_page.dart';
import '../l10n/app_localizations.dart';
import 'dismiss_on_overscroll.dart';
import 'assistant_settings.dart';

import 'package:nex_ai/cloud.dart';

import '../platform/cycle_summary.dart';
import '../platform/route_observer.dart';
import '../platform/app_guide.dart';
import '../platform/assistant_citations.dart';
import '../platform/chat_history.dart';
import '../platform/crash_reporter.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../platform/theme_presets.dart';
import '../platform/timeline_shelves.dart';
import '../platform/tools_for_assistant.dart';
import 'card_strings.dart';
import 'commitments_sheet.dart' show nexCadenceLabel;
import 'due_label.dart' show nexRepeatLabel;
import 'nex_banner.dart';
import 'nex_dialog.dart';
import 'nex_text_field.dart';
import 'recording_sheet.dart';

part 'ai_chat/chat_action_card.dart';
part 'ai_chat/chat_actions.dart';
part 'ai_chat/chat_composer.dart';
part 'ai_chat/chat_context.dart';
part 'ai_chat/chat_library.dart';
part 'ai_chat/chat_lookups.dart';
part 'ai_chat/chat_note_ops.dart';
part 'ai_chat/chat_panels.dart';
part 'ai_chat/chat_preflight.dart';
part 'ai_chat/chat_sending.dart';
part 'ai_chat/chat_settings.dart';
part 'ai_chat/chat_thinking.dart';
part 'ai_chat/chat_thread.dart';
part 'ai_chat/chat_undo.dart';

/// The assistant, reached by holding the capture button.
///
/// Opens as a short sheet and is dragged up to full screen — small because it
/// starts as a question and not a place you moved into, and expandable because
/// an answer worth reading needs the room. There is no separate "open the chat
/// screen" step: the same sheet is both.
///
/// Deliberately not wired through `ChatAdapterBinding`. That port is bound
/// only by the `ai` flavour's entry point, so on the shipped build it resolves
/// to `NullChatAdapter` and every message would come back "unavailable" — the
/// exact bug the Settings chat screen has. This talks to the provider the user
/// configured, through the same [CloudAIAdapter] the timeline's headline and
/// digest already use, and honours the same output-language setting.
class AiChatSheet extends StatefulWidget {
  const AiChatSheet({
    super.key,
    required this.preferences,
    required this.services,
    required this.history,
    this.resume,
    this.focus,
    this.scope,
    this.scopeLabel,
    this.client,
  });

  final NexPreferences preferences;

  /// The notes themselves — read for the context the assistant answers from,
  /// and written by the actions it asks for.
  final NexServices services;

  final ChatHistory history;

  /// A saved conversation to carry on with, or null for a new one.
  final ChatThread? resume;

  /// One note to talk about, instead of the recent library.
  ///
  /// What "ask about this note" opens. The context becomes that note alone,
  /// which is both what makes the answers specific and what keeps the
  /// question cheap — there is no reason to send twenty notes to ask about
  /// the one already on screen.
  final Note? focus;

  /// A run of notes to talk about, instead of one note or the recent library.
  ///
  /// What "ask about these" on a date heading opens. Same idea as [focus] and
  /// the same reason: the context is exactly the notes the question is about,
  /// which is what makes the answer specific and what stops the request
  /// carrying twenty unrelated notes to get there.
  final List<Note>? scope;

  /// What to call that run — the date heading's own words.
  final String? scopeLabel;

  /// Stands in for the network in tests.
  ///
  /// A seam rather than a mock of the whole sheet: what has to be provable
  /// here is that a model asking to delete a note does not delete it, and
  /// that is only provable by putting a real reply in and watching what the
  /// library does — which needs a reply this side of the network.
  @visibleForTesting
  final http.Client? client;

  /// Whether there is a provider behind this at all. The caller checks before
  /// opening, so nobody is shown a chat that cannot answer.
  static bool availableFor(NexPreferences preferences) =>
      preferences.aiEnabled && aiTextAvailableWith(preferences.aiProvider);

  static Future<void> show(
    BuildContext context, {
    required NexPreferences preferences,
    required NexServices services,
    required ChatHistory history,
    ChatThread? resume,
    Note? focus,
    List<Note>? scope,
    String? scopeLabel,
    http.Client? client,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    // The app's own scrim in glass mode, the one nexShowSheet puts behind
    // every other sheet, rather than the raw modal's default black54.
    barrierColor: context.nexVisualStyle.liquidGlass
        ? Colors.black.withValues(alpha: 0.24)
        : null,
    // A touch slower and softer than a plain sheet, so it rises together
    // with the light along the screen's edge the hold left behind.
    // Appears in place for someone who asked the system for no motion (F-01).
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : nexSheetRise,
    // No liquid drop out of the capture button any more: its colour, which
    // was the button's rather than the sheet's, was taken out at the owner's
    // request. The coloured light along the edge stays.
    builder: (context) => NexNoteDepthSurface(
      child: AiChatSheet(
        preferences: preferences,
        services: services,
        history: history,
        resume: resume,
        focus: focus,
        scope: scope,
        scopeLabel: scopeLabel,
        client: client,
      ),
    ),
  );

  /// The share of the screen the sheet opens at.
  static const initialSize = 0.55;

  @override
  State<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends State<AiChatSheet> with RouteAware {
  final _input = TextEditingController();
  final _turns = <ChatMessage>[];

  /// One adapter — and so one HTTP connection — for the whole conversation,
  /// rather than one per message. Every turn goes to the same host, and
  /// building a fresh client each time threw away the connection just before
  /// the next question needed it.
  /// Built in initState rather than lazily: a sheet opened and closed without
  /// a question would otherwise construct its client inside dispose, purely to
  /// close it again.
  late final CloudAIAdapter _adapter;

  /// The sheet's own size, driven when the composer takes focus.
  ///
  /// A chat that opens at a bit over half the screen is a question rather
  /// than a room you moved into, and that is right until someone starts
  /// typing — at which point the keyboard takes the bottom half and the thread
  /// is squeezed into whatever is left. Tapping the composer says the
  /// conversation is the thing now, so the sheet goes up to meet it instead of
  /// waiting to be dragged.
  final _sheet = DraggableScrollableController();

  final _composerFocus = FocusNode();

  /// The scroll controller [DraggableScrollableSheet] handed down, kept so
  /// the thread can be scrolled to the bottom from outside the builder.
  ScrollController? _scroll;

  bool _sending = false;
  int _sendGeneration = 0;
  String _activeQuestion = '';

  /// True from the moment the recording stops until the transcript is back.
  ///
  /// Separate from [_sending] on purpose: the composer is disabled for both,
  /// but only this one is about a question that has not been asked yet, and
  /// the line it puts on screen says so.
  bool _transcribing = false;

  /// The question being spoken, while it is — see `_speak`. The composer is
  /// the recording for as long as this is set.
  AudioRecorder? _voice;
  File? _voiceFile;
  Timer? _voiceLimit;

  /// The identity of this conversation in [ChatHistory]. Updated when starting
  /// a fresh conversation in place.
  late String _threadId;

  /// The user's recent notes, formatted once when the sheet opens or after a
  /// library change or context-limit change.
  String _notesContext = '';

  /// Notes currently volunteered in [_notesContext], kept so retrieved notes
  /// are never duplicated in the same prompt.
  List<Note> _volunteeredNotes = const [];

  /// The retrieved note objects matching the latest question.
  List<Note> _retrievedNotes = const [];

  /// Exact live library statistics line for the latest question when enabled.
  String _libraryStatsLine = '';

  /// Fresh Home folder index for context marks, lookups, and confirmation cards.
  FolderIndex _folderIndex = FolderIndex.empty;

  /// Waiting scheduled notes for confirmation cards and execution checks.
  List<ScheduledNote> _waiting = const [];

  /// Loaded impact counts and exact folder snapshots for the current `_pending`
  /// confirmation card.
  _PendingImpact _pendingImpact = const _PendingImpact(
    ready: true,
    failed: false,
  );

  /// Bumped whenever `_pending` changes or impact loading is retried.
  int _pendingMetaGeneration = 0;

  /// Reversible steps from the last confirmed action batch, run in reverse on
  /// Undo. Each returns `true` when it cleanly reverted its change.
  List<Future<bool> Function()> _undoSteps = const [];

  /// Tracks live privacy setting changes for `aiNotesContextCount`.
  late int _lastNotesContextCount;

  /// "Gentle companion" says today is a harder day: answer more softly.
  /// Worked out again before every question, so a chat left open overnight
  /// does not carry yesterday's answer.
  bool _gentle = false;

  /// The focused picture is loaded on the first send and shared by later
  /// questions, until image access changes.
  Future<List<NexChatAttachment>>? _focusedImages;
  bool _imageAccess = false;

  /// Every note this conversation has shown the assistant or that an answer
  /// cited, by id — what turns a cited id back into a chip with a name.
  final Map<String, Note> _notes = {};

  /// The threads each note shown to the assistant is in, by name — see
  /// `_knowThreads`. Cleared when the assistant adds notes to one.
  final Map<String, List<String>> _threadsOf = {};

  /// The actions the assistant last asked for, waiting on the user.
  List<AssistantAction> _pending = const [];

  /// How many times this exchange has let the assistant search and think
  /// again. Bounded: a model that keeps searching instead of answering would
  /// otherwise spend the user's quota in a loop nobody asked for.
  int _searchRounds = 0;

  /// What the last confirmed action did, in one line.
  String? _actionResult;

  /// Set when a reply does not arrive, and cleared by the next attempt. Shown
  /// in the thread rather than as a toast: the failure belongs to the message
  /// it answers, and a toast would be gone before it is read.
  String? _failure;
  String? _retryText;

  /// True while another route covers this sheet — see [NexAmbientEdgeGlow.covered].
  final _covered = ValueNotifier<bool>(false);
  ModalRoute<void>? _route;

  @override
  void initState() {
    super.initState();
    final resumed = widget.resume;
    _threadId =
        resumed?.id ?? DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    if (resumed != null) _turns.addAll(resumed.messages);
    _imageAccess = widget.preferences.effectiveAiCapabilities.ocr;
    _lastNotesContextCount = widget.preferences.aiNotesContextCount;
    _adapter = CloudAIAdapter(
      config: widget.preferences.aiProvider,
      outputLanguageProvider: () => widget.preferences.aiOutputLanguage,
      client: widget.client,
    );
    unawaited(_loadNotesContext());
    if (resumed != null) unawaited(_resolveCitations());
    _input.text =
        widget.preferences.editorDrafts?.read(_composerDraftKey)?['text']
            as String? ??
        '';
    _input.addListener(_saveComposerDraft);
    _composerFocus.addListener(_growWhenTyping);
    widget.preferences.addListener(_preferencesChanged);
  }

  void _preferencesChanged() {
    if (!mounted) return;
    final allowed = widget.preferences.effectiveAiCapabilities.ocr;
    final count = widget.preferences.aiNotesContextCount;
    final countChanged = count != _lastNotesContextCount;
    _rebuild(() {
      if (allowed != _imageAccess) {
        _imageAccess = allowed;
        _focusedImages = null;
      }
      if (countChanged) {
        _lastNotesContextCount = count;
        if (count == 0 && widget.focus == null && widget.scope == null) {
          _notesContext = '';
          _volunteeredNotes = const [];
          _libraryStatsLine = '';
        }
      }
    });
    if (countChanged && widget.focus == null && widget.scope == null) {
      unawaited(_loadNotesContext());
    }
  }

  String _headerSubtitle(AppLocalizations l10n) {
    final provider = widget.preferences.aiProvider;
    final providerName = provider.isUsable
        ? provider.provider.label
        : l10n.assistantProviderOnDevice;
    final count = widget.preferences.aiNotesContextCount;
    final scope = count == 0
        ? l10n.assistantContextNone
        : l10n.assistantContextCount(count);
    return '$providerName · $scope';
  }

  String get _composerDraftKey =>
      'chat-${widget.resume?.id ?? widget.focus?.id ?? 'new'}';
  String? _lastComposerDraft;

  void _saveComposerDraft() {
    final text = _input.text;
    if (text == _lastComposerDraft) return;
    _lastComposerDraft = text;
    if (text.isEmpty) {
      widget.preferences.editorDrafts?.clear(_composerDraftKey);
    } else {
      widget.preferences.editorDrafts?.writeSoon(_composerDraftKey, {
        'text': text,
      });
    }
  }

  /// Takes the sheet to full height the moment the composer has the cursor.
  ///
  /// Guarded on `isAttached` because focus can arrive before the sheet has
  /// laid out, and on the current size so a sheet already up there is not
  /// re-animated to where it is.
  void _growWhenTyping() {
    if (!_composerFocus.hasFocus || !_sheet.isAttached) return;
    if (_sheet.size > 0.92) return;
    unawaited(
      _sheet.animateTo(1, duration: NexMotion.standard, curve: NexMotion.curve),
    );
  }

  /// The notes that best match the latest question, as context lines.
  ///
  /// Replaced on every question rather than accumulated: it answers "what in
  /// the library is about this?", and the answer to the last question is not
  /// the answer to this one.
  String _retrieved = '';

  /// The passages of Nex's own guide the latest question is about, or empty
  /// — see [NexAppGuide]. Replaced on every question, like [_retrieved].
  String _guide = '';

  /// What the tools on this phone have coming up, when the person let the
  /// assistant see them — see [nexToolsForAssistant]. Read again with every
  /// question, so a cheque cleared in between is not still "due".
  String _tools = '';

  /// Every note put in front of the model in this conversation, for the
  /// record of what left the device (W3.2).
  final Set<String> _given = {};

  /// [setState], for the extensions in `ai_chat/` that carry this sheet's
  /// behaviour by topic (W4.2): an extension is not a subclass, so it cannot
  /// call the protected method itself.
  void _rebuild(VoidCallback change) => setState(change);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<void>(context);
    if (_route != route) {
      if (_route != null) nexRouteObserver.unsubscribe(this);
      _route = route;
      if (route != null) nexRouteObserver.subscribe(this, route);
    }
  }

  /// A note opened from the chat, or anything else pushed over the sheet:
  /// the border stays drawn but its turning rests while nobody can see it.
  @override
  void didPushNext() => _covered.value = true;

  @override
  void didPopNext() => _covered.value = false;

  @override
  void dispose() {
    nexRouteObserver.unsubscribe(this);
    _voiceLimit?.cancel();
    // Closed mid-sentence: the microphone is let go and the clip deleted.
    if (_voice case final recorder?) {
      unawaited(_ChatSending._dropVoice(recorder, _voiceFile));
    }
    _composerFocus.removeListener(_growWhenTyping);
    widget.preferences.removeListener(_preferencesChanged);
    _composerFocus.dispose();
    _sheet.dispose();
    _input.removeListener(_saveComposerDraft);
    _input.dispose();
    _adapter.close();
    super.dispose();
  }

  /// How many matching notes a question brings into the context.
  static const _retrievedCount = 8;

  /// Searches the assistant asked for, and the answer it gets back.
  List<AssistantAction> _lookups = const [];

  /// `#RRGGBB`. Checked here as well as at parse time, for the reason the
  /// method's own comment gives: the parser guarantees the key, this
  /// guarantees the value.
  static final _hexSeed = RegExp(r'^#[0-9a-fA-F]{6}$');

  /// The several words a model reaches for when it means yes or no.
  static bool? _onOff(String? value) => switch (value) {
    'on' || 'true' || 'yes' || 'enabled' => true,
    'off' || 'false' || 'no' || 'disabled' => false,
    _ => null,
  };

  /// `HH:MM` as minutes past midnight, or null when it is not a time.
  static int? _minutesOfDay(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return NexAmbientEdgeGlow(
      // The hold that opens this sheet lights the whole edge of the screen
      // and then lets it go. A thread of the same spectrum stays for as long
      // as the assistant is up, so the mode is visible from anywhere on the
      // display rather than only from the sheet you happen to be looking at.
      colors: nexAssistantSpectrum,
      covered: _covered,
      child: DraggableScrollableSheet(
        controller: _sheet,
        // Starts as a question, not a room you moved into.
        initialChildSize: AiChatSheet.initialSize,
        minChildSize: 0.35,
        maxChildSize: 1,
        // Snaps to the two ends so a half-dragged sheet settles somewhere
        // deliberate instead of wherever the finger let go.
        snap: true,
        snapSizes: const [AiChatSheet.initialSize],
        expand: false,
        builder: (context, sheetScroll) {
          _scroll = sheetScroll;
          return NexGlassSurface(
            fallbackColor: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(NexRadius.xl),
            ),
            child: Column(
              children: [
                // The drag handle doubles as the affordance for "this gets
                // bigger" — it is the only thing suggesting the sheet moves.
                const NexSheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    NexSpacing.sm,
                    NexSpacing.sm,
                    0,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.assistant,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium,
                            ),
                            if (widget.scopeLabel case final group?)
                              NexTextSurface(
                                l10n.chatAboutGroup(
                                  group,
                                  widget.scope?.length ?? 0,
                                ),
                                maxLines: 1,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              )
                            else if (widget.focus case final note?)
                              NexTextSurface(
                                l10n.chatAboutNote(_focusLabel(note)),
                                maxLines: 1,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              )
                            else
                              GestureDetector(
                                onTap: _openSettings,
                                child: Text(
                                  _headerSubtitle(l10n),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_turns.isNotEmpty)
                        IconButton(
                          tooltip: l10n.assistantNewChat,
                          onPressed: _newConversation,
                          icon: const Icon(Icons.add_comment_outlined),
                        ),
                      IconButton(
                        tooltip: l10n.chatHistory,
                        onPressed: _openHistory,
                        icon: const Icon(Icons.history),
                      ),
                      // The same settings the Settings row opens, on the
                      // surface where they are actually being judged: the
                      // answer that was too long is on screen while the length
                      // control is being changed.
                      IconButton(
                        tooltip: l10n.assistant,
                        onPressed: _openSettings,
                        icon: const Icon(Icons.tune),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _turns.isEmpty && _failure == null
                      ? _Suggestions(
                          code: widget.focus?.snippetPreview != null,
                          checklist: widget.focus?.type == NoteType.checklist,
                          focused: widget.focus != null,
                          scoped: widget.scope != null,
                          controller: sheetScroll,
                          onPick: (text) => unawaited(_send(text)),
                        )
                      : _Thread(
                          controller: sheetScroll,
                          turns: _turns,
                          sending: _sending,
                          failure: _failure,
                          notes: _notes,
                          onOpenNote: _openCited,
                          onSaveAsNote: (text) =>
                              unawaited(_saveReplyAsNote(text)),
                          onRegenerate: _sending
                              ? null
                              : () => unawaited(_regenerateLast()),
                        ),
                ),
                if (_failure != null && _retryText != null && !_sending)
                  TextButton.icon(
                    onPressed: () => unawaited(_send(_retryText!, retry: true)),
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.retry),
                  ),
                if (_pending.isNotEmpty)
                  Flexible(
                    child: _ActionCard(
                      solar: widget.preferences.solarCalendar,
                      persian: l10n.localeName == 'fa',
                      actions: _pending,
                      notes: _notes,
                      impact: _pendingImpact,
                      onApply: () => unawaited(_runPending()),
                      onDismiss: _dismissAllPending,
                      onDismissIndices: _dismissPendingIndices,
                      onRetryImpact: () =>
                          unawaited(_preparePendingMeta(_pending)),
                    ),
                  ),
                if (_actionResult case final result?)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NexSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        Flexible(
                          child: Text(result, style: theme.textTheme.bodySmall),
                        ),
                        if (_undoSteps.isNotEmpty) ...[
                          const SizedBox(width: NexSpacing.sm),
                          TextButton(
                            onPressed: () => unawaited(_undoLastActions()),
                            child: Text(l10n.undo),
                          ),
                        ],
                      ],
                    ),
                  ),
                _Composer(
                  controller: _input,
                  focusNode: _composerFocus,
                  sending: _sending,
                  transcribing: _transcribing,
                  onSend: () => unawaited(_send(_input.text)),
                  // Stoppable everywhere, on-device included. A cold on-device
                  // load can hold the sheet for minutes with no way out; Stop
                  // drops the wait (the native call itself is not cancellable,
                  // so its reply is simply discarded when it lands — the same
                  // abandonment closing the sheet already caused) and leaves
                  // the question saved under a retry.
                  onStop: _stopSending,
                  onSpeak: _canSpeak ? () => unawaited(_speak()) : null,
                  recorder: _voice,
                  onVoiceDone: () => unawaited(_finishSpeaking()),
                  onVoiceCancel: () => unawaited(_cancelSpeaking()),
                  voiceReview: widget.preferences.aiVoiceReview,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
