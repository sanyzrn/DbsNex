part of '../ai_chat_sheet.dart';

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.transcribing,
    required this.onSend,
    required this.onStop,
    required this.onSpeak,
    required this.recorder,
    required this.onVoiceDone,
    required this.onVoiceCancel,
    required this.voiceReview,
  });

  final TextEditingController controller;

  /// Owned by the sheet, which listens on it: the cursor arriving here is
  /// what takes the sheet up to full height.
  final FocusNode focusNode;
  final bool sending;

  /// A recording is being turned into text. The composer says so rather than
  /// simply going dead — a request over a network with no sign it is running
  /// is the state people tap through twice.
  final bool transcribing;
  final VoidCallback onSend;
  final VoidCallback? onStop;

  /// Null where speech cannot work: a desktop build, or a provider that does
  /// not hear audio. The button is then absent rather than disabled — there
  /// is nothing the user could do to enable it from here.
  final VoidCallback? onSpeak;

  /// The recording under way, or null. While there is one the composer *is*
  /// the recording: the conversation stays in view above it, the way every
  /// messenger and assistant does it, instead of a second sheet over this one.
  final AudioRecorder? recorder;
  final VoidCallback onVoiceDone;
  final VoidCallback onVoiceCancel;

  /// What finishing a recording does: sends it, or puts the words in the box.
  final bool voiceReview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // The larger of the keyboard and the system bar, never their sum: the
    // keyboard covers the navigation bar while it is up, so adding both
    // floats the composer a nav-bar's height above the keyboard. With
    // neither — `useSafeArea` deliberately leaves the bottom edge to the
    // sheet — the send button sat under the on-screen buttons on any phone
    // that still has them.
    final bottom = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      nexBottomInset(context),
    );
    final listening = recorder != null;
    final Widget row;
    if (listening || transcribing) {
      row = _VoiceBar(
        key: const ValueKey('voice'),
        recorder: recorder,
        review: voiceReview,
        onDone: onVoiceDone,
        onCancel: onVoiceCancel,
      );
    } else {
      row = Row(
        key: const ValueKey('text'),
        children: [
          Expanded(
            // A Persian sentence with an English word in it used to scramble
            // as it was typed and read back correctly the moment it was sent:
            // the field had one direction for everything in it, the bubble
            // one per line. [NexTextField] follows the paragraph being
            // written, which is what the bubble does.
            //
            // Enter makes a new line, not a send: a prompt is prose, and the
            // field already grows to five lines for exactly that. The button
            // beside it is the only thing that sends — the same division the
            // capture sheet's checklist makes. A physical Enter (desktop, or
            // a phone with a keyboard) still sends, caught here rather than by
            // the action, with Shift+Enter kept for the line it used to be.
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is! KeyDownEvent) return KeyEventResult.ignored;
                final isEnter =
                    event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter;
                if (!isEnter || HardwareKeyboard.instance.isShiftPressed) {
                  return KeyEventResult.ignored;
                }
                onSend();
                return KeyEventResult.handled;
              },
              child: NexSurface(
                key: const ValueKey('chat-composer-surface'),
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(NexRadius.xl),
                child: NexTextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: nexComposerDecoration(
                    context,
                    hint: l10n.chatHint,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          // One button, two jobs: the microphone while the box is empty, send
          // once there is something in it — so speaking is the first thing
          // offered, and never sits beside a send button it could be
          // mistaken for.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final speak = onSpeak != null && value.text.trim().isEmpty;
              return AnimatedSwitcher(
                duration: NexMotion.standard,
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: sending && onStop != null
                    ? IconButton.filled(
                        key: const ValueKey('stop-chat'),
                        onPressed: onStop,
                        tooltip: l10n.chatStop,
                        icon: const Icon(Icons.stop_rounded),
                      )
                    : speak
                    ? IconButton.filled(
                        key: const ValueKey('mic'),
                        onPressed: sending ? null : onSpeak,
                        tooltip: l10n.chatSpeak,
                        icon: const Icon(Icons.mic_none),
                      )
                    : IconButton.filled(
                        key: const ValueKey('send'),
                        onPressed: sending ? null : onSend,
                        tooltip: l10n.chatSend,
                        icon: const Icon(Icons.arrow_upward),
                      ),
              );
            },
          ),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        NexSpacing.md + bottom,
      ),
      child: AnimatedSwitcher(duration: NexMotion.standard, child: row),
    );
  }
}

/// The composer while the assistant is being spoken to: cancel, the voice
/// as it is heard with the time, and done. Then, in the same place, the
/// words being read off the recording.
class _VoiceBar extends StatefulWidget {
  const _VoiceBar({
    super.key,
    required this.recorder,
    required this.review,
    required this.onDone,
    required this.onCancel,
  });

  /// Null once the recording has stopped and is being read.
  final AudioRecorder? recorder;
  final bool review;
  final VoidCallback onDone;
  final VoidCallback onCancel;

  @override
  State<_VoiceBar> createState() => _VoiceBarState();
}

class _VoiceBarState extends State<_VoiceBar> {
  final _watch = Stopwatch()..start();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && widget.recorder != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recorder = widget.recorder;
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final seconds = _watch.elapsed.inSeconds;
    final elapsed = nexDigits(
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
      persian: persian,
    );
    return Row(
      children: [
        IconButton(
          onPressed: recorder == null ? null : widget.onCancel,
          tooltip: l10n.cancel,
          icon: const Icon(Icons.close),
        ),
        const SizedBox(width: NexSpacing.xs),
        Expanded(
          child: SizedBox(
            height: 48,
            child: NexSurface(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(NexRadius.xl),
              padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
              child: recorder == null
                  ? Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          // Frozen at half-turned under reduce-motion (F-08).
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: MediaQuery.disableAnimationsOf(context)
                                ? 0.5
                                : null,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.chatTranscribing,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: NexColors.swipeDelete,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        Semantics(
                          liveRegion: true,
                          label: l10n.recordingElapsed(elapsed),
                          child: Text(
                            elapsed,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: NexSpacing.md),
                        Expanded(
                          child: SizedBox(
                            height: 28,
                            child: NexLiveWaveform(
                              recorder: recorder,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(width: NexSpacing.sm),
        IconButton.filled(
          onPressed: recorder == null ? null : widget.onDone,
          tooltip: widget.review ? l10n.chatVoiceDone : l10n.chatSend,
          icon: Icon(widget.review ? Icons.check : Icons.arrow_upward),
        ),
      ],
    );
  }
}
