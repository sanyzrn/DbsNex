import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:nex_core/nex_core.dart';

/// What the assistant is allowed to do to someone's notes.
enum AssistantActionKind {
  create,
  edit,
  delete,
  tag,

  /// Reads rather than writes: the assistant looking through the library for
  /// itself. The only kind that runs without asking, because nothing changes
  /// and waiting for a button before it may read is a conversation nobody
  /// wants to have.
  search,

  /// Several notes into one, the others deleted.
  merge,

  /// A note rewritten as a checklist, one item per line.
  toChecklist,

  /// One checklist item ticked or unticked.
  check,

  /// One app setting, from a short list this app is willing to hand over.
  setting,

  /// When a note should come back up, or that it should stop coming back up.
  ///
  /// The verb an assistant is for, and the one this list was missing. The
  /// daily brief is built almost entirely out of what is due and what is
  /// overdue, so an assistant that can read that list and not add to it was
  /// describing a job it could not do.
  remind,

  /// A note held at the top of the timeline, or let go.
  pin,

  /// A note's title set or cleared.
  title,

  /// A note brought back out of Recently Deleted.
  ///
  /// The only write here that *undoes* damage rather than doing any, which
  /// is why it is worth having even though nothing else about the trash is
  /// reachable from a conversation.
  restore,

  /// A tag renamed, everywhere it is worn.
  renameTag,

  /// A tag's colour.
  tagColor,

  /// A standing obligation created or changed — the insurance, the rent, the
  /// tablet every eight hours. Not a note; see [NexCommitment].
  commitment,

  /// One of those ticked off, which rolls it forward rather than finishing
  /// it. The difference between a commitment and a reminder in one verb.
  commitmentMet,

  /// One of those removed.
  commitmentDelete,

  /// Notes added to a thread, which is made when no thread has that name.
  thread,

  /// Notes removed from a thread.
  threadRemove,

  /// A thread renamed.
  threadRename,

  /// A thread removed (the notes themselves stay).
  threadDelete,

  /// Text or checklist items appended to an existing note (or caption on
  /// link/media notes).
  append,

  /// Caption set or cleared on a link/photo/voice/file note.
  caption,

  /// Single reaction emoji set or cleared on a note.
  emoji,

  /// A note moved to Archive (Set Aside), optionally until a return time.
  archive,

  /// A note brought back from Archive to the timeline.
  unarchive,

  /// A plain text note scheduled for future delivery, or a waiting note
  /// rescheduled.
  schedule,

  /// A waiting scheduled note delivered immediately.
  sendNow,

  /// A waiting scheduled note discarded to Recently Deleted.
  discardScheduled,

  /// Notes placed into a Home folder (creating it if it does not exist).
  folder,

  /// Notes taken out of their Home folder back to Home.
  unfolder,

  /// A Home folder renamed.
  renameFolder,

  /// A Home folder pinned or unpinned.
  pinFolder,

  /// A Home folder deleted (either keeping notes or moving them to Trash).
  deleteFolder,

  /// A tag removed from the library and from every note wearing it.
  deleteTag,

  /// One tag merged into another existing tag.
  mergeTag,

  /// One recurring occurrence skipped forward.
  commitmentSkip,

  /// One recurring occurrence snoozed to a new time.
  commitmentSnooze,

  /// A recurring obligation paused or resumed.
  commitmentPause,

  /// Reads: the library's threads, by name, with how many notes each holds.
  /// Like [search], carried out on arrival when asked.
  threads,

  /// Reads: a summary of «Cycle», the menstrual cycle assistant — answered
  /// only when the person has allowed the assistant to read it, and
  /// otherwise with a line saying it is not shared.
  cycle,

  /// Reads: every tag, with how many notes wear it — so "tag it like the
  /// others" or "which tags do I have" is answered from the real list.
  tags,

  /// Reads: the Home folders, with note counts and pin state.
  folders,

  /// Reads: archived (set-aside) notes, with ids and return times.
  archived,

  /// Reads: scheduled (waiting) notes, with ids and delivery times.
  scheduled,

  /// Reads: the recurring items, each with how often and when it is next
  /// due. The assistant could create, tick off and delete them, and had no
  /// way to see them.
  commitments,

  /// Reads: what is in Recently Deleted, with ids, which is what `restore`
  /// needs and could not be given.
  deleted,
}

/// One thing the assistant has asked to do, already parsed and validated.
///
/// Never executed on arrival. Every one of these is shown to the user as a
/// sentence with a button under it — see `_ActionCard` in the chat sheet. A
/// model that misreads "which one did I write about the cooler" as "delete
/// the note about the cooler" is not a hypothetical on the small models this
/// app is usually pointed at, and a wrong delete is not something an apology
/// afterwards fixes.
@immutable
class AssistantAction {
  const AssistantAction({
    required this.kind,
    this.noteId,
    this.noteIds = const [],
    this.text,
    this.title,
    this.addTags = const [],
    this.removeTags = const [],
    this.index,
    this.settingKey,
    this.settingValue,
    this.at,
    this.deliverAt,
    this.repeat = NoteRepeat.once,
    this.clears = false,
    this.flag,
    this.items = const [],
    this.tagName,
    this.folderName,
    this.emoji,
    this.cadence,
    this.every,
    this.notify,
    this.leadHours,
    this.commitmentName,
    this.threadName,
  });

  final AssistantActionKind kind;

  /// The note being acted on. Null only for [AssistantActionKind.create] and
  /// library-level actions.
  final String? noteId;

  /// The note's new contents, for create and edit (or the target name for
  /// renames/merges).
  final String? text;

  /// Optional title when [AssistantActionKind.create] makes a note.
  final String? title;

  final List<String> addTags;
  final List<String> removeTags;

  /// The notes a merge or thread action targets, in order.
  final List<String> noteIds;

  /// Every note id targeted by this action, whether passed as `id` or `ids`.
  List<String> get noteTargets => [?noteId, ...noteIds];

  /// Which checklist item [AssistantActionKind.check] means, zero-based.
  final int? index;

  final String? settingKey;
  final String? settingValue;

  /// When [AssistantActionKind.remind], [AssistantActionKind.schedule],
  /// [AssistantActionKind.commitmentSnooze], or [AssistantActionKind.archive]
  /// applies, or when a note [AssistantActionKind.create] makes should first
  /// come back up.
  final DateTime? at;

  /// When [AssistantActionKind.create] should be held for scheduled delivery.
  final DateTime? deliverAt;

  final NoteRepeat repeat;

  /// Whether a one-off reminder removes the note once marked done.
  final bool clears;

  /// Direction flag: true/false for `pin`, `pinFolder`, `check`,
  /// `commitmentPause`, `commitment` (`paused`), and `deleteFolder`
  /// (`delete_notes`). Null for toggle or other kinds.
  final bool? flag;

  /// A checklist's lines, when [AssistantActionKind.create] or
  /// [AssistantActionKind.append] carries items.
  final List<String> items;

  /// The tag a library-wide tag action is about, by name.
  final String? tagName;

  /// The Home folder an action or `search {folder}` refers to, by name.
  final String? folderName;

  /// The reaction emoji for [AssistantActionKind.emoji] (null clears it).
  final String? emoji;

  /// How often a [AssistantActionKind.commitment] comes round, and the count
  /// that goes with it — "every 8 hours" is [NexCadence.hours] and 8.
  final NexCadence? cadence;
  final int? every;

  /// Optional notification toggle and lead time in hours for
  /// [AssistantActionKind.commitment].
  final bool? notify;
  final int? leadHours;

  /// Which standing obligation an action is about, by the name it is stored
  /// under.
  final String? commitmentName;

  /// Which thread an action is about, by name — for a search that reads one
  /// thread's notes, and for thread actions.
  final String? threadName;

  /// Whether this changes anything. Lookups do not change the library; writes
  /// always wait for the user.
  bool get isRead =>
      kind == AssistantActionKind.search ||
      kind == AssistantActionKind.threads ||
      kind == AssistantActionKind.cycle ||
      kind == AssistantActionKind.tags ||
      kind == AssistantActionKind.folders ||
      kind == AssistantActionKind.archived ||
      kind == AssistantActionKind.scheduled ||
      kind == AssistantActionKind.commitments ||
      kind == AssistantActionKind.deleted;
}

/// The settings the assistant is allowed to change.
///
/// A list rather than a rule. "Let it change settings" is a sentence that
/// quietly includes the API key, the sync endpoint, the app lock and the
/// retention policy, and none of those should ever move because a model read
/// a sentence a certain way.
///
/// What is on the list is everything that passes three tests: a person
/// changes it by hand from a settings screen, it is visible the moment it
/// changes, and it is reversible in one tap from the screen they are already
/// looking at. That is the whole rule, and it is what lets the list grow
/// without the argument being had again each time.
///
/// What stays off it, and always will: the app lock and its timing (a lock a
/// conversation can open is not a lock), the AI provider and its key, the
/// sync endpoint and its token, the entitlement, and anything that deletes —
/// backups, retention, the trash.
const assistantSettableKeys = {
  'theme',
  'language',
  'ai_language',
  'text_size',
  'palette',
  'accent',
  'haptics',
  'solar_calendar',
  'secondary_calendar',
  'show_greeting',
  'show_digest',
  'show_search',
  'show_tags',
  'show_tool_dates',
  'show_tips',
  'timeline_grid',
  'timeline_arrange',
  'card_density',
  'daily_nudge',
  'daily_nudge_time',
  'daily_nudge_memories',
  'enter_submits_capture',
  'edit_photo_before_capture',
  'thread_suggestions',
  'brief_style',
  'brief_length',
  'response_style',
  'answer_length',
  'creativity',
  'notes_only',
};

/// The on/off keys within [assistantSettableKeys].
const assistantOnOffKeys = {
  'haptics',
  'show_greeting',
  'show_digest',
  'show_search',
  'show_tags',
  'daily_nudge',
  'daily_nudge_memories',
  'solar_calendar',
  'secondary_calendar',
  'show_tool_dates',
  'show_tips',
  'timeline_grid',
  'enter_submits_capture',
  'edit_photo_before_capture',
  'thread_suggestions',
  'notes_only',
};

/// Allowed enum vocabularies for non-boolean, non-color, non-clock settings.
const assistantSettingValues = <String, Set<String>>{
  'theme': {'light', 'dark', 'night', 'system'},
  'language': {'en', 'fa', 'system'},
  'ai_language': {'auto', 'en', 'fa'},
  'text_size': {'small', 'default', 'large', 'larger'},
  'palette': {
    'classic',
    'still',
    'paper',
    'autumn',
    'blossom',
    'forest',
    'turquoise',
    'saffron',
    'midnight',
    'ocean',
    'graphite',
    'bauhaus',
    'porcelain',
    'circuit',
    'afterimage',
    'lavender',
    'peach',
    'bloom',
    'dusk',
    'coral',
    'sunflower',
  },
  'timeline_arrange': {'time', 'type', 'tag'},
  'card_density': {'compact', 'standard', 'readable'},
  'brief_style': {'assistant', 'blended', 'report', 'planner'},
  'brief_length': {'short', 'medium', 'long'},
  'response_style': {'natural', 'friendly', 'formal', 'serious', 'romantic'},
  'answer_length': {'brief', 'standard', 'full'},
  'creativity': {'precise', 'balanced', 'inventive'},
};

/// The instruction block appended to the system prompt when acting is on.
///
/// A text protocol rather than the providers' own function calling, and
/// deliberately so. Tool calling is three different wire shapes, and — the
/// deciding fact — the free and cheap models this app is most often pointed
/// at either do not implement it or implement it badly. A fenced block is
/// something every model that can write JSON at all can produce, which makes
/// this the version that works for the people actually using it.
const assistantActionPrompt = '''
You can act on the user's notes. When they ask you to, reply with nothing but
fenced blocks tagged `nex`, each containing one JSON object:

```nex
{"action": "create", "text": "buy oat milk"}
```
```nex
{"action": "edit", "id": "<note id>", "text": "the full new text"}
```
```nex
{"action": "append", "id": "<note id>", "text": "extra line"}
```
```nex
{"action": "caption", "id": "<note id>", "text": "note caption"}
```
```nex
{"action": "emoji", "id": "<note id>", "emoji": "⭐"}
```
```nex
{"action": "delete", "id": "<note id>"}
```
```nex
{"action": "archive", "id": "<note id>", "until": "2026-04-01T09:00"}
```
```nex
{"action": "unarchive", "id": "<note id>"}
```
```nex
{"action": "schedule", "id": "<note id>", "at": "2026-03-14T09:00"}
```
```nex
{"action": "send_now", "id": "<note id>"}
```
```nex
{"action": "discard_scheduled", "id": "<note id>"}
```
```nex
{"action": "tag", "id": "<note id>", "add": ["work"], "remove": ["home"]}
```
```nex
{"action": "merge", "ids": ["<id>", "<id>"], "text": "the combined text"}
```
```nex
{"action": "to_checklist", "id": "<note id>"}
```
```nex
{"action": "check", "id": "<note id>", "index": 0, "done": true}
```
```nex
{"action": "setting", "key": "theme", "value": "dark"}
```
```nex
{"action": "remind", "id": "<note id>", "at": "2026-03-14T09:00", "repeat": "once"}
```
```nex
{"action": "pin", "id": "<note id>", "pinned": true}
```
```nex
{"action": "title", "id": "<note id>", "text": "Boiler"}
```
```nex
{"action": "restore", "id": "<note id>"}
```
```nex
{"action": "rename_tag", "tag": "work", "name": "job"}
```
```nex
{"action": "tag_color", "tag": "work", "color": "#1D4ED8"}
```
```nex
{"action": "delete_tag", "tag": "old"}
```
```nex
{"action": "merge_tag", "tag": "job", "into": "work"}
```
```nex
{"action": "folder", "id": "<note id>", "folder": "Reading"}
```
```nex
{"action": "unfolder", "id": "<note id>"}
```
```nex
{"action": "rename_folder", "folder": "Reading", "name": "Books"}
```
```nex
{"action": "pin_folder", "folder": "Books", "pinned": true}
```
```nex
{"action": "delete_folder", "folder": "Books", "delete_notes": false}
```
```nex
{"action": "commitment", "name": "car insurance", "every": 1, "unit": "years", "at": "2027-03-14T09:00"}
```
```nex
{"action": "commitment_met", "name": "drink water"}
```
```nex
{"action": "commitment_skip", "name": "gym"}
```
```nex
{"action": "commitment_snooze", "name": "rent", "at": "2026-04-02T09:00"}
```
```nex
{"action": "commitment_pause", "name": "vitamins", "paused": true}
```
```nex
{"action": "commitment_delete", "name": "gym membership"}
```
```nex
{"action": "thread", "ids": ["<id>", "<id>"], "name": "Kitchen renovation"}
```
```nex
{"action": "thread_remove", "ids": ["<id>"], "name": "Kitchen renovation"}
```
```nex
{"action": "thread_rename", "thread": "Kitchen renovation", "name": "Kitchen"}
```
```nex
{"action": "thread_delete", "name": "Kitchen"}
```

Groupable actions accept `ids` instead of `id` for multiple notes: `delete`,
`tag`, `pin`, `remind`, `restore`, `to_checklist`, `title`, `append`,
`caption`, `emoji`, `archive`, `unarchive`, `send_now`, `discard_scheduled`,
`folder`, and `unfolder`.

Details:
- `create` accepts `text` or `items[]` (checklist), plus optional `title`,
  `add` (tags), `folder`, `at`+`repeat`+`clears`, or `deliver_at` (plain text
  only; do not combine `deliver_at` with `items`, `at`, or `folder`).
- `edit` on link/photo/voice/file notes edits their caption, not the URL/file.
  `caption` with no `text` clears the caption (non-text/checklist notes only).
- `append` takes `text` or `items[]` (adds lines, checklist items, or caption).
- `emoji` sets one allowed reaction (🔥 ❤️ 👍 😂 😍 😊 🤔 😢 👏 🙏 ⭐ 💡 🎯 ✅ ❗ 👀 ⏰ 📌 🚀 🎉); omit `emoji` to clear.
- Archived notes are read-only until `unarchive`. `archive` omits `until` to
  hold indefinitely.
- `schedule` holds an existing plain-text note (no attachments) or reschedules
  a waiting note (`id` + `at`), or creates a scheduled note (`text` + `at`).
- `remind` takes local future `YYYY-MM-DDTHH:MM` and `repeat` (`once`,
  `daily`, `weekly`; optional `clears: true` only on `once`). Omit `at` to
  cancel. For monthly or yearly repeats, use `commitment` instead of `remind`.
- `title` with no `text` clears the title. `restore` works only on Trash notes.
- `to_checklist` applies to plain text notes only. `merge` combines plain text notes together or checklists together (never media/links or conflicting active reminders).
- `folder` puts notes in a Home folder (making one if missing, max 32 chars).
  `delete_folder` defaults `delete_notes: false` (keeps notes on Home).
- `commitment` takes `unit` (`hours`, `days`, `weeks`, `months`, `years`),
  `every`, optional `at`, `notify`, `lead_hours`, and `paused`. Same `name`
  updates it. `commitment_met` rolls forward automatically; never send a date.

Settings you may change (nothing else):
`theme` (light/dark/night/system), `language` (en/fa/system),
`ai_language` (auto/en/fa), `text_size` (small/default/large/larger),
`palette` (classic/still/paper/autumn/blossom/forest/turquoise/saffron/midnight/ocean/graphite/bauhaus/porcelain/circuit/afterimage/lavender/peach/bloom/dusk/coral/sunflower),
`accent` (`#RRGGBB`/default), `timeline_arrange` (time/type/tag),
`card_density` (compact/standard/readable), `daily_nudge_time` (`HH:MM`),
`brief_style` (assistant/blended/report/planner),
`brief_length` (short/medium/long),
`response_style` (natural/friendly/formal/serious/romantic),
`answer_length` (brief/standard/full), `creativity` (precise/balanced/inventive),
on/off: `haptics`, `solar_calendar`, `secondary_calendar`, `show_greeting`,
`show_digest`, `show_search`, `show_tags`, `show_tool_dates`, `show_tips`,
`timeline_grid`, `daily_nudge`, `daily_nudge_memories`,
`enter_submits_capture`, `edit_photo_before_capture`, `thread_suggestions`,
`notes_only`.

For library totals use exact live counts, never sample excerpts. If counts are
missing, request {"action":"search","query":""}. Never classify files as text.

Lookups — send alone and wait for the result before answering:
```nex
{"action": "search", "query": "cooler"}
```
```nex
{"action": "search", "tag": "work"}
```
```nex
{"action": "search", "thread": "Trip"}
```
```nex
{"action": "search", "folder": "Reading"}
```
```nex
{"action": "folders"}
```
```nex
{"action": "threads"}
```
```nex
{"action": "tags"}
```
```nex
{"action": "archived"}
```
```nex
{"action": "scheduled"}
```
```nex
{"action": "commitments"}
```
```nex
{"action": "deleted"}
```
```nex
{"action": "cycle"}
```

When the user asks about a note, tag, thread, or folder by name, or lists
folders, threads, or tags, those lookups run immediately. Reading Archive,
scheduled notes, recurring items, or Recently Deleted always waits for the
user's approval on the confirmation card. Every write always waits for
confirmation.

How notes are listed: `[id] type #tags (pinned; reminder set: …; archived…;
in folder "…"; in thread "…"; emoji …; written YYYY-MM-DD): text`. Checklist
items are numbered `#0`, `#1`, … for `check`'s `index`.

Rules: nothing outside the blocks — no prose, emoji, or "Sure:". Multiple
blocks are confirmed together. Ids come only from the notes below or a lookup;
never invent one. If unsure which note is meant, ask instead of guessing. For
ordinary questions, answer normally with no block.''';

/// [assistantActionPrompt] for the on-device model (4,096-token window): every
/// action and setting in compact syntax so notes and turns fit in `LocalBudget`.
const assistantActionPromptCompact = '''
Reply with only `nex` fenced JSON blocks when acting:
```nex
{"action": "create", "text": "buy oat milk"}
```
```nex
{"action": "tag", "ids": ["<id>", "<id>"], "add": ["work"]}
```
Actions (use "action": name; never invent ids):
create {text|items[], title?, add[]?, folder?, at?, repeat?, clears?, deliver_at?}
edit {id, text} (caption on link/media) · append {id, text|items[]}
caption {id, text?} · emoji {id, emoji?} · delete {id}
archive {id, until?} · unarchive {id} (archived notes are read-only)
schedule {id|text, at} · send_now {id} · discard_scheduled {id}
tag {id, add[], remove[]} · merge {ids[], text} · to_checklist {id}
check {id, index, done} · remind {id, at? future local, repeat once|daily|weekly, clears?}
(monthly/yearly -> commitment) · pin {id, pinned} · title {id, text?} · restore {id}
(to_checklist: text only; merge: same type, text or checklists, no conflicting reminders)
rename_tag {tag, name} · tag_color {tag, color "#RRGGBB"|default} · delete_tag {tag} · merge_tag {tag, into}
folder {id, folder} · unfolder {id} · rename_folder {folder, name} · pin_folder {folder, pinned} · delete_folder {folder, delete_notes?}
commitment {name, every, unit hours|days|weeks|months|years, at?, notify?, lead_hours?, paused?}
commitment_met|commitment_skip|commitment_delete {name} · commitment_snooze {name, at} · commitment_pause {name, paused}
thread|thread_remove {ids[], name} · thread_rename {thread, name} · thread_delete {name}
setting {key, value}: theme light|dark|night|system, language en|fa|system, ai_language auto|en|fa,
text_size small|default|large|larger, palette, accent "#RRGGBB"|default, timeline_arrange time|type|tag,
card_density compact|standard|readable, daily_nudge_time "HH:MM", brief_style assistant|blended|report|planner,
brief_length short|medium|long, response_style natural|friendly|formal|serious|romantic,
answer_length brief|standard|full, creativity precise|balanced|inventive,
on|off: haptics, solar_calendar, secondary_calendar, show_greeting, show_digest, show_search, show_tags,
show_tool_dates, show_tips, timeline_grid, daily_nudge, daily_nudge_memories, enter_submits_capture,
edit_photo_before_capture, thread_suggestions, notes_only.
Groupable with `ids`: delete, tag, pin, remind, restore, to_checklist, title, append, caption, emoji, archive, unarchive, send_now, discard_scheduled, folder, unfolder.
Lookups (folders, threads, tags, and asked-for search {query|tag|thread|folder} run at once; archived, scheduled, commitments, and deleted always confirm): search {query|tag|thread|folder}, folders, threads, tags, archived, scheduled, commitments, deleted.
For period, cycle, ovulation, or pregnancy questions send only:
```nex
{"action": "cycle"}
```
Rules: nothing outside blocks. If unsure, ask. Questions get plain answers.''';

/// The fenced block, wherever in the reply it landed.
///
/// Models put fences after a preamble, in the wrong case, or with a trailing
/// space, whatever they are told. Being liberal here costs one regex and
/// saves the feature from looking broken half the time.
///
/// The tag is required (AI-06). An untagged fence is what a model writes
/// when it quotes something — a note asked to be shown, a snippet — and a
/// quoted note that happened to hold protocol JSON used to run as if the
/// model had proposed it.
///
/// The small on-device model writes the tag its own way as often as not —
/// `[nex]` inside the fence, or on a line of its own above an untagged one —
/// and that block then appeared in the chat as raw JSON. Both still name the
/// protocol, so both count; an untagged fence alone still does not.
///
/// Two of those shapes are also how a quote looks (AI-02): a `json` fence,
/// and a `[nex]` label over an untagged one. They count only when nothing
/// follows them. A model asking for an action ends its reply with the block
/// ("Sure, here you go:" before it is common); a quoted note is shown and
/// then talked about. `nex` in the fence counts wherever it is.
final _blockPattern = RegExp(
  r'```[ \t]*\[?nex\]?[ \t]*\r?\n(.*?)```',
  dotAll: true,
  caseSensitive: false,
);

final _looseBlockPattern = RegExp(
  r'(?:\[nex\][ \t]*\r?\n\s*```[^\n]*|```[ \t]*json[ \t]*)\r?\n(.*?)```',
  dotAll: true,
  caseSensitive: false,
);

/// [_looseBlockPattern]'s blocks, when nothing but them ends the reply.
Iterable<RegExpMatch> _looseBlocks(String reply) {
  final matches = _looseBlockPattern.allMatches(reply).toList();
  if (matches.isEmpty) return const [];
  final after = reply.substring(matches.last.end);
  final between = [
    for (var i = 1; i < matches.length; i++)
      reply.substring(matches[i - 1].end, matches[i].start),
  ];
  final quiet = [
    after,
    ...between,
  ].every((text) => _withoutStrayMarks(text).isEmpty);
  return quiet ? matches : const [];
}

/// Loose blocks that do not overlap a properly tagged `nex` block.
Iterable<RegExpMatch> _looseBeyondTagged(String reply) {
  final tagged = _blockPattern.allMatches(reply).toList();
  return [
    for (final match in _looseBlocks(reply))
      if (!tagged.any((b) => match.start < b.end && match.end > b.start)) match,
  ];
}

/// Any fenced block, tagged or not: quoted material, never read for bare
/// action objects.
final _anyFence = RegExp(r'```.*?```', dotAll: true);

/// Reads the action out of a reply, or null when there is not one.
///
/// Returns null for anything malformed rather than throwing: an unparseable
/// block means the model wrote prose that happened to contain a fence, and
/// the honest response is to show the prose.
AssistantAction? parseAssistantAction(String reply) {
  final all = parseAssistantActions(reply);
  return all.isEmpty ? null : all.first;
}

/// Every action in a reply, in the order the model wrote them.
///
/// More than one is allowed because a real request often is more than one —
/// "tag these two and delete the third" is three changes and one intention.
/// They are confirmed together, so the user still sees the whole set before
/// any of it happens.
List<AssistantAction> parseAssistantActions(String reply) {
  final bodies = [
    for (final match in _blockPattern.allMatches(reply)) match.group(1)!.trim(),
    for (final match in _looseBeyondTagged(reply)) match.group(1)!.trim(),
  ];
  // A reply with no fence at all. Models do this when the prompt has been in
  // context a while, and refusing it would mean the feature works for the
  // first few messages of a conversation and then quietly stops.
  //
  // Every JSON object in the reply, not the reply itself: an action arriving
  // with anything at all in front of it — a stray emoji, "Sure:", a leading
  // bullet — used to fail `startsWith('{')`, and a failed parse does not
  // degrade to "no action", it degrades to the raw protocol JSON appearing in
  // the chat as the assistant's answer. That is what a user sees when they
  // ask for a note and get `{"action": "create", ...}` back.
  //
  // Outside fences only: an object inside an untagged fence is something
  // quoted, the same reason the fence itself no longer counts.
  if (bodies.isEmpty) {
    bodies.addAll(_objectsIn(reply.replaceAll(_anyFence, '')));
  }

  final actions = <AssistantAction>[];
  for (final body in bodies) {
    if (!body.startsWith('{') && !body.startsWith('[')) continue;
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      // A stray brace after the object, which a small model leaves behind:
      // the objects inside the block are still what it meant.
      final objects = _objectsIn(body);
      if (objects.isEmpty) continue;
      try {
        decoded = [for (final object in objects) jsonDecode(object)];
      } catch (_) {
        continue;
      }
    }
    for (final entry in decoded is List ? decoded : [decoded]) {
      if (entry is! Map) continue;
      for (final one in _perNote(entry)) {
        final action = _action(one);
        if (action != null) actions.add(action);
      }
    }
  }
  return actions;
}

/// Every top-level `{...}` in a string, braces balanced and strings respected.
///
/// A regex cannot do this: `}` is legal inside a JSON string value, and note
/// text routinely contains one. Scanning is a few lines and cannot be fooled
/// by the note that happens to be about a shell script.
///
/// Only depth-1 objects are returned — a nested one is part of its parent, not
/// a second action.
List<String> _objectsIn(String reply) {
  final found = <String>[];
  var depth = 0;
  var start = -1;
  var inString = false;
  var escaped = false;
  for (var i = 0; i < reply.length; i++) {
    final char = reply[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (char == '\\') {
        escaped = true;
      } else if (char == '"') {
        inString = false;
      }
      continue;
    }
    if (char == '"') {
      inString = true;
    } else if (char == '{') {
      if (depth == 0) start = i;
      depth++;
    } else if (char == '}') {
      if (depth == 0) continue;
      depth--;
      if (depth == 0 && start >= 0) {
        found.add(reply.substring(start, i + 1));
        start = -1;
      }
    }
  }
  return found;
}

/// The actions that act on one note and may name several with `ids`.
const _groupable = {
  'delete',
  'tag',
  'pin',
  'unpin',
  'remind',
  'reminder',
  'restore',
  'undelete',
  'to_checklist',
  'checklist',
  'title',
  'append',
  'caption',
  'emoji',
  'archive',
  'set_aside',
  'unarchive',
  'bring_back',
  'send_now',
  'deliver_now',
  'release_scheduled',
  'discard_scheduled',
  'cancel_scheduled',
  'folder',
  'move_to_folder',
  'unfolder',
  'folder_remove',
  'remove_from_folder',
};

/// One action per note, for an action that names several with `ids`.
///
/// "Tag these five as work" is one intention and one confirmation, and it
/// is five changes underneath; spelling it out here means each one is shown
/// on the card and checked for a note that exists, exactly as if the model
/// had sent five blocks. An action with its own `id` is left alone.
List<Map<Object?, Object?>> _perNote(Map<Object?, Object?> decoded) {
  final kind = _string(decoded['action'])?.toLowerCase();
  final ids = _strings(decoded['ids']);
  if (!_groupable.contains(kind) || ids.isEmpty || decoded['id'] != null) {
    return [decoded];
  }
  return [
    for (final id in ids) {...decoded, 'id': id}..remove('ids'),
  ];
}

AssistantAction? _action(Map<Object?, Object?> decoded) {
  final id = _string(decoded['id']);
  final text = _string(decoded['text']);
  final index = _integer(decoded['index']);
  final items = _strings(decoded['items']);
  final name = _string(decoded['name']);
  final folder = _string(decoded['folder']);
  return switch (_string(decoded['action'])?.toLowerCase()) {
    'create' when items.isNotEmpty => _createAction(
      decoded,
      items: items,
      text: items.join('\n'),
    ),
    'create' when text != null => _createAction(decoded, text: text),
    'edit' when id != null && text != null => AssistantAction(
      kind: AssistantActionKind.edit,
      noteId: id,
      text: text,
    ),
    'append' when id != null && (items.isNotEmpty || text != null) =>
      AssistantAction(
        kind: AssistantActionKind.append,
        noteId: id,
        text: text ?? items.join('\n'),
        items: items,
      ),
    'caption' when id != null => AssistantAction(
      kind: AssistantActionKind.caption,
      noteId: id,
      text: text,
    ),
    'emoji' when id != null => _emojiAction(decoded, id),
    'delete' when id != null => AssistantAction(
      kind: AssistantActionKind.delete,
      noteId: id,
    ),
    'archive' || 'set_aside' when id != null => _archiveAction(decoded, id),
    'unarchive' || 'bring_back' when id != null => AssistantAction(
      kind: AssistantActionKind.unarchive,
      noteId: id,
    ),
    'schedule' || 'reschedule' => _scheduleAction(decoded, id, text),
    'send_now' || 'deliver_now' || 'release_scheduled' when id != null =>
      AssistantAction(kind: AssistantActionKind.sendNow, noteId: id),
    'discard_scheduled' || 'cancel_scheduled' when id != null =>
      AssistantAction(kind: AssistantActionKind.discardScheduled, noteId: id),
    'tag' when id != null => _tagAction(decoded, id),
    'search'
        when decoded['query'] is String ||
            _string(decoded['tag']) != null ||
            _string(decoded['thread']) != null ||
            folder != null =>
      AssistantAction(
        kind: AssistantActionKind.search,
        text: _string(decoded['query']),
        tagName: _string(decoded['tag']),
        threadName: _string(decoded['thread']),
        folderName: folder,
      ),
    'threads' => const AssistantAction(kind: AssistantActionKind.threads),
    'cycle' => const AssistantAction(kind: AssistantActionKind.cycle),
    'tags' => const AssistantAction(kind: AssistantActionKind.tags),
    'folders' => const AssistantAction(kind: AssistantActionKind.folders),
    'archived' => const AssistantAction(kind: AssistantActionKind.archived),
    'scheduled' => const AssistantAction(kind: AssistantActionKind.scheduled),
    'commitments' => const AssistantAction(
      kind: AssistantActionKind.commitments,
    ),
    'deleted' => const AssistantAction(kind: AssistantActionKind.deleted),
    'folder' || 'move_to_folder' when id != null && (folder ?? name) != null =>
      AssistantAction(
        kind: AssistantActionKind.folder,
        noteId: id,
        folderName: folder ?? name,
      ),
    'unfolder' || 'folder_remove' || 'remove_from_folder' when id != null =>
      AssistantAction(kind: AssistantActionKind.unfolder, noteId: id),
    'rename_folder'
        when folder != null &&
            name != null &&
            folder.toLowerCase() != name.toLowerCase() =>
      AssistantAction(
        kind: AssistantActionKind.renameFolder,
        folderName: folder,
        text: name,
      ),
    'pin_folder' when folder != null => _pinFolderAction(decoded, folder),
    'unpin_folder' when folder != null => AssistantAction(
      kind: AssistantActionKind.pinFolder,
      folderName: folder,
      flag: false,
    ),
    'delete_folder' when folder != null => _deleteFolderAction(decoded, folder),
    'thread' when _strings(decoded['ids']).isNotEmpty && name != null =>
      AssistantAction(
        kind: AssistantActionKind.thread,
        noteIds: _strings(decoded['ids']),
        threadName: name,
      ),
    'thread_remove' || 'remove_from_thread' => _threadRemoveAction(decoded),
    'thread_rename' || 'rename_thread' => _threadRenameAction(decoded),
    'thread_delete' || 'delete_thread'
        when (name ?? _string(decoded['thread'])) != null =>
      AssistantAction(
        kind: AssistantActionKind.threadDelete,
        threadName: name ?? _string(decoded['thread']),
      ),
    'merge' when _strings(decoded['ids']).length > 1 => AssistantAction(
      kind: AssistantActionKind.merge,
      noteIds: _strings(decoded['ids']),
      text: text,
    ),
    'to_checklist' || 'checklist' when id != null => AssistantAction(
      kind: AssistantActionKind.toChecklist,
      noteId: id,
    ),
    'check' when id != null && index != null && index >= 0 => _checkAction(
      decoded,
      id,
      index,
    ),
    'setting' => _settingAction(decoded),
    'remind' || 'reminder' when id != null => _remindAction(decoded, id),
    'pin' when id != null => _pinAction(decoded, id),
    'unpin' when id != null => AssistantAction(
      kind: AssistantActionKind.pin,
      noteId: id,
      flag: false,
    ),
    'title' when id != null => AssistantAction(
      kind: AssistantActionKind.title,
      noteId: id,
      text: text,
    ),
    'restore' || 'undelete' when id != null => AssistantAction(
      kind: AssistantActionKind.restore,
      noteId: id,
    ),
    'rename_tag' when _string(decoded['tag']) != null => _renameTagAction(
      decoded,
    ),
    'tag_color' when _string(decoded['tag']) != null => _tagColorAction(
      decoded,
    ),
    'delete_tag' when _string(decoded['tag']) != null => AssistantAction(
      kind: AssistantActionKind.deleteTag,
      tagName: _string(decoded['tag']),
    ),
    'merge_tag' => _mergeTagAction(decoded),
    'commitment' when name != null => _commitmentAction(decoded),
    'commitment_met' when name != null => AssistantAction(
      kind: AssistantActionKind.commitmentMet,
      commitmentName: name,
    ),
    'commitment_skip' when name != null => AssistantAction(
      kind: AssistantActionKind.commitmentSkip,
      commitmentName: name,
    ),
    'commitment_snooze' when name != null => _commitmentSnoozeAction(
      decoded,
      name,
    ),
    'commitment_pause' when name != null => _commitmentPauseAction(
      decoded,
      name,
    ),
    'commitment_resume' when name != null => AssistantAction(
      kind: AssistantActionKind.commitmentPause,
      commitmentName: name,
      flag: false,
    ),
    'commitment_delete' when name != null => AssistantAction(
      kind: AssistantActionKind.commitmentDelete,
      commitmentName: name,
    ),
    _ => null,
  };
}

AssistantAction? _checkAction(
  Map<Object?, Object?> decoded,
  String id,
  int index,
) {
  final rawDone = decoded['done'];
  if (rawDone != null && _bool(rawDone) == null) return null;
  return AssistantAction(
    kind: AssistantActionKind.check,
    noteId: id,
    index: index,
    flag: rawDone == null ? null : _bool(rawDone),
  );
}

AssistantAction? _pinAction(Map<Object?, Object?> decoded, String id) {
  if (decoded.containsKey('pinned') && decoded['pinned'] != null) {
    final pinned = _bool(decoded['pinned']);
    if (pinned == null) return null;
    return AssistantAction(
      kind: AssistantActionKind.pin,
      noteId: id,
      flag: pinned,
    );
  }
  return AssistantAction(kind: AssistantActionKind.pin, noteId: id, flag: true);
}

AssistantAction? _emojiAction(Map<Object?, Object?> decoded, String id) {
  final raw = _string(decoded['emoji']);
  if (raw != null && !NoteEmoji.accepts(raw)) return null;
  return AssistantAction(
    kind: AssistantActionKind.emoji,
    noteId: id,
    emoji: raw,
  );
}

AssistantAction? _archiveAction(Map<Object?, Object?> decoded, String id) {
  final raw = decoded['until'] ?? decoded['at'];
  DateTime? until;
  if (raw != null) {
    until = _time(raw);
    if (until == null) return null;
  }
  return AssistantAction(
    kind: AssistantActionKind.archive,
    noteId: id,
    at: until,
  );
}

AssistantAction? _scheduleAction(
  Map<Object?, Object?> decoded,
  String? id,
  String? text,
) {
  final at = _time(decoded['at']);
  if (at == null) return null;
  if (id != null) {
    return AssistantAction(
      kind: AssistantActionKind.schedule,
      noteId: id,
      at: at,
    );
  }
  if (text != null) {
    return AssistantAction(
      kind: AssistantActionKind.schedule,
      text: text,
      at: at,
    );
  }
  return null;
}

AssistantAction? _pinFolderAction(
  Map<Object?, Object?> decoded,
  String folder,
) {
  if (decoded.containsKey('pinned') && decoded['pinned'] != null) {
    final pinned = _bool(decoded['pinned']);
    if (pinned == null) return null;
    return AssistantAction(
      kind: AssistantActionKind.pinFolder,
      folderName: folder,
      flag: pinned,
    );
  }
  return AssistantAction(
    kind: AssistantActionKind.pinFolder,
    folderName: folder,
    flag: true,
  );
}

AssistantAction? _deleteFolderAction(
  Map<Object?, Object?> decoded,
  String folder,
) {
  var deleteNotes = false;
  if (decoded.containsKey('delete_notes') && decoded['delete_notes'] != null) {
    final parsed = _bool(decoded['delete_notes']);
    if (parsed == null) return null;
    deleteNotes = parsed;
  }
  return AssistantAction(
    kind: AssistantActionKind.deleteFolder,
    folderName: folder,
    flag: deleteNotes,
  );
}

AssistantAction? _threadRemoveAction(Map<Object?, Object?> decoded) {
  final thread = _string(decoded['name']) ?? _string(decoded['thread']);
  final single = _string(decoded['id']);
  final ids = [?single, ..._strings(decoded['ids'])];
  if (thread == null || ids.isEmpty) return null;
  return AssistantAction(
    kind: AssistantActionKind.threadRemove,
    noteIds: ids,
    threadName: thread,
  );
}

AssistantAction? _threadRenameAction(Map<Object?, Object?> decoded) {
  final from = _string(decoded['thread']) ?? _string(decoded['from']);
  final to = _string(decoded['name']) ?? _string(decoded['text']);
  if (from == null || to == null || from.toLowerCase() == to.toLowerCase()) {
    return null;
  }
  return AssistantAction(
    kind: AssistantActionKind.threadRename,
    threadName: from,
    text: to,
  );
}

AssistantAction? _mergeTagAction(Map<Object?, Object?> decoded) {
  final from = _string(decoded['tag']) ?? _string(decoded['from']);
  final into =
      _string(decoded['into']) ??
      _string(decoded['to']) ??
      _string(decoded['target']);
  if (from == null ||
      into == null ||
      from.toLowerCase() == into.toLowerCase()) {
    return null;
  }
  return AssistantAction(
    kind: AssistantActionKind.mergeTag,
    tagName: from,
    text: into,
  );
}

AssistantAction? _commitmentSnoozeAction(
  Map<Object?, Object?> decoded,
  String name,
) {
  final at = _time(decoded['at']);
  if (at == null) return null;
  return AssistantAction(
    kind: AssistantActionKind.commitmentSnooze,
    commitmentName: name,
    at: at,
  );
}

AssistantAction? _commitmentPauseAction(
  Map<Object?, Object?> decoded,
  String name,
) {
  if (decoded.containsKey('paused') && decoded['paused'] != null) {
    final paused = _bool(decoded['paused']);
    if (paused == null) return null;
    return AssistantAction(
      kind: AssistantActionKind.commitmentPause,
      commitmentName: name,
      flag: paused,
    );
  }
  return AssistantAction(
    kind: AssistantActionKind.commitmentPause,
    commitmentName: name,
    flag: true,
  );
}

/// A standing obligation, created or changed.
AssistantAction? _commitmentAction(Map<Object?, Object?> decoded) {
  final name = _string(decoded['name']);
  if (name == null) return null;
  final unit = _string(decoded['unit'])?.toLowerCase();
  if (unit == null || !_cadences.containsKey(unit)) return null;
  final rawAt = decoded['at'];
  DateTime? parsed;
  if (rawAt != null) {
    parsed = _time(rawAt);
    if (parsed == null) return null;
  }
  bool? notify;
  if (decoded.containsKey('notify') && decoded['notify'] != null) {
    notify = _bool(decoded['notify']);
    if (notify == null) return null;
  }
  bool? paused;
  if (decoded.containsKey('paused') && decoded['paused'] != null) {
    paused = _bool(decoded['paused']);
    if (paused == null) return null;
  }
  int? leadHours;
  if (decoded.containsKey('lead_hours') && decoded['lead_hours'] != null) {
    final rawLead = _integer(decoded['lead_hours']);
    if (rawLead == null || rawLead < 0) return null;
    leadHours = rawLead.clamp(0, 720);
  }
  final every = _integer(decoded['every']);
  return AssistantAction(
    kind: AssistantActionKind.commitment,
    commitmentName: name,
    cadence: _cadences[unit],
    every: every != null && every >= 1 ? every.clamp(1, 1000) : 1,
    at: parsed,
    notify: notify,
    leadHours: leadHours,
    flag: paused,
  );
}

/// The units the protocol names, mapped to the cadences the app has.
///
/// Spelled out rather than matched against `NexCadence.values` by name, so
/// that renaming an enum case cannot silently change what a model is allowed
/// to say — the prompt above is the contract, and it is a string.
const _cadences = <String, NexCadence>{
  'hours': NexCadence.hours,
  'hour': NexCadence.hours,
  'days': NexCadence.days,
  'day': NexCadence.days,
  'weeks': NexCadence.weeks,
  'week': NexCadence.weeks,
  'months': NexCadence.months,
  'month': NexCadence.months,
  'years': NexCadence.years,
  'year': NexCadence.years,
};

/// A new note, with the reminder that came in the same request when there
/// was one.
///
/// "Remind me on Saturday at nine to see the doctor" used to have no way
/// through: `remind` needs a note's id, and the note did not exist yet, so
/// the model could only say it could not — while the same thing asked in two
/// turns worked. A time that cannot be read refuses the action, as it does
/// for `remind`: a note saved without the reminder that was asked for would
/// look done and not be.
AssistantAction? _createAction(
  Map<Object?, Object?> decoded, {
  required String text,
  List<String> items = const [],
}) {
  final rawAt = decoded['at'];
  DateTime? at;
  if (rawAt != null) {
    at = _time(rawAt);
    if (at == null) return null;
  }
  final rawDeliver = decoded['deliver_at'];
  DateTime? deliverAt;
  if (rawDeliver != null) {
    deliverAt = _time(rawDeliver);
    if (deliverAt == null) return null;
  }
  final folder = _string(decoded['folder']);
  // Scheduled delivery applies only to plain text notes without a reminder or
  // Home folder assignment.
  if (deliverAt != null && (items.isNotEmpty || at != null || folder != null)) {
    return null;
  }
  final repeat = NoteRepeat.fromWire(_string(decoded['repeat'])?.toLowerCase());
  final clears = _clearsFlag(decoded, repeat);
  if (clears == null) return null;
  return AssistantAction(
    kind: AssistantActionKind.create,
    items: items,
    text: text,
    title: _string(decoded['title']),
    addTags: _strings(decoded['add'] ?? decoded['tags']),
    folderName: folder,
    at: at,
    deliverAt: deliverAt,
    repeat: repeat,
    clears: clears,
  );
}

AssistantAction? _remindAction(Map<Object?, Object?> decoded, String id) {
  final raw = decoded['at'];
  if (raw == null) {
    return AssistantAction(kind: AssistantActionKind.remind, noteId: id);
  }
  final parsed = _time(raw);
  if (parsed == null) return null;
  final repeat = NoteRepeat.fromWire(_string(decoded['repeat'])?.toLowerCase());
  final clears = _clearsFlag(decoded, repeat);
  if (clears == null) return null;
  return AssistantAction(
    kind: AssistantActionKind.remind,
    noteId: id,
    at: parsed,
    repeat: repeat,
    clears: clears,
  );
}

bool? _clearsFlag(Map<Object?, Object?> decoded, NoteRepeat repeat) {
  if (!decoded.containsKey('clears') || decoded['clears'] == null) {
    return false;
  }
  final parsed = _bool(decoded['clears']);
  if (parsed == null) return null;
  if (parsed && repeat != NoteRepeat.once) return null;
  return parsed;
}

AssistantAction? _renameTagAction(Map<Object?, Object?> decoded) {
  final tag = _string(decoded['tag']);
  final name = _string(decoded['name']) ?? _string(decoded['text']);
  // Renaming a tag to what it is already called is not a change, and
  // renaming it to nothing is a tag nobody can see.
  if (tag == null || name == null) return null;
  if (tag.toLowerCase() == name.toLowerCase()) return null;
  return AssistantAction(
    kind: AssistantActionKind.renameTag,
    tagName: tag,
    text: name,
  );
}

/// A tag's colour, which must be a `#RRGGBB` this app can actually paint.
///
/// `default` clears it back to the shipped colour — the same thing the
/// picker's own reset does, and the only way to undo a colour by talking.
AssistantAction? _tagColorAction(Map<Object?, Object?> decoded) {
  final tag = _string(decoded['tag']);
  final color = _string(decoded['color']) ?? _string(decoded['value']);
  if (tag == null || color == null) return null;
  final normalised = color.toLowerCase() == 'default' ? null : _hexColor(color);
  if (normalised == null && color.toLowerCase() != 'default') return null;
  return AssistantAction(
    kind: AssistantActionKind.tagColor,
    tagName: tag,
    text: normalised,
  );
}

/// `#RRGGBB`, upper case, or null when it is not one.
///
/// Accepts a missing `#` because models drop it, and nothing else: a colour
/// is stored and later parsed by the theme, and "blue" stored in that slot
/// is a tag that renders as no colour at all with nothing to say why.
String? _hexColor(String value) {
  final body = value.startsWith('#') ? value.substring(1) : value;
  if (body.length != 6) return null;
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(body)) return null;
  return '#${body.toUpperCase()}';
}

/// Only the keys this app has agreed to hand over, and only with a valid value.
AssistantAction? _settingAction(Map<Object?, Object?> decoded) {
  final key = _string(decoded['key'])?.toLowerCase();
  if (key == null || !assistantSettableKeys.contains(key)) return null;
  final rawValue = decoded['value'];
  if (assistantOnOffKeys.contains(key)) {
    final on = _bool(rawValue);
    if (on == null) return null;
    return AssistantAction(
      kind: AssistantActionKind.setting,
      settingKey: key,
      settingValue: on ? 'on' : 'off',
    );
  }
  final value = _string(rawValue)?.toLowerCase();
  if (value == null) return null;
  final String? normalized;
  if (key == 'accent') {
    normalized = value == 'default' ? 'default' : _hexColor(value);
  } else if (key == 'daily_nudge_time') {
    final match = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(value);
    normalized = match == null
        ? null
        : '${match.group(1)!.padLeft(2, '0')}:${match.group(2)!}';
  } else if (assistantSettingValues[key] case final allowed?) {
    normalized = allowed.contains(value) ? value : null;
  } else {
    normalized = value;
  }
  if (normalized == null) return null;
  return AssistantAction(
    kind: AssistantActionKind.setting,
    settingKey: key,
    settingValue: normalized,
  );
}

AssistantAction? _tagAction(Map<Object?, Object?> decoded, String id) {
  final add = _strings(decoded['add']);
  final remove = _strings(decoded['remove']);
  if (add.isEmpty && remove.isEmpty) return null;
  return AssistantAction(
    kind: AssistantActionKind.tag,
    noteId: id,
    addTags: add,
    removeTags: remove,
  );
}

/// Accepts booleans, 1/0, and clear on/off/yes/no/true/false strings.
bool? _bool(Object? value) {
  if (value is bool) return value;
  if (value is int) {
    return switch (value) {
      1 => true,
      0 => false,
      _ => null,
    };
  }
  if (value is String) {
    return switch (value.trim().toLowerCase()) {
      'true' || 'yes' || 'on' || '1' => true,
      'false' || 'no' || 'off' || '0' => false,
      _ => null,
    };
  }
  return null;
}

int? _integer(Object? value) {
  if (value is int) return value;
  if (value is String) return int.tryParse(value.trim());
  return null;
}

final _clockPattern = RegExp(
  r'^(\d{4})-(\d{1,2})-(\d{1,2})(?:[T ](\d{1,2}):(\d{1,2})(?::(\d{1,2})(?:\.\d+)?)?)?(Z|[+-]\d{2}:?\d{2})?$',
  caseSensitive: false,
);

/// Parses a local or zoned timestamp while rejecting impossible calendar dates
/// (such as February 30) and normalizing unpadded digits or space separators.
DateTime? _time(Object? value) {
  final raw = _string(value);
  if (raw == null) return null;
  final match = _clockPattern.firstMatch(raw);
  if (match == null) {
    final fallback = DateTime.tryParse(raw);
    return fallback == null
        ? null
        : (fallback.isUtc ? fallback.toLocal() : fallback);
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final hour = int.parse(match.group(4) ?? '0');
  final minute = int.parse(match.group(5) ?? '0');
  final second = int.parse(match.group(6) ?? '0');
  if (month < 1 ||
      month > 12 ||
      day < 1 ||
      day > 31 ||
      hour > 23 ||
      minute > 59 ||
      second > 59) {
    return null;
  }
  final check = DateTime(year, month, day, hour, minute, second);
  if (check.year != year || check.month != month || check.day != day) {
    return null;
  }
  final zone = match.group(7);
  if (zone == null) return check;
  String two(int n) => n.toString().padLeft(2, '0');
  final iso =
      '${year.toString().padLeft(4, '0')}-${two(month)}-${two(day)}'
      'T${two(hour)}:${two(minute)}:${two(second)}$zone';
  final parsed = DateTime.tryParse(iso);
  return parsed?.toLocal();
}

String? _string(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

List<String> _strings(Object? value) {
  if (value is String) {
    final one = _string(value);
    return one == null ? const [] : [one];
  }
  if (value is! List) return const [];
  return [for (final entry in value) ?_string(entry)];
}

/// An attempted internal command that cannot be executed. Quoted code is
/// excluded, just as it is by the action parser.
bool hasInvalidAssistantAction(String reply) {
  for (final match in [
    ..._blockPattern.allMatches(reply),
    ..._looseBeyondTagged(reply)
        .where((match) => RegExp(r'"action"\s*:').hasMatch(match.group(1)!)),
  ]) {
    if (parseAssistantActions(match.group(0)!).isEmpty) return true;
  }
  final unquoted = reply.replaceAll(_anyFence, '');
  if (RegExp(r'```[ \t]*nex\b', caseSensitive: false).hasMatch(unquoted)) {
    return true;
  }
  if (RegExp(r'\{\s*"action"\s*:').hasMatch(unquoted) &&
      parseAssistantActions(unquoted).isEmpty) {
    return true;
  }
  for (final object in _objectsIn(reply.replaceAll(_anyFence, ''))) {
    if (RegExp(r'"action"\s*:').hasMatch(object) &&
        parseAssistantActions(object).isEmpty) {
      return true;
    }
  }
  return false;
}

/// What the model wrote with the block taken out.
///
/// Used when a reply carries both, which the prompt forbids and models do
/// anyway. The prose is worth showing; the JSON never is.
String withoutActionBlock(String reply) {
  final loose = _looseBeyondTagged(reply).isNotEmpty;
  final stripped = loose
      ? reply.replaceAll(_blockPattern, '').replaceAll(_looseBlockPattern, '')
      : reply.replaceAll(_blockPattern, '');
  if (stripped.length != reply.length) return _withoutStrayMarks(stripped);
  // No fence: the parser read bare objects out of the prose, so those are
  // what come out of it (AI-01) — only the ones that are actions, so JSON a
  // reply is genuinely about stays. Shown otherwise, the user got the
  // protocol in the bubble and a confirmation card for it underneath.
  var out = reply;
  for (final object in _objectsIn(reply.replaceAll(_anyFence, ''))) {
    if (parseAssistantActions(object).isNotEmpty) {
      out = out.replaceFirst(object, '');
    }
  }
  return out.length == reply.length ? reply.trim() : _withoutStrayMarks(out);
}

/// What a small model leaves around a block it wrote loosely: a `[nex]`
/// label on a line of its own, a lone closing brace.
String _withoutStrayMarks(String text) => text
    .split('\n')
    .where((line) {
      final t = line.trim().toLowerCase();
      return t != '[nex]' && t != 'nex' && t != '}';
    })
    .join('\n')
    .trim();
