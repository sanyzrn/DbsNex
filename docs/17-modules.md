# Modules

> How optional features join Nex without weighing on the people who never
> want them. Decision: ADR-040.

## The idea in one paragraph

A **module** is a feature that ships inside the app but does not exist
until someone adds it. Off, it has no tile, no menu entry, no notification,
no background work, no widget and no assistant tool. It is as if it were
not installed. People add and remove modules on one page, **Tools →
Modules**: each module's card says what it is, in a few lines, and how its
data is kept. Removing a module asks once whether to keep its data, so that
adding it back finds everything where it was, or to delete it.

## Rollout (paused from 2.1.1, resumed one module at a time)

Every stored module is available as of 2.1.14: Cycle, Habits, Price Lens,
Lent & Borrowed, Quit Habits and Birthdays & occasions (2.1.11–2.1.13), then
Expenses, Gold, Words, Parking, Medicine, Warranty and Maintenance, all listed
in `nexAvailableModuleIds`. A module that is not in that list stays compiled
and registered but appears as a Soon plan without add/open/remove controls,
with its records and saved installation flags unchanged. `NexModule.available`
controls rollout independently of `isOn`; `nexModulesOn` applies both gates,
so Tools and pinned tools cannot open a paused module. Re-enable each add-on
only after its review. Newly planned modules also use the Soon badge.

Since 2.2.0 the twelve add-ons are Soon again (see `addons/README.md`).
Available now: **Cycle**, and from 2.4.0 **Pause** — a breathing break
(`lib/modules/pause_module.dart`, screens in `lib/screens/pause/`). Like Cycle
it is first-party rather than a module-kit folder, because it uses what the kit
keeps out: `just_audio` for its synthesized sound (`pause_synth.dart`, no audio
assets), haptics, and a window flag that keeps the screen on during a session.
It stores only four preferences (`module.pause.mode`, `.sound`, `.haptics` and,
from 2.8.14, `.length`), so removing it asks nothing.

## Two layers

| | Layer 1: modules | Layer 2: tracker templates |
|---|---|---|
| What it is | Dart code behind the `NexModule` contract | A JSON description run by a tracker engine in the app |
| Good for | Features with their own screens and logic: Cycle, a planner, a quit-smoking companion with the assistant | Simple trackers: water, mood, medicine, a habit, a streak |
| How it arrives | In the app update, off until added | In the app, or fetched from a signed catalogue later |
| Status | **Available from 1.99.60** (Cycle is the first) | Planned |

No layer ever downloads executable code. Flutter on Android cannot load it,
the stores Nex ships through do not allow it, and it would break the
promise that nothing reaches the phone unless asked.

## Two kinds of layer-1 module

- **Built-in modules** implement `NexModule` directly and may use anything in
  the app. Only Cycle is one, because it predates the platform and has its own
  tables, reminders and widgets.
- **Stored modules** extend `NexStoredModule`. Every module after Cycle is one.
  - It is one folder, `lib/modules/<id>/`, that sees only
    `lib/modules/module_api.dart`.
  - It keeps its data in its own `NexModuleStore`: JSON records in the shared
    `module_records` table, bound to its id.
  - Adding, removing, the keep-or-delete question and deleting the data are
    done for it.
  - A test gate (`test/module_kit_test.dart`) holds it to that, which is what
    lets a module be written by another agent and dropped in. See
    [`18-module-kit.md`](18-module-kit.md).

## The contract (layer 1)

`apps/client/lib/modules/nex_module.dart`:

| Member | What it is for |
|---|---|
| `id` | Stable and lower-case (`cycle`). It keys the preference and the tests. |
| `title`, `tagline`, `about`, `points` | The words on the module's card, from the ARB files. |
| `icon`, `hue` | The module's glyph and its `NexHue`: the same colour on its card and its Tools tile. |
| `available` | Whether this release permits use of the module, independent of saved installation. |
| `isOn(preferences)` | The saved installation choice; effective availability also requires `available`. |
| `turnOn(context, …)` | Adding it. Applies whatever it needs: reminders, its first-run questions. |
| `turnOff(context, …)` | Removing it. Asks keep-or-delete, cancels its reminders and work. Resolves to `false` if the person backed out. |
| `open(services, preferences)` | The module's own screen, opened from its tile in Tools. |

New modules use the generic preference
`NexPreferences.isModuleOn(id)` / `setModuleOn(id, on)` (`module.<id>.on`).
Cycle keeps its older `cycle.enabled` key, so nobody's Cycle switches off on
update.

Every place a module reaches — Tools tiles, reminders scheduled at launch,
home-screen widgets, the assistant's tools, settings search — asks
`isOn(preferences)` first. Off means **none** of them run.

## Adding a module

A new module is a stored module, built with the module kit
([`18-module-kit.md`](18-module-kit.md)). The steps below are for the rare
built-in one:

1. Write the feature under `lib/screens/<id>/` and its logic under
   `lib/platform/`, as any screen.
2. Implement `NexModule` in `lib/modules/<id>_module.dart`.
3. Add it to `nexModules` in `lib/modules/module_registry.dart`. That alone
   puts its card on the Modules page and, once added, its tile in Tools.
4. Gate everything it does outside its own screen — reminders, widgets,
   assistant tools, launch work — on `isOn`.
5. Give it a data-deletion path, and test both "remove, keep" and
   "remove, delete".
6. Add its guide section and changelog lines, in both languages.

## What is coming

`lib/modules/module_plans.dart` lists the modules that are not built yet.
Each has a name, a line on what it will do and a badge, Soon or Planned, and
they appear under **On the way** on the Modules page with no button. When
one is built, it leaves that list and joins `nexModules`. A row at the foot
of the page opens the feedback sheet, for ideas.

## Where things are

- `lib/modules/nex_module.dart`: the contract.
- `lib/modules/module_registry.dart`: the list of every module.
- `lib/modules/cycle_module.dart`: Cycle as a module.
- `lib/modules/nex_stored_module.dart`, `nex_module_store.dart`,
  `nex_module_strings.dart`: the base every new module extends, its storage
  and its words.
- `lib/modules/module_api.dart`: the one import a stored module may use.
- `lib/modules/module_plans.dart`: what is on the way.
- `lib/screens/modules_screen.dart`: Tools → Modules.
- `packages/data/lib/repositories/module_record_repository.dart`: the records.
- `test/modules_test.dart`: the page, adding and removing, and Tools tiles.
- `test/module_kit_test.dart`, `test/module_kit/tally/`: the gate, and its
  worked example.

### On the way: Persian calendar & prayer times (2.0.9)

`persian-calendar` is a single coming-soon plan: Solar Hijri calendar,
occasions and date conversion, prayer times for a chosen city, optional adhan
alerts and per-prayer settings. It is a catalogue preview only, not an enabled
module: it has no install/open action, location request or scheduled alert yet.


## Habit briefs and notification destinations (2.5.1)

Habits enter the home smart brief and daily-summary notification only when
`brief.useHabits` is explicitly enabled (off by default) and the module is on.
`HabitsBrief` projects at most 12 relevant active habits into names, schedules,
goals, current progress and aggregate weekly consistency. Notes, descriptions
and raw check history stay local. The same AI request receives that projection;
no extra AI request is made. Report mode uses local progress within its existing
line budget.

Mixed AI caches are marked and a separate notes-only fallback is preserved.
Disabling consent hides mixed caches immediately, rejects mixed requests already
in flight and replaces the scheduled daily-summary body. It never disables the
brief itself or an individual habit reminder.

Module reminder payloads carry module, record kind/id, reminder key and day.
A shared destination resolver handles cold and warm launches; the app lock holds
the destination until unlock. Disabled modules stay disabled, and removed or
archived items fall back to their module with an explanation.

Binary habit notifications queue an idempotent completion per habit/day before
being dismissed. The existing service graph applies the queue and rearms the
habit reminder. Amount-based habits open the existing progress form without
saving automatically. Snooze reuses the same destination and notification text,
tries exact then inexact scheduling, and preserves the original notification if
both fail. Reminder text metadata is pruned daily after 14 days.

## Pinned home summaries (2.5.3)

`PinnedTools` loads local facts only for installed, available and pinned modules.
`pinned_module_summary.dart` uses existing habit, word, occasion and cycle arithmetic
and breathing settings; it does not write module records or send AI requests.
Updates follow module/cycle change streams, relevant preferences, resume and civil
midnight. Generations discard stale loads after removal or locale changes.
The compact shelf tile keeps its icon and uses two short lines in the title slot;
module names remain in semantics. Private tools never query vault contents here.

## Notebook families: presentation, not new records (2.9.x review)

The six notebook modules share `NotebookScreen`, `_NotebookPages` and
`_NotebookEditor`, and share one page kind (`page`) and one client kind
(`client`). Round two of the notebooks review added a presentation layer only
(`apps/client/lib/widgets/notebooks/notebook_character.dart`): a record's
family decides the second sentence a row says and the recap at the head of a
saved page. It derives everything from fields the family already writes —
`person`, `visitDate`/`date`, `service`, `result`, money fields read through
`notebookOrderAmounts`, the status option, and the record's own siblings.

What this deliberately does **not** do: add a field, record kind, migration,
setting, notification, or sync path. Archive/restore, drafts, photos, CSV
import/export, calendar dues and the shared client list keep their existing
code paths. A family with an unknown module id falls back to the plain shell,
so installed modules outside these six are unaffected.

Two readings worth keeping when changing this layer: a session's place is
counted by stored date (never edit time), and a client is matched by their
stored name the way the shared list files them, so visits saved before the
client list existed still appear in a returning client's recap.
