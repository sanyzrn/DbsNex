part of 'capture_sheet.dart';

enum _DiscardChoice { draft, recording }

extension _CaptureDiscard on _CaptureSheetState {
  Future<void> _askDiscard() async {
    if (_askingDiscard ||
        _closing ||
        _scheduling ||
        _reminding ||
        pasting ||
        (!_voiceOn && controller.text.trim().isEmpty)) {
      return;
    }
    _askingDiscard = true;
    final mixed = _voiceOn && controller.text.trim().isNotEmpty;
    final l = AppLocalizations.of(context);
    try {
      final choice = await nexShowDialog<_DiscardChoice>(
        context: context,
        builder: (ctx) => NexAlertDialog(
          title: Text(l.duplicateLinkDiscardDraft),
          content: NexDialogBody(
            child: Text(mixed ? l.captureDiscardBoth : l.captureDiscardBody),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.cancel),
            ),
            if (mixed)
              TextButton(
                onPressed: () => Navigator.pop(ctx, _DiscardChoice.recording),
                child: Text(l.captureDiscardVoiceOnly),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _DiscardChoice.draft),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              child: Text(mixed ? l.duplicateLinkDiscardDraft : l.discard),
            ),
          ],
        ),
      );
      if (!mounted || choice == null || _closing) return;
      _set(() => _closing = true);
      // A route removed during deletion must not settle the old words again.
      final pending = _discard(choice);
      _settling = pending;
      await pending;
      if (!mounted) return;
      _settling = null;
      _set(() => _closing = false);
      if (!_voiceOn) _fieldFocus.requestFocus();
    } finally {
      _askingDiscard = false;
    }
  }

  Future<bool> _discard(_DiscardChoice choice) async {
    try {
      if (_voiceOn) await _stopVoice(keep: false);
      if (choice == _DiscardChoice.recording) return true;
      // The first character already owns a database receipt. Drain both
      // queues before retiring it, including a failed conversion's copy.
      debounce?.cancel();
      await draft;
      await _writes;
      // A lost insert reply can leave a receipt even without a local id.
      final sourceId =
          noteId ??
          (await widget.services.worker.capturedFor('draft-$_draftId'))?.id;
      if (_conversion case final pending?) {
        await widget.services.deleteNote(pending.note.id, refresh: false);
        await widget.services.purgeNote(pending.note.id);
        _conversion = null;
        _conversionKey = newUuidV7();
      }
      await _retireDraft(sourceId, discard: true);
      _linkSourceLookupFailed = false;
      _draftId = newUuidV7();
      _conversionKey = newUuidV7();
      _linkRequestText = _composingLinkPaste = null;
      _inputHeightOnSwitch = null;
      hasReminder = false;
      _codeLanguage = NexCodeLanguage.plainText;
      if (mounted && !_disposed) {
        _editorGeneration++;
        controller.language = _codeLanguage;
        controller.clear();
        unawaited(_checkClipboard());
        unawaited(widget.services.refreshTimeline());
      }
      return true;
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.discard', error));
      _fail();
      return false;
    }
  }
}

/// Keep a stable editor width while the affordance fades in and out. Its
/// glyph sits at the upper trailing corner (left in Persian); the whole
/// 48dp slot is still tappable when shown.
class _DraftDiscardCorner extends StatelessWidget {
  const _DraftDiscardCorner({
    required this.visible,
    required this.tooltip,
    required this.onPressed,
  });

  final bool visible;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final duration = NexMotion.of(context, NexMotion.standard);
    return SizedBox.square(
      dimension: nexMinTapTarget,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: NexMotion.curve,
        switchOutCurve: NexMotion.exitCurve,
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [
            for (final leaving in previous)
              ExcludeSemantics(
                child: ExcludeFocus(child: IgnorePointer(child: leaving)),
              ),
            ?current,
          ],
        ),
        child: visible
            ? IconButton(
                key: const ValueKey('capture-discard-draft'),
                tooltip: tooltip,
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                color: nexMenuErrorColor(context),
                alignment: AlignmentDirectional.topEnd,
                padding: const EdgeInsetsDirectional.only(
                  top: NexSpacing.xs,
                  end: NexSpacing.xs,
                ),
                onPressed: onPressed,
              )
            : const SizedBox.expand(),
      ),
    );
  }
}
