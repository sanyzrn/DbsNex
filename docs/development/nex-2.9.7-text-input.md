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

## 5. Floating menu separation

Four menu families share three values in
`packages/ui/lib/widgets/nex_popup_menu.dart`: `nexMenuScrim` (10% black),
`nexMenuShadow` and `nexMenuElevation` (8). They are the card's hold menu
(`MenuAnchor`), the detail sheet's More actions (`nexShowMenuAbove`), a link's
context menu (`nexShowContextMenu`) and a page's ⋮ menu
(`NexPopupMenuButton`).

The hold menu paints the scrim in an overlay layer above the page but below
its panel, wrapped in `IgnorePointer`: it only paints, so the menu's rows and
the `MenuAnchor`'s outside-tap region keep receiving taps. The three
route-backed menus push a transparent `DialogRoute` whose `barrierColor` is
the same scrim *before* their own route, so the scrim is route-owned, sits
under the panel, and fades in and out with the platform animation. The scrim
route is popped only once it is the route on top, after the menu above it has
closed.

All four surfaces carry an `outlineVariant` hairline and elevation 8 in light,
dark and minimal; liquid glass keeps its own edge and stays flat. No backdrop
blur is added, so the scrim costs one rectangle to paint.

## 6. Caret and focus lifecycle

The caret overlay is now `_NexCaretOverlayBuilder`, a document layer that
stays in the overlay list and listens to the editor's focus node. While the
field is unfocused it builds an empty box, which disposes Super Editor's blink
controller; while focused it builds `CaretDocumentOverlay` with the themed
caret. The layer is not swapped in and out of `documentOverlayBuilders`:
doing that mid-focus-change tears an element out during the frame and trips
Flutter's focus-scope invariant. Losing focus also hides Android's expanded
handles, collapsed handle, magnifier and toolbar, and the iOS toolbar. Text
and selection stay in the controller, so returning to the field restores the
caret without losing anything typed.

## 7. Keyboard configuration

`NexTextField` no longer defaults every field to the multiline keyboard. With
no explicit value, a field is single-line when `maxLines == 1` and it is not
expanding: that gets `TextInputType.text` and `TextInputAction.done`. Anything
else gets `TextInputType.multiline` and `TextInputAction.newline`. An explicit
`keyboardType` or `textInputAction` always wins, so numeric, date, URL and
email fields keep their keys, and a field that wants Next or Send still gets
it. Prompt Studio's title and category, the habit unit, and the security
account label are single-line; the body, notes and slot values remain
paragraph fields where Enter inserts a line break.

Regression tests: `test/nex_editor_focus_test.dart` (one caret across two
editors, selection preserved across focus changes),
`test/nex_text_field_keyboard_test.dart` (text/Done, multiline/Newline,
specialised keys, explicit action), `test/nex_menu_scrim_test.dart` (all four
menu families in light, dark, minimal and glass: scrim, surface colour,
elevation, hairline, and a row that still takes its tap), and a Prompt Studio case in
`test/modules/prompt_studio/studio_widget_test.dart` that reads the real title
and body IME configuration.

## 8. What was not validated

Not validated: no device was available. The soft-keyboard magnifier, handle
behaviour under a real finger and IME composition on Android hardware are
covered by host geometry tests and Super Editor's own gesture path, not by a
physical run. The iOS handle drawing was not changed.
