# Nex 2.9.7 — the placeholder, the handles and the menu

Developer record for the text-input pass. Three visible defects shared one
cause each, and none of them was a colour that needed nudging.

## 1. Why the placeholder sat below the caret

A text field's hint is not drawn by the editor. It is drawn by
`InputDecorator`, which lays the hint out **on the input's baseline**:

```dart
if (hint != null) {
  baselineLayout(hint!, start - hint!.size.width);
}
```

`baselineLayout` asks the input render box for
`computeDistanceToActualBaseline`. A `TextField`'s `RenderEditable` answers
with the first line's baseline. The document editor's box answered `null`, so
`_RenderDecoration` substituted the bottom of the box — and the hint appeared
one line below the empty caret. Measured on a three-line capture-shaped field
with `contentPadding: vertical 8`:

| | top of the glyph line |
| --- | --- |
| first paragraph | 24.0 |
| hint | 64.0 |
| hint after the fix | 24.0 |

The fix is `_NexTextFieldBaseline` in `nex_paragraph_editor_view.dart`: a
render proxy that reports the first paragraph's measured baseline and does
nothing else. Layout, painting, hit testing and the paragraph direction cache
are untouched, so the editor's performance does not move.

The second half of the same bug is horizontal: `InputDecorator` uses the
ambient `Directionality` for the hint, so a field forced left-to-right (code,
IBAN, card numbers) inside a Persian interface put its hint on the right while
its caret waited on the left. Native fields now pass
`InputDecoration.hintTextDirection` from their own direction. The document
field's hint already follows the first paragraph, because an empty document's
fallback direction is the surface's.

## 2. Why the RTL handles felt reversed

Super Editor's Android handles are two fixed drawings: the upstream handle
points up-right and is anchored bottom-left of the selection edge; the
downstream handle points up-left and is anchored bottom-right. That assumes
the start of a selection is on the visual left. In Persian it is on the
visual right, so the handle for the start sat inside the selection and the
one for the end outside it, and the shape pointed away from the text it was
supposed to grab.

Nex now supplies `expandedHandlesBuilder` and draws both handles itself:

- one ball, centred on the selection edge, with a light ring and a soft shadow
  so it reads on light, dark and OLED surfaces;
- the edge is chosen from the **first paragraph's resolved direction** — the
  same map the layout uses — so `سلام` puts the start handle on the right and
  `Hello` puts it on the left, and a mixed selection follows its first line;
- a 44 × 44 invisible touch target around a 15 px ball;
- an eager pan recognizer that accepts at the touch slop, so a drag that
  begins on a handle belongs to the handle. A plain `PanGestureRecognizer`
  waits for the platform's pan slop, by which time the document has claimed
  the gesture: the handle moved and the selection did not.

With the ball on the line rather than below it, the handles also stay clear of
the floating toolbar, which is placed above the selection when there is room
and directly below the line when there is not. Drag accuracy is the engine's
own word/character strategy, now fed by a gesture it actually receives.

iOS keeps the platform's handles: they are already direction-neutral drawings,
and the floating cursor and lens are part of that platform's contract.

## 3. The selection toolbar

The old toolbar was a horizontally scrolling row of text buttons, with the
seven formatting commands appended to the same row's overflow. On a phone the
row scrolled when the language was long, and `Paste` and `Select all` were
offered whether or not they could do anything.

`_buildMobileToolbar` now builds:

- four 40 px icon actions — Cut, Copy, Paste, Select all — with the platform's
  localised label as tooltip and semantics label;
- a one-pixel divider and a formatting button that opens the app's shared menu
  (`NexPopupMenuButton` + `nexMenuItem`), one line per command with its icon;
- `surfaceContainerHigh`, elevation 6 with a soft themed shadow, a hairline
  `outlineVariant` border, `NexRadius.md` corners and `NexSpacing` padding;
- a `Row` in the ambient direction, so the first action is on the right in
  Persian and on the left in English. No horizontal scroll view, no pagination,
  and the widest case (five 40 px buttons) is 200 px.

Formatting is offered only over an expanded, editable selection. `Paste`
appears only after `Clipboard.hasStrings` answers yes — a question that reads
the clip's description, not its contents, so Android neither prompts nor
announces a paste just because the toolbar opened. `Select all` disappears
when the whole document is already selected. The clipboard is asked when a
selection first expands, not on every caret move; a copy in the editor records
the yes itself.

The desktop secondary-click menu stays the platform's adaptive toolbar — its
anchoring and keyboard traversal are the platform's — but reads the same
filtered, contextual item list.

## 4. Validation

Host tests added in `test/nex_text_input_polish_test.dart`:

- the hint shares the first paragraph's line box, and the empty caret in
  Persian waits on the hint's side;
- a forced left-to-right field's hint is laid out left-to-right in a Persian
  interface;
- a Persian selection's start handle is right of its end handle, both on the
  line; an English selection's is left of it;
- `Paste` is absent with an empty clipboard and present with words;
- `Select all` is absent once everything is selected.

The existing editor suites (`nex_paragraph_editor_test`,
`nex_paragraph_editor_field_test`, `nex_paragraph_editor_input_test`,
`nex_editor_audit_test`, `nex_text_field_test`, `text_format_menu_test`) pass
with the toolbar's labels checked as tooltips rather than visible text.

Not validated: no device was available. The soft-keyboard magnifier, handle
behaviour under a real finger and IME composition on Android hardware are
covered by host geometry tests and Super Editor's own gesture path, not by a
physical run. The iOS handle drawing was not changed.
