part of 'nex_paragraph_editor.dart';

class _NexImeActions extends DeltaTextInputClientDecorator {
  _NexImeActions(this.onAction, this.receive);
  final ValueChanged<KeyboardInsertedContent>? Function() receive;

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {
    if (action == ParagraphMessenger.command) {
      final image = ParagraphMessenger.pending;
      if (image != null && identical(ParagraphMessenger.receiver, receive)) {
        insertContent(image);
      }
      return;
    }
    super.performPrivateCommand(action, data);
  }

  @override
  void insertContent(KeyboardInsertedContent content) {
    if (_documentClient != null) receive()?.call(content);
  }

  final ValueChanged<TextInputAction> onAction;
  DocumentImeInputClient? _documentClient;

  @override
  set client(DeltaTextInputClient? value) {
    super.client = value;
    if (value != null) {
      ParagraphMessenger.receiver = receive;
    } else if (identical(ParagraphMessenger.receiver, receive)) {
      ParagraphMessenger.receiver = null;
    }
    _documentClient = value is DocumentImeInputClient ? value : null;
  }

  @override
  void performAction(TextInputAction action) {
    super.performAction(action);
    onAction(action);
  }

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> deltas) {
    final client = _documentClient;
    if (client == null ||
        deltas.length < 2 ||
        !deltas.any(_splitsGraphemeOnDelete)) {
      super.updateEditingValueWithDeltas(deltas);
      return;
    }

    final selection = client.selection.value;
    final document = client.textDeltasDocumentEditor.document;
    final node = selection == null ? null : document.getNode(selection.extent);
    final current = client.currentTextEditingValue;
    // Paragraph joins and Super Editor's synthetic prefix have their own
    // editing rules. Rebase only a coherent batch within one text node.
    if (selection == null ||
        node is! ParagraphNode ||
        selection.base.nodeId != selection.extent.nodeId ||
        !current.text.endsWith(node.text.toPlainText())) {
      super.updateEditingValueWithDeltas(deltas);
      return;
    }

    final batch = _rebaseImeBatch(
      deltas,
      current,
      contentStart: current.text.length - node.text.length,
    );
    if (batch == null) {
      super.updateEditingValueWithDeltas(deltas);
      return;
    }

    // One forwarded batch stays one undo transaction. Super Editor compares
    // against the forwarded deltas to decide whether to update the keyboard.
    // If those already describe the editor's final value, send it explicitly
    // because the real keyboard still has the original result.
    final connection = client.imeConnection.value;
    super.updateEditingValueWithDeltas(batch.deltas);
    final actual = client.currentTextEditingValue;
    if (connection != null &&
        connection.attached &&
        actual == batch.forwarded &&
        actual != batch.platform) {
      connection.setEditingState(actual);
    }
  }
}

bool _splitsGraphemeOnDelete(TextEditingDelta delta) =>
    delta is TextEditingDeltaDeletion &&
    !delta.deletedRange.isCollapsed &&
    (!nexIsGraphemeBoundary(delta.oldText, delta.deletedRange.start) ||
        !nexIsGraphemeBoundary(delta.oldText, delta.deletedRange.end));

typedef _RebasedImeBatch = ({
  List<TextEditingDelta> deltas,
  TextEditingValue forwarded,
  TextEditingValue platform,
});

_RebasedImeBatch? _rebaseImeBatch(
  List<TextEditingDelta> deltas,
  TextEditingValue initial, {
  required int contentStart,
}) {
  var platform = initial;
  var forwarded = initial;
  // These keyboard offsets name the extra units the editor already removed.
  // Their lengths are the drift between the two views of this paragraph.
  var omitted = <TextRange>[];
  var widened = false;
  final rebased = <TextEditingDelta>[];

  for (final delta in deltas) {
    if (delta.oldText != platform.text) return null;
    final (range, inserted) = switch (delta) {
      TextEditingDeltaDeletion() => (delta.deletedRange, ''),
      TextEditingDeltaReplacement() => (
        delta.replacedRange,
        delta.replacementText,
      ),
      TextEditingDeltaInsertion() => (
        TextRange.collapsed(delta.insertionOffset),
        delta.textInserted,
      ),
      TextEditingDeltaNonTextUpdate() => (null, ''),
      _ => (null, ''),
    };
    if (range == null && delta is! TextEditingDeltaNonTextUpdate) return null;

    final before = forwarded.text;
    var start = 0;
    var end = 0;
    final text = _wellFormedText(inserted);
    if (range != null) {
      if (range.start < contentStart ||
          !range.isNormalized ||
          range.end > platform.text.length ||
          text.contains(nexLineBreaks) ||
          text == '\t') {
        return null;
      }
      start = _imeOffsetWithoutOmissions(range.start, omitted);
      end = _imeOffsetWithoutOmissions(range.end, omitted);
      if (start == end) {
        // Keep Super Editor's caret affinity rules for insertions inside a
        // cluster. Such an insertion can reorder units, which this map of
        // deleted units does not represent.
        if (text.isNotEmpty &&
            start != contentStart &&
            !nexIsGraphemeBoundary(before, start)) {
          return null;
        }
      } else {
        start = math.max(
          contentStart,
          nexSnapGrapheme(before, start, upstream: true),
        );
        end = nexSnapGrapheme(before, end, upstream: false);
      }

      final left = _imeOffsetWithOmissions(start, omitted);
      final right = _imeOffsetWithOmissions(end, omitted);
      widened = widened || left < range.start || right > range.end;
      // Both streams remove the requested range. The additional units that
      // the document removed are still present in the keyboard's next text.
      omitted = _imeOmissionsAfterEdit(
        [
          ...omitted,
          if (left < range.start) TextRange(start: left, end: range.start),
          if (right > range.end) TextRange(start: range.end, end: right),
        ],
        range,
        inserted.length,
      );
    }

    int offset(int value) =>
        value < 0 ? value : _imeOffsetWithoutOmissions(value, omitted);
    final selection = delta.selection.copyWith(
      baseOffset: offset(delta.selection.baseOffset),
      extentOffset: offset(delta.selection.extentOffset),
    );
    final composing = delta.composing.isValid
        ? TextRange(
            start: offset(delta.composing.start),
            end: offset(delta.composing.end),
          )
        : delta.composing;
    final edit = TextRange(start: start, end: end);
    final TextEditingDelta adjusted;
    if (range == null || (edit.isCollapsed && text.isEmpty)) {
      adjusted = TextEditingDeltaNonTextUpdate(
        oldText: before,
        selection: selection,
        composing: composing,
      );
    } else if (edit.isCollapsed) {
      adjusted = TextEditingDeltaInsertion(
        oldText: before,
        insertionOffset: start,
        textInserted: text,
        selection: selection,
        composing: composing,
      );
    } else if (text.isEmpty) {
      adjusted = TextEditingDeltaDeletion(
        oldText: before,
        deletedRange: edit,
        selection: selection,
        composing: composing,
      );
    } else {
      adjusted = TextEditingDeltaReplacement(
        oldText: before,
        replacedRange: edit,
        replacementText: text,
        selection: selection,
        composing: composing,
      );
    }
    rebased.add(adjusted);
    platform = delta.apply(platform);
    forwarded = adjusted.apply(forwarded);
  }

  return widened
      ? (deltas: rebased, forwarded: forwarded, platform: platform)
      : null;
}

int _imeOffsetWithoutOmissions(int offset, List<TextRange> omitted) {
  var result = offset;
  for (final gap in omitted) {
    if (offset <= gap.start) break;
    result -= math.min(offset, gap.end) - gap.start;
  }
  return result;
}

int _imeOffsetWithOmissions(int offset, List<TextRange> omitted) {
  for (final gap in omitted) {
    // At the joined edge use the first corresponding keyboard offset.
    if (offset <= gap.start) break;
    offset += gap.end - gap.start;
  }
  return offset;
}

List<TextRange> _imeOmissionsAfterEdit(
  List<TextRange> omitted,
  TextRange edit,
  int insertedLength,
) {
  final shift = insertedLength - (edit.end - edit.start);
  final ranges = <TextRange>[
    for (final gap in omitted) ...[
      if (gap.start < edit.start)
        TextRange(start: gap.start, end: math.min(gap.end, edit.start)),
      if (gap.end > edit.end)
        TextRange(
          start: math.max(gap.start, edit.end) + shift,
          end: gap.end + shift,
        ),
    ],
  ]..sort((a, b) => a.start.compareTo(b.start));
  final merged = <TextRange>[];
  for (final range in ranges) {
    if (merged.isNotEmpty && range.start <= merged.last.end) {
      final previous = merged.removeLast();
      merged.add(
        TextRange(
          start: previous.start,
          end: math.max(previous.end, range.end),
        ),
      );
    } else {
      merged.add(range);
    }
  }
  return merged;
}
