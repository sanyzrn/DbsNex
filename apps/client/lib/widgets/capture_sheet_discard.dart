part of 'capture_sheet.dart';

enum _DiscardChoice { draft, recording }

extension _CaptureDiscard on _CaptureSheetState {
  Future<void> _askDiscard() async {
    if (_askingDiscard ||
        _closing ||
        _scheduling ||
        _reminding ||
        pasting ||
        (!_voiceOn && !hasPhotos && controller.text.trim().isEmpty)) {
      return;
    }
    _askingDiscard = true;
    final mixed = _voiceOn && controller.text.trim().isNotEmpty;
    final l = AppLocalizations.of(context);
    final captureRoute = ModalRoute.of(context);
    final hadFocus = _fieldFocus.hasFocus;
    Future<bool>? pending;

    void choose(BuildContext dialogContext, _DiscardChoice choice) {
      if (!mounted ||
          _closing ||
          ModalRoute.of(dialogContext)?.isCurrent != true) {
        return;
      }
      // Disable the editor before the dialog relinquishes focus. Otherwise
      // the navigator can restore its keyboard while the sheet is leaving.
      _fieldFocus.canRequestFocus = false;
      _set(() => _closing = true);
      // A route removed during deletion must not settle the old words again.
      // Set the guard before the dialog's result or its exit animation.
      final work = _discard(choice);
      pending = _settling = work;
      Navigator.of(dialogContext).pop(choice);
    }

    try {
      final choice = await nexShowDialog<_DiscardChoice>(
        context: context,
        compactMotion: true,
        awaitDismissal: true,
        builder: (ctx) => NexAlertDialog(
          title: Text(l.duplicateLinkDiscardDraft),
          content: NexDialogBody(
            child: Text(mixed ? l.captureDiscardBoth : l.captureDiscardBody),
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (ModalRoute.of(ctx)?.isCurrent == true) {
                  Navigator.of(ctx).pop();
                }
              },
              child: Text(l.cancel),
            ),
            if (mixed)
              TextButton(
                onPressed: () => choose(ctx, _DiscardChoice.recording),
                child: Text(l.captureDiscardVoiceOnly),
              ),
            TextButton(
              onPressed: () => choose(ctx, _DiscardChoice.draft),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              child: Text(mixed ? l.duplicateLinkDiscardDraft : l.discard),
            ),
          ],
        ),
      );
      final work = pending;
      if (!mounted || choice == null || work == null) return;
      final discarded = await work;
      if (!mounted) return;
      if (discarded && choice == _DiscardChoice.draft) {
        // The text is retired, not submitted. Keep the successful settlement
        // through dispose so no old snapshot can be committed a second time.
        // Never pop whichever route happens to be on top: the capture sheet
        // can only remove its own route, after the dialog is fully gone.
        _set(() => _allowClose = true);
        if (captureRoute is PopupRoute<Object?> && captureRoute.isActive) {
          final navigator = captureRoute.navigator;
          if (captureRoute.isCurrent) {
            nexDismissKeyboard(context);
            navigator?.pop();
          } else {
            navigator?.removeRoute(captureRoute);
          }
        }
        await widget.services.refreshTimeline();
        return;
      }
      _settling = null;
      _fieldFocus.canRequestFocus = true;
      _set(() => _closing = false);
      // A late IME update is ignored while the confirmed delete is in flight.
      // Only a failed deletion restores that text to the normal write path.
      if (!discarded && controller.text != _latestText) {
        changed(controller.text);
      }
      if (!_voiceOn && (hadFocus || mixed)) _fieldFocus.requestFocus();
    } finally {
      _askingDiscard = false;
    }
  }

  Future<bool> _discard(_DiscardChoice choice) async {
    String? sourceId;
    var retiring = false;
    try {
      if (_voiceOn) await _stopVoice(keep: false);
      if (choice == _DiscardChoice.recording) return true;
      // The first character already owns a database receipt. Drain both
      // queues before retiring it, including a failed conversion's copy.
      debounce?.cancel();
      await draft;
      await _writes;
      // A lost insert reply can leave a receipt even without a local id.
      sourceId =
          noteId ??
          (await widget.services.worker.capturedFor('draft-$_draftId'))?.id;
      if (_conversion case final pending?) {
        await widget.services.deleteNote(pending.note.id, refresh: false);
        final purged = await widget.services.purgeNote(pending.note.id);
        if (!purged && await widget.services.noteExists(pending.note.id)) {
          throw StateError('Discarded conversion is still active');
        }
        _conversion = null;
        _conversionKey = newUuidV7();
      }
      retiring = true;
      await _retireDraft(sourceId, discard: true);
      // The sheet is going away. Leave its editor visually intact until it
      // exits; _retireDraft cleared every persisted source and _settling
      // prevents dispose from saving the old text again.
      return true;
    } catch (error) {
      // Retirement completes the journal before removing the receipt. If
      // either database operation fails, re-establish the recovery backstop
      // and undo a partial soft-delete without losing the live editor text.
      if (retiring) {
        if (sourceId != null) {
          try {
            if (!await widget.services.noteExists(sourceId)) {
              await widget.services.undelete(sourceId, refresh: false);
            }
          } catch (restoreError) {
            unawaited(
              NexCrashLog.handled('capture.discard.restore', restoreError),
            );
          }
        }
        if (_kind != CaptureKind.link && _latestText.trim().isNotEmpty) {
          try {
            await widget.services.captureJournal.write(
              _draftId,
              _wireContent(_latestText),
            );
          } catch (journalError) {
            unawaited(
              NexCrashLog.handled('capture.discard.journal', journalError),
            );
          }
        }
      }
      unawaited(NexCrashLog.handled('capture.discard', error));
      _fail();
      return false;
    }
  }
}

/// An independently positioned 48dp target spanning the existing sheet
/// gutter and the narrow composer inset. Only the small glyph sits inside
/// the composer; the target never overlaps the editor.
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
                alignment: AlignmentDirectional.topStart,
                padding: const EdgeInsetsDirectional.only(
                  top: NexSpacing.sm,
                  start: NexSpacing.sm,
                ),
                onPressed: onPressed,
              )
            : const SizedBox.expand(),
      ),
    );
  }
}
