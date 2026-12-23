import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import 'nex_dialog.dart';
import 'draft_guard.dart';
import 'nex_paragraph_editor.dart' show nexNormalizedEditorText;
import 'nex_text_field.dart';

/// Capturing a checklist: one text field, one item per line.
///
/// Not a list of rows with an "add item" button. Nex's capture surface is a
/// field you type into and leave, and a checklist is the one note type where
/// that is *also* the fastest way to write one — five things to buy is five
/// lines and one Enter each, where five rows is five taps into five fields.
/// The rows appear afterwards, on the card and in the detail sheet, where
/// ticking them is what you came back for.
///
/// Enter always breaks a line here, whatever the Enter-submits preference is
/// set to: this is the one capture where a newline is the whole point.
///
/// A new list is kept the way a text capture is: there is no Capture button,
/// and closing the sheet — the ×, back or a swipe — keeps what was typed. An
/// empty sheet keeps nothing. The draft is written as you type, so a sheet
/// the system closed comes back with its lines.
///
/// The same sheet edits an existing list. Pass [initial] and it opens with
/// those items, one per line, with a Save button and the discard question,
/// like the note editor. A second
/// editor was the alternative and would have been a second answer to "what
/// does a checklist look like while you are writing it" — and the answer
/// this one gives (lines, not rows) is the reason adding, removing and
/// retyping items all work here without a single affordance to discover.
///
/// The ticks are not in the text and cannot be: they are carried across by
/// `restoreTicks` when the caller saves. Ticking is what the detail sheet is
/// for, and putting `[x]` markers in front of every line to preserve them
/// would have made the editor show its storage format.
class ChecklistCaptureSheet extends StatefulWidget {
  const ChecklistCaptureSheet({
    super.key,
    required this.preferences,
    this.initial,
    this.draftKey = 'checklist-new',
  });

  final NexPreferences preferences;

  /// The items to open with, for an edit. Null is a fresh capture.
  final List<ChecklistItem>? initial;
  final String draftKey;

  @override
  State<ChecklistCaptureSheet> createState() => _ChecklistCaptureSheetState();
}

class _ChecklistCaptureSheetState extends State<ChecklistCaptureSheet>
    with NexDraftGuard<ChecklistCaptureSheet> {
  String get _draftKey => widget.draftKey;
  @override
  void discardDraft() {
    _closing = true;
    widget.preferences.editorDrafts?.clear(_draftKey);
  }

  @override
  bool get hasUnsavedChanges => _editing && _text.text != _savedText;

  /// The saved items as the editor holds them: well-formed UTF-16, every
  /// line break one `\n`.
  ///
  /// The field repairs a Windows line ending or a broken UTF-16 unit an old
  /// sync left when it opens the list, and a comparison against the raw join
  /// read that repair as an edit the person never made — an untouched list
  /// asked about unsaved changes and left a recovery draft behind that
  /// described nothing. Seeding the controller with this text also makes the
  /// field's own opening pass a no-op. Saving re-parses the items from the
  /// editor's text either way, so what a Save writes is unchanged.
  late final String _savedText = nexNormalizedEditorText(
    widget.initial?.map((item) => item.text).join('\n') ?? '',
  );
  final TextEditingController _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      final lines = _savedText;
      // Caret at the end, explicitly: the field autofocuses, and an edit that
      // opens with the cursor in front of the first word is one that starts
      // by making you scroll to where you meant to type.
      _text.value = TextEditingValue(
        text: lines,
        selection: TextSelection.collapsed(offset: lines.length),
      );
    }
    final draft = widget.preferences.editorDrafts?.read(_draftKey)?['text'];
    if (draft is String) {
      if (draft == _savedText) {
        // The draft already says what the saved list says: nothing unsaved,
        // and no reason to bring an old copy back later.
        widget.preferences.editorDrafts?.clear(_draftKey);
      } else {
        // The caret carried across, for the same reason [initial] sets it
        // explicitly above: assigning `.text` resets the selection to
        // invalid, which the editor reads as the start of the text — an edit
        // that opens in front of the first character is one that starts by
        // scrolling to where you meant to type.
        _text.value = TextEditingValue(
          text: draft,
          selection: TextSelection.collapsed(offset: draft.length),
        );
      }
    }
    _lastText = _text.text;
    _itemCount = ValueNotifier<int>(_countItems(_lastText));
    _dirty = _lastText != _savedText;
    _text.addListener(_onChanged);
  }

  @override
  void dispose() {
    _text.removeListener(_onChanged);
    // A note can be closed before the 300 ms debounce. Persist the last
    // pending draft and cancel its timer, the same as the note and snippet
    // editors, so recovery survives closing the sheet entirely.
    widget.preferences.editorDrafts?.flushPending();
    _itemCount.dispose();
    _text.dispose();
    super.dispose();
  }

  /// The text as the chrome below last saw it.
  ///
  /// A `TextEditingController` notifies when the **selection** moves as well
  /// as when the text does, and dragging a selection handle is a stream of
  /// selection changes. Rebuilding on every notification rebuilt this sheet
  /// underneath the drag, frame after frame, which is what makes selecting
  /// text feel like it is fighting back. Nothing the rebuild is for depends
  /// on where the caret is — it is the parsed items and whether there is
  /// anything to save — so the text is what is watched.
  /// The note editor has carried this shape since v1.13.0; this is the last
  /// of the stragglers.
  String _lastText = '';
  late final ValueNotifier<int> _itemCount;
  bool _dirty = false;

  static int _countItems(String text) {
    if (text.isEmpty) return 0;
    var count = 0;
    var lineHasText = false;
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit == 0x0A || unit == 0x0D) {
        if (lineHasText) {
          count++;
          lineHasText = false;
        }
        continue;
      }
      if (!lineHasText && unit != 0x20 && unit != 0x09) {
        final isSpace =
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
        if (!isSpace) lineHasText = true;
      }
    }
    if (lineHasText) count++;
    return count;
  }

  void _onChanged() {
    if (_closing) return;
    final text = _text.text;
    if (text == _lastText) return;
    _lastText = text;
    // The items as they were saved. Back at them, there is nothing unsaved
    // to recover; clearing the draft here is what keeps a stale one from
    // resurfacing the next time the list is opened.
    if (text == _savedText) {
      widget.preferences.editorDrafts?.clear(_draftKey);
    } else {
      widget.preferences.editorDrafts?.writeSoon(_draftKey, {'text': text});
    }
    _itemCount.value = _countItems(text);
    final nextDirty = text != _savedText;
    if (_editing && nextDirty != _dirty) {
      setState(() => _dirty = nextDirty);
    } else {
      _dirty = nextDirty;
    }
  }

  bool get _editing => widget.initial != null;

  List<ChecklistItem> get _items => parseChecklist(_text.text);

  // Set before the pop and never cleared: during the exit animation the
  // buttons are still on screen and still tappable, and a second tap on a
  // Save that has not visibly answered yet popped the *underlying* page —
  // the capture sheet closes the same race with its own flag.
  bool _closing = false;

  void _submit() {
    if (_closing) return;
    _closing = true;
    if (widget.preferences.haptics) HapticFeedback.selectionClick();
    Navigator.pop(context, _items);
  }

  /// Closing a new list keeps it — see the class comment.
  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.pop(context, _items);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final body = NexSheetBody(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                nexNoteTypeIcon('checklist'),
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Text(l10n.checklist, style: theme.textTheme.titleMedium),
              ),
              // Beside the title it counts (UX-07). No × here: like every
              // sheet it closes by swipe, by a tap outside, or by back.
              ValueListenableBuilder<int>(
                valueListenable: _itemCount,
                builder: (context, count, _) => count == 0
                    ? const SizedBox.shrink()
                    : Text(
                        l10n.checklistItemCount(count),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: NexTextField(
              controller: _text,
              autofocus: true,
              maxLines: null,
              // Never TextInputAction.send, whatever the capture preference
              // says — see the class comment.
              textInputAction: TextInputAction.newline,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                hintText: l10n.checklistHint,
                border: InputBorder.none,
              ),
            ),
          ),
          if (_editing) ...[
            const SizedBox(height: NexSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              // An edit may legitimately empty the list — that is how the
              // last line gets deleted — so Save is never disabled.
              child: FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.check, size: 18),
                label: Text(l10n.save),
              ),
            ),
          ],
        ],
      ),
    );
    if (_editing) return guardDraft(body);
    // A new list: back and swipe close the sheet the way the × does, keeping
    // the lines rather than dropping them.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: body,
    );
  }
}
