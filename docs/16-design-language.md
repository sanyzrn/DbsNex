# Nex — Design Language

> The short, practical companion to [`05-design.md`](./05-design.md): not why Nex
> looks the way it does, but **how every new page, sheet and dialog is built** so
> it looks and behaves like the ones already there. Read it before adding a
> screen. Where a rule is enforced by a test, the test is named — breaking the
> rule fails CI with the file and line.

---

> Every family below is being brought to one fixed shape; the register of what
> is done and what is left is [`26-ui-consistency.md`](./26-ui-consistency.md).

## 1. Sheets

A sheet is anything that rises from the bottom: a picker, a list of actions, a
form that is not a whole page.

- **Always `nexShowSheet`** (`apps/client/lib/widgets/nex_dialog.dart`). Never
  `showModalBottomSheet` directly. The wrapper gives every sheet, in one place:
  - the glass (or opaque, in high contrast) surface with the `NexRadius.xl` top
    corners;
  - the drag handle;
  - the bottom safe area, so the last button is never under the navigation bar;
  - **closing by pulling the content down past the top** — not only from the
    handle. A scrolling body takes the drag before the sheet sees it; without
    this a long sheet can only be closed from its handle and reads as stuck.
  - Enforced by `test/sheet_swipe_test.dart`. The few raw sheets that predate
    the rule are listed there with their reasons; the list only shrinks.
- A sheet that guards unsaved work passes `dismissible: false, swipeToClose:
  true`: the swipe then asks the editor's `PopScope` first. A tap on the dimmed area does the same, so
  every sheet closes from outside (`test/sheet_scrim_test.dart`).
- A bottom panel that closes by swiping uses the standard top grab handle,
  not a second × or Close action. The handle can also be activated by touch,
  keyboard or a screen reader. Centred desktop panels and panels that
  cannot be swiped still need an explicit exit. Preserve actions that do
  more than close, such as stopping a recording or discarding a clip.
- Sheet content scrolls (`SingleChildScrollView` or `ListView`) and starts with
  `NexSpacing.md` padding; its title is `titleLarge`.
- A sheet that belongs to a space with its own look (see §8) wraps its content
  in that space's theme, never its own copy of the colours.

## 2. Pages

- Pushed with **`NexPageRoute`** (`packages/ui`), which carries the swipe-back
  gesture and the bottom system-gesture shield. Not `MaterialPageRoute`.
- **Let Android own the bottom-edge Home swipe.** Every new page, including
  module screens and nested pages, must keep the system gesture strip out
  of the page's hit tests without changing what it paints. `NexPageRoute`
  does this automatically. A root screen that cannot use the route should
  follow the timeline: place `NexBottomGestureShield` last over its body stack,
  with controls laid out above the system area as usual. Do not use a fixed
  height or replace the shield with layout padding. Verify a swipe starting in
  the strip does not scroll the page, a swipe starting just above does, and
  ordinary scrolling still works with the three-button navigation setting.
- A plain `AppBar` with the page's name as its title and its actions as icon
  buttons with a tooltip. A page has **one primary action**; everything else is
  secondary (an icon, a text button, a menu).
- Use the common `NexAppBar` for standard page chrome. Keep intentional
  controls fixed and out of the system insets; don't add a bar or search field
  to a page that doesn't need one.
- Use `NexSpacing.md` side gutters and the existing `NexRadius` for cards.
  Keep them consistent even on a short page that fits without scrolling.
- Use one fixed rounded viewport for page content: `NexScrollFrame` around
  the existing scroll view and its in-body overlays. Align both ends of the
  opening with the card gutters and radius, not the window. Keep the original
  card geometry, fixed headers and bottom controls, gestures and padding.
  Do not add a per-card clip that depends on the scroll offset or add
  scrolling to a short page just to get the frame. Home uses the same fixed
  shape around its live contents and transition overlays. Before the tag row
  sticks, content above it uses the app bar's rounded opening. Reveal only
  the portion of the opening occupied by the approaching tag row; when it
  sticks, keep the pills intact and round the edge below the row instead.
- Audit comparable full-page vertical scrollers, including module routes.
  Keep editors, horizontal carousels, and scrollers inside sheets or nested
  controls out of the page frame. A screen that fits still needs no forced
  scroll or filler just to show a frame.

### Preserve the reading position during content changes

On every page, a change to content height must not move the part the user is
reading. This applies to inserts, removals, expansion, collapse, and items
moving between sections, such as pinning a note.

- **Choose a stable anchor.** Use the focused content or the visible item being
  read. If neither is explicit, use the surviving visible item nearest the
  middle of the usable viewport, excluding fixed bars. If the item itself
  moves or disappears, anchor to a nearby item that remains.
- **Changes above the anchor:** Compensate for the measured height gained or
  lost above it so the anchor stays at the same vertical screen position.
- **Changes below the anchor:** Keep the scroll offset unchanged; the content
  grows or shrinks toward the bottom.
- **Changes on both sides:** Compensate only for the net height change above
  the anchor. Apply the correction before painting, including during any
  height animation, so the content never jumps and then snaps back.

For example, pinning a note while reading mid-page may add a card to the
section above and remove it from the current section. Keep a nearby, unmoved
card at the same screen position; do not scroll to the pinned section unless
the user asks to see it. Respect scroll limits and do not add scrolling to
content that already fits.

## 3. Dialogs

- Opened with **`nexShowDialog`** (`apps/client/lib/widgets/nex_dialog.dart`),
  never `showDialog`. It rises and settles in like a sheet (§6), where
  Flutter's own dialog is a 150ms fade at another speed from everything around
  it. Enforced by `test/motion_test.dart`.
- `AlertDialog` with its body in `NexDialogBody`; the cancelling action first,
  the destructive one in `colorScheme.error`, the confirming one last.
- A dialog asks one question. Anything with more than two or three fields is a
  sheet or a page.

## 4. Text a person writes

- More than one line: **`NexTextField`**. One line: inside **`NexAutoDirection`**,
  or with an explicit `textDirection` (a number, a link, a key: left to right).
- Enforced by `test/text_field_rule_test.dart` ([ADR-037](./10-decisions.md)).
- A box that filters a list is **`NexSearchField`** (`packages/ui`): the search
  icon, a clear button once there is text (which resets the list at once),
  direction from what is typed, `private` for the vault, a fixed
  `textDirection` for ids, `ground: surface` inside a box that is already
  drawn. Never a `TextField` with a search icon of its own
  (`ui_consistency_test`). The timeline's own pill — `NexSearchPill`, in the
  app bar on a phone and the list's first row in a wide window — is the one
  exception.
- A field's outline comes from the theme in every state; do not pass
  `OutlineInputBorder()` to get one (`ui_consistency_test`).

## 5. Space, shape and type

- Spacing only from `NexSpacing` (`xs` 4, `sm` 8, `md` 16, `lg` 24, `xl` 32);
  corners only from `NexRadius`. No bare numbers for either.
- Text styles only from `Theme.of(context).textTheme`; colours only from the
  `colorScheme` (or a feature's named colour function, such as
  `cyclePeriodColor`). No hex codes in a screen.
- Directional by default: `EdgeInsetsDirectional`, `AlignmentDirectional`,
  `PositionedDirectional` — every screen is read right to left in Persian.
- Numbers a person reads go through the locale's digits (`nexDigits` or the
  feature's helper): «۱۲ روز», not «12 روز».

## 6. Motion

Everything in Nex moves in one language, so a sheet, a dialog, a page, a card
and a module being added feel like the same app. The tokens are in
`NexMotion` (`packages/ui`):

| Movement | Duration | Curve | Used by |
|---|---|---|---|
| Arriving | `enter`, 300ms | `curve` (ease out) | pages, sheets, dialogs, the camera, a card arriving |
| Leaving | `exit`, 220ms | `exitCurve` (ease in) | the same things going away: always quicker than they came |
| Changing shape | `morph`, 400ms | `moveCurve` (ease in-out) | the dock turning into the selection bar, a day folding, a swiped card's glyph |
| Popping in | `pop`, 260ms | `popCurve` (a little overshoot) | a check, a badge, the selection bar's buttons landing |
| Changing state | `fast` 120, `standard` 180, `slow` 320 | `curve` | a press, a crossfade, a row growing |

- **Sheets** rise with `NexMotion.sheet` (`nexSheetRise`). **Dialogs** rise and
  settle in with the same timing (`nexShowDialog`). **Pages** slide with
  `NexPageRoute` on `enter` and back on `exit`.
- **Adding and removing** something that becomes part of the app — a module —
  is shown as an installation, not a switch: its pieces gather while a ring
  closes, then it moves to its new place (see `lib/widgets/module_install.dart`).
  Taking it out runs the same thing backwards.
- **Signature pieces** have their own choreography and say so where they are
  defined: the splash, the onboarding scenes, the living wordmark, the top
  capsule, the assistant's glow and thinking dots, Cycle's light, the recording pulse.
  Everything else uses the tokens. `test/motion_test.dart` keeps literal
  durations out of every other file.
- Short and purposeful; nothing loops forever on its own.
- Respect reduced motion: when `MediaQuery.disableAnimationsOf(context)` is
  true, appear in place. `NexMotion.of(context, duration)` does this for you.
- A test's `pumpAndSettle` must settle: a page that never stops animating is a
  page that cannot be tested — and one that tires the person looking at it.

## 7. Reach and meaning

- Touch targets at least 48dp. Every icon-only button has a `tooltip`.
- A custom-painted control (a ring, a chart) has a `Semantics` label saying
  what it shows.
- Empty states say what to do next, with the button to do it.

## 8. A space of its own

Most of Nex is calm, neutral and the person's own theme. A feature may have
**its own space** only when stepping into it should feel different — today, only
«Cycle». Such a space:

- defines its look **once**, as a theme over the app's theme (fonts, sizes and
  light/dark stay the person's), e.g. `CycleTheme` / `CycleSpace` in
  `lib/screens/cycle/cycle_space.dart`;
- uses that theme on its page, its sheets and its dialogs alike;
- builds on the same pieces as everything else — `nexShowSheet`,
  `NexPageRoute`, the spacing and radius tokens — so it behaves like the rest of
  the app even where it looks different.

### Module home pages: one hero

Every module's home page opens with **one `NexModuleHero`** (`module_hero.dart`
in the module kit): a soft wash of the module's own colour (`nexModuleAccent`,
one hue per module), its icon drawn large and faint behind, and **one large
line that is a real number or state from the person's data** — "12 days free",
"2/3 checked", "42,500,000 Toman". Never decoration alone, never a made-up
figure. Under it, a plain caption and small facts as pills; actions that belong
to it (a "Start review" button) go in its `child`. A page with nothing yet shows
no hero, only its one empty-state button. A new module gets a hue in
`_moduleHues` and a hero; the rest of the page stays calm.

### Module tabs

Use `NexModuleTabs` for peer destinations within a module. Match Habits:
one quiet capsule moves between tabs, with no gray hover or touch flash.
Keep a visible keyboard focus state, logical RTL/LTR order, and room for
labels to wrap at large text sizes; use the standard motion curve and
honor Reduce Motion. Use chips or `NexAdaptiveSegments` for filters, modes
of a single form, and individual input values instead.

The bar does not own the views: keep each module's existing selection,
scroll and draft state. If pages already swipe, keep their controller and
back behavior; pass the page animation to the bar so it follows the swipe.

### Forms ask little first

A form that needs more than two or three answers asks for the **minimum** and
puts the rest behind one button (`NexMoreDetails`, "Add details (optional)")
with a line saying what they are for — Quit Habits asks what you are quitting and when, and nothing
about money until you want it. Correcting a saved item opens everything. Nothing
a person might find private is required to begin.

### Menus

The card's hold menu is **the** menu. Every other — a page's ⋮, a tag's, a date
heading's, a link's, a picker — is drawn the same way: the same width (at least
180, at most 320), rounded `NexRadius.lg` corners on a raised surface, an icon
on every action line, the words in `bodyMedium`, and red for what destroys.

- The note hold menu lifts the card above the timeline controls. Leave the
  original slot in place and reveal the menu away from the card, down below
  it or up above it. A single light blur and stronger dim sit behind both.
  High contrast uses dimming alone. Other menus keep the standard dim.
- Build one with **`NexPopupMenuButton`** and **`nexMenuItem`** (`nexShowContextMenu`
  at a pointer). Never a bare `PopupMenuButton`, `PopupMenuItem` or `showMenu` —
  `test/menu_rule_test.dart` fails on them.
- `nexMenuItem(value:, icon:, label:, destructive:)`; leave `icon` out only for a
  menu that *chooses* a value (a currency, a repeat).
- A dropdown field's list is a menu too: give `DropdownButton` /
  `DropdownButtonFormField` `borderRadius: nexDropdownRadius` and
  `dropdownColor: nexDropdownColor(context)`.
- The theme's `popupMenuTheme` is only the floor for anything that slips
  through; it is not a reason to skip the helpers.

## 9. Before you open the pull request

- [ ] Every sheet opens with `nexShowSheet` and closes by swiping down from
      anywhere in it.
- [ ] Every page is pushed with `NexPageRoute` and has one primary action.
- [ ] Persian and English, light and dark: nothing overflows, nothing reads in
      the wrong direction.
- [ ] Dialogs open with `nexShowDialog`; every duration and curve is a
      `NexMotion` token, unless the piece is a signature one (§6).
- [ ] Adding and removing height above and below the visible anchor preserves
      the reading position from the first changed frame through the settled
      layout. Check normal and reduced motion (§2).
- [ ] Reduced motion leaves nothing moving.
- [ ] New text a person writes follows §4; a search box is `NexSearchField`.
- [ ] Every menu is `NexPopupMenuButton` + `nexMenuItem`, an icon on each line (Menus).

## 10. Shared surfaces

**Still (2.5.3)** is the flat exception to decorative treatments, selected as
an ordinary palette. `NexVisualStyle.minimal` removes decorative borders,
shadows and motifs from the shared surfaces and home controls. Keep
selection fills, user tag colours, focus/error indicators and high-contrast
outlines meaningful; other palettes retain their existing material. Its warm neutral/sage light and dark
foreground pairs are held at 4.5:1 or above by `still_theme_test.dart`.

Keep note cards and reading surfaces opaque; use `NexSurface` for shared Settings/Tools panels, `NexAppBar` for page headers, `NexAlertDialog` for confirmation dialogs and `NexPopupMenuButton` for popup menus. Liquid Glass is retired from the client; its legacy theme and surface APIs remain in the shared UI package for compatibility, but must not be reactivated by a saved preference. When using the existing `NexGlassSurface` wrapper for floating chrome or sheets, keep its plain-surface fallback and the active palette's high-contrast outline. The separate note-detail depth/blur controls are unaffected. Do not add a blur to each row of a scrolling list.

Swipe actions keep standard Material icons. A short, one-shot scale/lift pulse
acknowledges reveal and threshold changes, then returns to rest even while the
finger is held still. No custom icon geometry or drag-scrubbed animation files.
Reduced motion keeps the glyph still; action thresholds stay independent.

Small floating controls (the home dock, selection bar, card context menus and
popup menus) use `NexGlassMaterial.floating`: a higher-transmission wash and
smaller blur reveal the page beneath. Settings groups and reading sheets keep
the denser panel material. High contrast stays opaque in both cases. Measure
foreground contrast against `floatingContrastGround`, including destructive
menu labels; keep one blur around the menu rather than one per entry.

### Glass depth (2.6.24)

The fourth generation keeps the opt-in and the four films, and adds the light
that turns them into a material:

- `glassVibrancy` saturates the backdrop through a colour matrix **inside the
  same `BackdropFilter`** as the blur. The matrix preserves relative luminance,
  which is why every ink pair the wash was solved against still holds; never
  reach for a second filter or a destination-reading blend mode to get it.
- `glassEdgeWidth` draws a bevel ring inside the hairline, `glassSpecular`
  lights its top-left, and `glassBounce` lifts the bottom edge with light
  reflected off the page. The bar uses the same trio along its one exposed
  edge, plus a shallow status-bar scrim.
- `glassAura` is the wide, faint halo outside the shape; `glassAmbient` carries
  it and a contact shadow. `glassEdge` remains the four-shadow public contract
  so a mid-switch lerp cannot change its length.
- `glassGrain` adds deterministic frost only in a 16px edge band. It is never
  painted under the reading area, and the pixel tests sample the centre on
  purpose.

One `BackdropFilter` per surface, and high contrast still returns a solid
`glassOpaque` surface before any of this is built.

### Timeline changes (2.0.9)

The timeline uses Flutter's lazy `SliverAnimatedList`. Keyed subsequence matching
keeps unchanged rows and their local state; only departures and arrivals move.
Departing previews are inert and excluded from semantics. Entrances are bounded
to a viewport-sized range, and unbuilt departures use zero duration. Group folds
keep their existing animation rather than replaying a second removal. Pin moves,
filter changes, deletion and undo share this motion. Markers have a short pulse
only after a real change, with no ticker allocated on initial paint. Brief text
changes cross-fade with a small settle and one border sweep rather than four.
Glass toggles participate in the existing
theme reveal. All additions respect reduced motion and settle without idle loops.

### Appearance modes (2.6.7)

The app exposes Light, Dark, Night and System, with flat note cards and tonal
surfaces instead of decorative borders and shadows. The palette sources are
`NexSoftLightColors` in `nex_soft_appearances.dart`,
`NexSoftDarkColors` and `NexNightColors` in `nex_soft_dark.dart`.

- **Light:** `nexSoftLightTheme` uses `#FFFFFF` for the page,
  `#F4F5F8` for cards, `#E9ECF1` for elevated surfaces, `#14171C`
  for text and `#626B7A` for secondary text. The readable accent and
  filled-button role is `NexColors.accentStrongLight` (`#006DCC`);
  the default capture FAB uses `#0084F7`.
- **Dark:** `nexSoftDarkTheme` uses `#141821` for the page,
  `#1C212C` for cards, `#252B38` for elevated surfaces, `#D9DDE6`
  for text and `#98A1B5` for secondary text.
- **Night:** `nexOledNightTheme` and its public alias `nexNightTheme`
  use `#000000` for the page, `#0E0F12` for cards, `#1A1C21`
  for elevated surfaces, `#D9DDE6` for text and `#8E96A8`
  for secondary text. Night is *not* the legacy Dark renderer.
- **System:** follows the OS, selecting Soft Light or Soft Dark. Night
  requires explicit selection.

All three flat appearances keep their filled text inputs' **1 px functional
enabled outline** (`_theme`, the palette's `outline` colour), plus distinct
accent focus, error and focused-error borders. This applies only to input
boundaries; card surfaces remain flat. Contrast guards enforce 4.5:1 for
readable text and 3:1 for functional outlines; never weaken them to remove
a border. Custom accent seeds, optional Liquid Glass, high-contrast surfaces,
RTL/LTR and reduced-motion behaviour are independent of the appearance.

The Flutter app's `app.dart` and the bootstrap/recovery host use the same
Soft Light and Soft Dark renderers. Native launch colours and pre-Android-12
widget colours in `values/colors.xml` and `values-night/colors.xml` mirror
the flat Light/Dark tokens, while the icon's artwork colours and Cycle widget
palette are unchanged. Android 12+ widgets continue to use the wallpaper's
Material You overrides in `values-v31` and `values-night-v31`.
The Android night resource qualifier follows OS brightness, so it cannot
distinguish the app's explicitly selected OLED Night from Soft Dark.

The legacy `nexLightTheme` and `nexDarkTheme` remain available to library
consumers; `nexNightTheme` now delegates to `nexOledNightTheme`.
The preset gallery stays paused behind `nexThemePresetsAvailable`: preserve
stored selections and render `effectiveThemePreset` (Nex). Stored `dark`
resolves to Night without rewriting backups; new Dark stores `soft_dark`;
Night stores `night`. Read appearanceMode separately from Flutter ThemeMode
so Dark and Night can repaint even though both use dark brightness.
