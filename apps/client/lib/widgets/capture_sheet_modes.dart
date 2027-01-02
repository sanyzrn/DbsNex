part of 'capture_sheet.dart';

/// The microphone and the field: the two things the box can hold.
extension _CaptureModes on _CaptureSheetState {
  /// Check availability on entry, resume, clearing the box or switching
  /// to a kind with different rules. Only Link needs to inspect the text
  /// for a URL. Image bytes are read only on an explicit paste.
  Future<void> _checkClipboard() async {
    final check = ++_clipboardCheck;
    var has = false;
    var image = false;
    try {
      image = acceptingPhotos && hasDesktopImage;
      has = image || await Clipboard.hasStrings();
    } catch (_) {
      // A clipboard that cannot be asked is a clipboard with nothing to
      // offer; the button stays Send.
    }
    if (!mounted || check != _clipboardCheck) return;
    var fitsLink = image;
    if (!image && has && _shown == CaptureKind.link) {
      try {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        final text = (data?.text ?? '').trim();
        fitsLink = text.isNotEmpty && writtenLink(text) != null;
      } catch (_) {}
      if (!mounted || check != _clipboardCheck) return;
    }
    if (has == _clipboardAvailable && fitsLink == _clipboardFitsLink) return;
    _set(() {
      _clipboardAvailable = has;
      _clipboardFitsLink = fitsLink;
    });
  }

  /// Whether the primary button is Paste: an empty box, and a clipboard this
  /// kind can take. The link box is the one kind that asks what is in it —
  /// a line of prose is not something a link box can paste.
  bool get _canPaste =>
      !_closing &&
      !_voiceOn &&
      controller.text.trim().isEmpty &&
      !hasPhotos &&
      _clipboardAvailable &&
      (_shown != CaptureKind.link || _clipboardFitsLink);

  /// Switches what the words become. The field, its text and the keyboard
  /// stay; only the kind changes.
  void _select(CaptureKind kind) {
    if (_closing ||
        (hasPhotos &&
            (kind == CaptureKind.checklist || kind == CaptureKind.voice))) {
      return;
    }
    if (kind == CaptureKind.voice) {
      if (!_voiceOn) unawaited(_startVoice());
      return;
    }
    // While recording, the recorder's own two buttons decide what happens
    // to it — a tap on another kind is not a decision to keep or to lose it.
    if (_voiceOn || kind == _kind) return;
    _composingLinkPaste = null;
    if (kind == CaptureKind.note) _noteModeChosen = true;
    final wasCode = _kind == CaptureKind.code;
    final wasChecklist = _kind == CaptureKind.checklist;
    final wasLink = _kind == CaptureKind.link;
    final row = _inputRowKey.currentContext?.findRenderObject();
    if (widget.preferences.haptics) unawaited(HapticFeedback.selectionClick());
    _set(() {
      // Code and prose can wrap the same draft differently. Keep the viewport
      // as it was until the next edit, when it can grow with the text again.
      _inputHeightOnSwitch = row is RenderBox && row.hasSize
          ? row.size.height
          : null;
      _kind = kind;
      if (kind == CaptureKind.code &&
          _codeLanguage == NexCodeLanguage.plainText &&
          controller.text.trim().isNotEmpty) {
        if (nexSuggestCodeLanguage(controller.text) case final language?) {
          _codeLanguage = language;
        }
      }
      controller.language = kind == CaptureKind.code
          ? _codeLanguage
          : NexCodeLanguage.plainText;
    });
    // Crossing into or out of Code changes what the note is, not just what
    // the box calls itself: the same words are now wrapped in a fence, or no
    // longer are. Walk the ordinary write path so the timeline shows the kind
    // the box shows before the sheet closes.
    if ((wasCode ||
            wasLink ||
            kind == CaptureKind.code ||
            kind == CaptureKind.link) &&
        controller.text.isNotEmpty) {
      changed(controller.text);
      if (wasLink) {
        widget.preferences.editorDrafts?.clear(
          _CaptureSheetState._linkDraftKey,
        );
      }
    }
    // Checklists accept only text. Links also check for a URL.
    if (kind == CaptureKind.link ||
        wasChecklist ||
        kind == CaptureKind.checklist) {
      unawaited(_checkClipboard());
    }
  }

  /// The box turns into a recorder and starts listening.
  ///
  /// What was typed stays a note — it already is one — and comes back
  /// unchanged if the recording is discarded.
  Future<void> _startVoice() async {
    if (_voice == _Voice.on || _voiceBusy || _closing) return;
    _voiceBusy = true;
    // The keyboard goes first, while the field still has its focus to give
    // up: a field removed with the focus in it can leave the keyboard up
    // over a recorder that has nothing to type into.
    FocusManager.instance.primaryFocus?.unfocus();
    _set(() => _voice = _Voice.starting);
    final recorder = AudioRecorder();
    NexVoiceSpool? spool;
    try {
      // Say so. A denied microphone used to end the capture on the spot,
      // with no reason — and "nothing" is indistinguishable from a broken
      // control. The banner offers the settings page the permission lives on.
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        if (!mounted) return;
        _set(() => _voice = _Voice.off);
        final l10n = AppLocalizations.of(context);
        nexShowBanner(
          context,
          message: l10n.micDenied,
          actionLabel: l10n.openSettings,
          onAction: () => unawaited(openCaptureSettings()),
          kind: NexBannerKind.failed,
          haptics: widget.preferences.haptics,
        );
        _leaveIfOnlyForVoice();
        return;
      }
      // Straight to an `.m4a`, the way an attached voice clip is (1.99.93);
      // see [NexVoiceSpool.streamNewRecordings] for the spool it replaced.
      spool = await NexVoiceSpool.start(recorder, widget.services.mediaDir);
      // Closed, or discarded, while the microphone was still being asked.
      if (!mounted || _voice != _Voice.starting) {
        await spool.discard();
        await recorder.dispose();
        return;
      }
      _recorder = recorder;
      _spool = spool;
      _recordWatch
        ..reset()
        ..start();
      if (widget.preferences.haptics) {
        unawaited(HapticFeedback.mediumImpact());
      }
      _set(() => _voice = _Voice.on);
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.voice.start', error));
      try {
        await spool?.discard();
        await recorder.dispose();
      } catch (_) {}
      if (!mounted) return;
      _set(() => _voice = _Voice.off);
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).captureFailed,
        kind: NexBannerKind.failed,
      );
      _leaveIfOnlyForVoice();
    } finally {
      _voiceBusy = false;
    }
  }

  /// Ends the recording: kept as a voice note, or thrown away.
  Future<void> _stopVoice({required bool keep}) async {
    final recorder = _recorder;
    final spool = _spool;
    _recorder = null;
    _spool = null;
    _recordWatch.stop();
    final ms = _recordWatch.elapsedMilliseconds;
    if (mounted && !_disposed) {
      _set(() => _voice = _Voice.off);
    } else {
      _voice = _Voice.off;
    }
    // Still asking for the microphone: [_startVoice] sees the change and
    // throws away what it opened.
    if (recorder == null || spool == null) return;
    try {
      if (keep) {
        final path = await spool.stop();
        if (path != null) widget.onKeepVoice?.call(path, ms);
      } else {
        await spool.discard();
      }
    } catch (error) {
      if (!keep) rethrow;
      unawaited(NexCrashLog.handled('capture.voice.keep', error));
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      await recorder.dispose();
    }
  }

  /// Stop: the recording is kept, and the sheet closes with everything in
  /// it — the same as Send.
  Future<void> _keepRecording() async {
    if (_closing) return;
    if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
    await close();
  }

  void _leaveIfOnlyForVoice() {
    if (!mounted) return;
    if (widget.initialKind == CaptureKind.voice && controller.text.isEmpty) {
      unawaited(close());
    }
  }

  void _insertDailyPlan() {
    if (_closing ||
        _kind != CaptureKind.checklist ||
        controller.text.trim().isNotEmpty) {
      return;
    }
    final fa = AppLocalizations.of(context).localeName.startsWith('fa');
    final date = nexDisplayDate(
      DateTime.now(),
      solar: widget.services.solarCalendar,
      persian: fa,
    );
    final lines = fa
        ? [
            'برنامهٔ روزانه · $date',
            'اولویت امروز · ',
            '۰۰:۰۰ · قرار یا کار زمان‌دار',
            'کار بدون ساعت · ',
            'یادداشت · ',
            'مرور پایان روز · ',
          ]
        : [
            'Daily plan · $date',
            'Today’s priority · ',
            '00:00 · Appointment or time block',
            'Untimed task · ',
            'Notes · ',
            'End-of-day review · ',
          ];
    final text = lines.join('\n');
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: lines[0].length + lines[1].length + 1,
      ),
    );
    changed(text);
    _fieldFocus.requestFocus();
  }

  /// Paste into the shared editor, replacing its selection or inserting at
  /// its caret. Keep line breaks and spacing in notes and checklists.
  ///
  /// Read only when asked. Android tells the person every time an app reads
  /// the clipboard, and a sheet that did it on opening would be telling
  /// them on every capture.
  Future<void> _paste() async {
    if (_closing || pasting || _voiceOn) return;
    pasting = true;
    try {
      await _pasteOnce();
    } finally {
      pasting = false;
    }
  }

  Future<void> _pasteOnce() async {
    if (_closing) return;
    if (acceptingPhotos && pasteDesktopImage(pastePhoto)) return;
    ClipboardData? data;
    try {
      data = await Clipboard.getData(Clipboard.kTextPlain);
    } catch (error) {
      if (error is! PlatformException && error is! MissingPluginException) {
        rethrow;
      }
      if (mounted && !_closing && !_voiceOn) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureClipboardUnreadable,
          kind: NexBannerKind.failed,
        );
      }
      return;
    }
    if (!mounted || _closing || _voiceOn) return;
    var pasted = _kind == CaptureKind.link
        ? data?.text?.trim() ?? ''
        : data?.text ?? '';
    if (pasted.trim().isEmpty) {
      _set(() {
        _clipboardAvailable = false;
        _clipboardFitsLink = false;
      });
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).captureClipboardEmpty,
        kind: NexBannerKind.failed,
      );
      return;
    }
    final value = controller.value;
    if (_canInferLink && value.text.trim().isEmpty) {
      pasted = pastedLinkAddress(pasted) ?? pasted;
    }
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final text = value.text.replaceRange(
      selection.start,
      selection.end,
      pasted,
    );
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: selection.start + pasted.length,
      ),
    );
    if (_kind == CaptureKind.code) {
      _codeChanged(text);
    } else {
      _acceptEditorChange(text);
    }
    // A paste can arrive after the button took the focus from the field.
    // Hand it back only when it is really gone; asking a focused field
    // changes nothing and never closes the keyboard.
    if (!_fieldFocus.hasFocus) _fieldFocus.requestFocus();
  }

  bool get _canInferLink =>
      _kind == CaptureKind.note &&
      !hasPhotos &&
      !_noteModeChosen &&
      !_voiceOn &&
      !_closing;

  /// The paragraph editor receives both system Paste and keyboard insertions.
  /// An address arriving as one whole edit in an empty note is the signal,
  /// since Android keyboards do not identify their clipboard delta as Paste.
  void _acceptEditorChange(String text) {
    if (_canInferLink &&
        _latestText.trim().isEmpty &&
        pastedLinkAddress(text) != null) {
      if (_linkCompositionActive) {
        _composingLinkPaste = text;
      } else {
        _set(() => _kind = CaptureKind.link);
      }
    }
    changed(text);
  }

  bool get _linkCompositionActive =>
      controller.value.isComposingRangeValid &&
      !controller.value.composing.isCollapsed;

  void _finishComposingLinkPaste() {
    final pending = _composingLinkPaste;
    if (pending == null) return;
    if (!_canInferLink || controller.text != pending) {
      _composingLinkPaste = null;
      return;
    }
    if (_linkCompositionActive) return;
    _composingLinkPaste = null;
    _set(() => _kind = CaptureKind.link);
    changed(pending);
  }

  void _promoteComposingLinkBeforeClose() {
    final pending = _composingLinkPaste;
    if (pending == null) return;
    _composingLinkPaste = null;
    if (_canInferLink && controller.text == pending) {
      _kind = CaptureKind.link;
    }
  }

  /// The shared capture field keeps its text and focus across kind changes.
  Widget _field(BuildContext context, AppLocalizations l10n) {
    final kind = _kind;
    final enterSends = widget.preferences.enterSubmitsCapture;
    final link = kind == CaptureKind.link;
    final code = kind == CaptureKind.code;
    final action = switch (kind) {
      // A list is lines, and so is code: Enter starts the next one, whatever
      // the Enter-sends preference says. A snippet is never sent on Enter —
      // the code editor's Return key is the most-used key in it.
      CaptureKind.checklist || CaptureKind.code => TextInputAction.newline,
      CaptureKind.link => TextInputAction.done,
      _ => enterSends ? TextInputAction.send : TextInputAction.newline,
    };
    // Bounded rather than left to grow with `maxLines: null`: a long paste
    // used to push every tool below it straight off the bottom of the sheet,
    // with no scroll view around the whole thing to recover them. A field
    // given a height constraint from its parent scrolls its own overflow
    // internally instead of demanding more space, so capping the height
    // here is the whole fix — the tool row stays put.
    final baseMax = MediaQuery.sizeOf(context).height * 0.35;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = math.max(
          0.0,
          math.min(baseMax, constraints.maxHeight),
        );
        final lockedHeight = _inputHeightOnSwitch?.clamp(0.0, maxHeight);
        return ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: lockedHeight ?? 0,
            maxHeight: lockedHeight ?? maxHeight,
          ),
          child: Focus(
            onKeyEvent: (node, event) {
              if (code &&
                  !_closing &&
                  event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.tab &&
                  !_hardwareCodeModifier) {
                nexIndentCode(
                  controller,
                  remove: HardwareKeyboard.instance.isShiftPressed,
                );
                changed(controller.text);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: NexTextField(
              onImage: acceptingPhotos ? pastePhoto : null,
              controller: controller,
              focusNode: _fieldFocus,
              autofocus: true,
              minLines: maxHeight < 80 ? 1 : 3,
              readOnly: _closing,
              formatting: kind == CaptureKind.note,
              // Code is always left to right and fixed-width, even in a Persian
              // interface and even with Persian comments in it. Markdown stays
              // out of a code box: a fence is what the note is stored in, not
              // something the person writing a snippet has to see or maintain.
              textDirection: code ? TextDirection.ltr : null,
              monospace: code,
              // Code keeps its syntax and bracket/indent input formatter.
              inputFormatters: code ? const [NexCodeInputFormatter()] : null,
              // The same keyboard for every kind. A URL keyboard has no
              // suggestion strip, so switching to Link and back made the keyboard
              // change height under the sheet each time — the jump that made the
              // switch look broken. Links paste far more often than they are
              // typed; no autocorrect is all a typed one needs.
              keyboardType: TextInputType.multiline,
              textCapitalization: link || code
                  ? TextCapitalization.none
                  : TextCapitalization.sentences,
              autocorrect: !link && !code,
              decoration: InputDecoration(
                hintText: switch (kind) {
                  CaptureKind.checklist => l10n.checklistHint,
                  CaptureKind.code => l10n.codeHint,
                  CaptureKind.link => l10n.linkHint,
                  _ => l10n.captureHint,
                },
                border: InputBorder.none,
                // The composer owns the only surface and outline. The theme
                // supplies focused/enabled borders even when `border` is none;
                // the shared editor's decoration applies the defaults.
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: NexSpacing.sm,
                ),
              ),
              textInputAction: action,
              onChanged: code ? _codeChanged : _acceptEditorChange,
              onSubmitted: action == TextInputAction.newline
                  ? null
                  : (_) => _submit(),
            ),
          ),
        );
      },
    );
  }

  Widget _actionBar(
    BuildContext context,
    AppLocalizations l10n, {
    required CaptureKind shown,
    required bool typed,
  }) {
    final tools = !_voiceOn && !hasPhotos;
    const minOneRowWidth =
        4 * nexMinTapTarget +
        NexSpacing.sm +
        nexMinTapTarget +
        NexSpacing.xs +
        60;
    final mediaTools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Tool(
          icon: Icons.mic_none,
          label: l10n.voice,
          type: 'voice',
          selected: _voiceOn,
          onTap: tools ? () => _select(CaptureKind.voice) : null,
        ),
        _Tool(
          icon: Icons.photo_camera_outlined,
          label: l10n.camera,
          type: 'photo',
          onTap: tools ? () => unawaited(_leaveFor(widget.onCamera)) : null,
        ),
        _Tool(
          icon: Icons.photo_library_outlined,
          label: l10n.noteType('media'),
          type: 'photo',
          onTap: tools ? () => unawaited(_leaveFor(widget.onGallery)) : null,
        ),
        _Tool(
          icon: Icons.insert_drive_file_outlined,
          label: l10n.file,
          type: 'file',
          onTap: tools ? () => unawaited(_leaveFor(widget.onFile)) : null,
        ),
      ],
    );
    final rightCluster = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SideAction(
          recording: _voiceOn,
          canRemind: typed,
          hasReminder: hasReminder,
          onDailyPlan: shown == CaptureKind.checklist && !typed && !_voiceOn
              ? _insertDailyPlan
              : null,
          onRemind: () => unawaited(_remind()),
          onDiscard: _closing || _voice != _Voice.on
              ? null
              : () => unawaited(_askDiscard()),
        ),
        const SizedBox(width: NexSpacing.xs),
        _SendButton(
          kind: shown,
          showSaved: _savedOnClose,
          ready: hasPhotos || typed || _voiceOn || _canPaste || _savedOnClose,
          keepingAsNote: _keepingAsNote,
          paste: _canPaste,
          onPaste: _canPaste ? () => unawaited(_paste()) : null,
          onSend: switch (shown) {
            CaptureKind.voice =>
              _voice == _Voice.on ? () => unawaited(_keepRecording()) : null,
            // Including a link box whose words are not an address: close
            // settles them into the note they already are — see
            // [_keepingAsNote].
            _ => () => unawaited(close()),
          },
          onSchedule: !hasPhotos && shown == CaptureKind.note && typed
              ? () => unawaited(_schedule())
              : null,
        ),
      ],
    );
    // Everything below stays fully drawn while closing — the tools keep their
    // colour and the buttons their shape; the pointers are simply ignored,
    // rather than the sheet greying itself out.
    return IgnorePointer(
      ignoring: _closing,
      child: LayoutBuilder(
        builder: (context, barConstraints) =>
            barConstraints.maxWidth >= minOneRowWidth
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [mediaTools, rightCluster],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: mediaTools,
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: rightCluster,
                  ),
                ],
              ),
      ),
    );
  }
}
