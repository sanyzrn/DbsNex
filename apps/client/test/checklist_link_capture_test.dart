import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/editor_drafts.dart';
import 'package:nex_client/platform/link_reader.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/capture_sheet.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

/// The two capture types added alongside text, voice, photo and file — from
/// the button in the capture sheet through to what the card shows.
/// The capture sheet's one field — the timeline has a search field too.
final _field = find.descendant(
  of: find.byType(CaptureSheet),
  matching: nexInputs(),
);

/// Its Send — the + button behind it is called Capture too.
final _send = find.descendant(
  of: find.byType(CaptureSheet),
  matching: find.byTooltip('Capture'),
);

void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_capture_',
      onboarded: false,
    );
    services = harness.services;
    preferences = harness.preferences;
    preferences = await NexPreferences.load();
    await preferences.setLocale('en');
    await preferences.completeOnboarding();
    await preferences.completeTour();
  });

  tearDown(() => harness.dispose());

  Future<void> openComposer(WidgetTester tester) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'one composer outline, adjacent text modes and direct media tools',
    (tester) async {
      await openComposer(tester);
      final sheet = find.byType(CaptureSheet);
      final decoration = tester
          .widget<InputDecorator>(
            find.descendant(of: _field, matching: find.byType(InputDecorator)),
          )
          .decoration;
      final defaults = decoration.applyDefaults(
        Theme.of(tester.element(_field)).inputDecorationTheme,
      );
      expect(defaults.filled, isFalse);
      expect(defaults.enabledBorder, InputBorder.none);
      expect(defaults.focusedBorder, InputBorder.none);
      Finder tool(String label) =>
          find.descendant(of: sheet, matching: find.byTooltip(label));
      final note = tool('Note');
      final checklist = tool('Checklist');
      final link = tool('Link');
      final voice = tool('Voice');
      expect(tester.getCenter(note).dy, tester.getCenter(checklist).dy);
      expect(tester.getCenter(note).dy, tester.getCenter(link).dy);
      expect(
        tester.getCenter(voice).dy,
        greaterThan(tester.getCenter(_field).dy),
      );
      for (final label in ['Camera', 'Media', 'File']) {
        expect(tool(label), findsOneWidget);
        expect(tester.getCenter(tool(label)).dy, tester.getCenter(voice).dy);
      }
      // The same field and draft survive all three text modes.
      final editor = tester.element(_field);
      await enterNexText(tester, _field, 'milk\neggs');
      for (final label in ['Checklist', 'Link', 'Note']) {
        await tester.tap(tool(label));
        await tester.pumpAndSettle();
        expect(tester.element(_field), same(editor));
        expect(nexInputController(tester, _field).text, 'milk\neggs');
      }
      await tester.tap(_send);
      await tester.pumpAndSettle();
    },
  );

  testWidgets('capture tools fit a narrow phone in either language and theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final locale in ['en', 'fa']) {
      await preferences.setLocale(locale);
      for (final theme in [ThemeMode.light, ThemeMode.dark]) {
        await preferences.setThemeMode(theme);
        await openComposer(tester);
        expect(tester.takeException(), isNull);
        final sheet = find.byType(CaptureSheet);
        expect(
          find.descendant(of: sheet, matching: find.byIcon(Icons.mic_none)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheet,
            matching: find.byIcon(Icons.photo_library_outlined),
          ),
          findsOneWidget,
        );
        // The field owns its whole row now: Paste lives in the primary
        // button instead of a column beside the words.
        final editor = tester.getRect(_field);
        expect(
          editor.width,
          greaterThan(200),
          reason: 'the field takes the composer\'s width on a 320 phone',
        );
        final send = find.descendant(
          of: sheet,
          matching: find.byKey(const ValueKey('capture-send')),
        );
        await tester.ensureVisible(send);
        await tester.pumpAndSettle();
        final button = tester.getRect(send);
        expect(button.overlaps(editor), isFalse);
        expect(button.width, greaterThanOrEqualTo(48));
        expect(button.height, greaterThanOrEqualTo(48));
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('a checklist is captured as lines and shown as rows', (
    tester,
  ) async {
    await openComposer(tester);
    // The same sheet: the kind is switched at its top, in place.
    await tester.tap(find.byTooltip('Checklist'));
    await tester.pumpAndSettle();
    expect(find.text('An item, one per line'), findsOneWidget);

    // One field, one item per line — not five taps into five separate rows.
    await enterNexText(tester, _field, 'milk\nbread\nolives');
    await tester.pumpAndSettle();
    expect(find.text('3 items'), findsOneWidget);
    await tester.tap(_send);
    await tester.pumpAndSettle();

    final notes = await services.timeline(limit: 5);
    expect(notes.single.type, NoteType.checklist);
    expect(notes.single.checklistItems.map((i) => i.text), [
      'milk',
      'bread',
      'olives',
    ]);

    // The card shows the first two, with the third counted rather than given
    // a row of its own.
    expect(find.text('milk'), findsOneWidget);
    expect(find.text('bread'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('a note already written becomes a list in place, reminder '
      'and all, leaving nothing behind', (tester) async {
    await openComposer(tester);
    await enterNexText(tester, _field, 'milk\neggs');
    await tester.pumpAndSettle();
    // Saved as a note from the first keystroke (ADR-002)…
    final draft = (await services.timeline(limit: 5)).single;
    expect(draft.type, NoteType.text);
    final due = DateTime.now().add(const Duration(days: 1)).toUtc();
    await services.setDueAt(draft.id, due);

    // …and turned into a list without typing it again.
    await tester.tap(find.byTooltip('Checklist'));
    await tester.pumpAndSettle();
    expect(find.text('2 items'), findsOneWidget);
    // A failed reminder transfer keeps the source and sheet, then reuses
    // the converted note on retry rather than making a second checklist.
    harness.db.failReminders = 1;
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsOneWidget);
    expect((await services.getById(draft.id))?.dueAt, due);
    final pending = (await services.timeline(limit: 5))
        .singleWhere((note) => note.type == NoteType.checklist);
    // Back closes it the way Send does.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final notes = await services.timeline(limit: 5);
    expect(notes.single.type, NoteType.checklist);
    expect(notes.single.id, pending.id);
    expect(notes.single.checklistItems.map((i) => i.text), ['milk', 'eggs']);
    expect(
      notes.single.dueAt?.millisecondsSinceEpoch,
      due.millisecondsSinceEpoch,
    );
    // The note it was is gone outright, not waiting in the trash.
    expect(await services.deletedNotes(), isEmpty);
    expect(await services.getById(draft.id), isNull);
  });

  testWidgets('a conversion whose reply was lost makes one list, not two', (
    tester,
  ) async {
    await openComposer(tester);
    await enterNexText(tester, _field, 'milk\neggs');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Checklist'));
    await tester.pumpAndSettle();

    // The commit lands; the reply is lost — the shape a worker that died
    // between the two takes in production. The sheet says the close
    // failed and stays open over the words.
    harness.db.failSharedReplies = 1;
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsOneWidget);
    final made = (await services.timeline(limit: 10))
        .singleWhere((note) => note.type == NoteType.checklist);

    // Sending again finds the list the first attempt already made through
    // its receipt, rather than making a second one out of the same words.
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsNothing);

    final notes = await services.timeline(limit: 10);
    final lists = notes.where((n) => n.type == NoteType.checklist).toList();
    expect(lists, hasLength(1));
    expect(lists.single.id, made.id);
    expect(lists.single.checklistItems.map((i) => i.text), ['milk', 'eggs']);
    // The draft note the words were on the way from is gone, not left
    // behind beside its own conversion.
    expect(notes.where((n) => n.type == NoteType.text), isEmpty);
  });

  // While the sheet is open its flushes no longer refresh the timeline; a
  // sheet popped from outside — the camera, gallery and file buttons do —
  // never reaches the close that refreshes once, and the timeline's own
  // refresh can run before the last write lands. The card must still end on
  // the last words (2.6.28).
  testWidgets('a sheet popped from outside leaves its last words on the card', (
    tester,
  ) async {
    await openComposer(tester);
    await enterNexText(tester, _field, 'first');
    await tester.pumpAndSettle(const Duration(milliseconds: 700));
    await enterNexText(tester, _field, 'first, and the rest');
    // Gone before the debounce: the last words are written by dispose.
    Navigator.of(tester.element(find.byType(CaptureSheet))).pop();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byType(CaptureSheet), findsNothing);
    expect(find.text('first, and the rest'), findsOneWidget);
    expect(find.text('first'), findsNothing);
  });

  testWidgets('ticking an item is an ordinary edit to the note', (
    tester,
  ) async {
    final note = (await services.captureChecklist(const [
      ChecklistItem(text: 'milk', done: false),
      ChecklistItem(text: 'bread', done: false),
    ]))!;

    await services.toggleChecklistItem(note.id, 0);

    final after = (await services.getById(note.id))!;
    expect(after.checklistItems.first.done, isTrue);
    // Same machinery as editing any other body: the revision moved and the
    // note is queued to sync again.
    expect(after.rev, greaterThan(note.rev));
    expect(after.syncState, SyncState.pending);
  });

  testWidgets('a link is normalised on the way in, and shows its host', (
    tester,
  ) async {
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();

    // No scheme, the way people actually paste.
    await enterNexText(tester, _field, 'www.example.com/a');
    await tester.pumpAndSettle();
    // The site it will open, under the box, before anything is kept.
    expect(find.text('example.com'), findsOneWidget);
    await tester.tap(_send);
    await tester.pumpAndSettle();

    final notes = await services.timeline(limit: 5);
    expect(notes.single.type, NoteType.link);
    expect(notes.single.linkUrl, 'https://www.example.com/a');
    // The `www.` is dropped for display but kept in the stored URL — the
    // first is noise to a reader, the second has to still resolve.
    expect(find.text('example.com'), findsOneWidget);
  });

  testWidgets(
    'duplicate link dismissal keeps the composer and opens the original',
    (tester) async {
      const url = 'https://Example.com/A%2fb?x=1&y=2#part';
      const text = 'Caption for the pending link $url';
      final original = (await services.captureLink(url))!;
      preferences.editorDrafts = EditorDrafts(harness.root.path);
      await openComposer(tester);
      await tester.tap(find.byTooltip('Link'));
      await tester.pumpAndSettle();
      await enterNexText(tester, _field, text);
      await tester.pumpAndSettle();
      expect((await services.timeline(limit: 5)).single.id, original.id);

      await tester.tap(_send);
      await tester.pumpAndSettle();
      expect(find.text('Link already saved'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(nexInputController(tester, _field).text, text);
      expect(preferences.editorDrafts!.read('link-new')?['text'], text);
      expect((await services.timeline(limit: 5)).single.id, original.id);

      await tester.tap(_send);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open existing'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NoteDetailSheet>(find.byType(NoteDetailSheet)).noteId,
        original.id,
      );
      final after = (await services.timeline(limit: 5)).single;
      expect(after.caption, original.caption);
      expect(after.rev, original.rev);
      expect(after.linkUrl, url);
      expect(preferences.editorDrafts!.read('link-new'), isNull);
    },
  );

  testWidgets('a deliberate link copy keeps its complete address and caption', (
    tester,
  ) async {
    const url = 'https://example.com/A?b=2&a=1#part';
    final original = (await services.captureLink(url))!;
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();
    await enterNexText(tester, _field, 'My own caption $url');
    await tester.tap(_send);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save another copy'));
    await tester.pumpAndSettle();
    final notes = await services.timeline(limit: 5);
    expect(notes, hasLength(2));
    expect(notes.map((note) => note.linkUrl), everyElement(url));
    expect(
      notes.singleWhere((note) => note.id != original.id).caption,
      'My own caption',
    );
    expect((await services.getById(original.id))?.caption, isNull);
  });

  testWidgets('a duplicate draft can be discarded without touching its match', (
    tester,
  ) async {
    const url = 'https://example.com/reading-list';
    final original = (await services.captureLink(url))!;
    preferences.editorDrafts = EditorDrafts(harness.root.path);
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();
    await enterNexText(tester, _field, 'My new caption $url');
    await tester.tap(_send);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard draft'));
    await tester.pumpAndSettle();

    expect(find.byType(CaptureSheet), findsNothing);
    final after = (await services.timeline(limit: 5)).single;
    expect(
      (after.id, after.rev, after.caption),
      (original.id, original.rev, original.caption),
    );
    expect(preferences.editorDrafts!.read('link-new'), isNull);
    await openComposer(tester);
    expect(nexInputController(tester, _field).text, isEmpty);
  });

  testWidgets('clearing Link mode removes a provisional draft from Note mode', (
    tester,
  ) async {
    await openComposer(tester);
    // Type across multiple edits; a whole address inserted into an empty
    // field in one edit would already enter Link mode.
    await enterNexText(tester, _field, 'https://');
    await enterNexText(tester, _field, 'https://example.com/draft');
    await tester.pumpAndSettle();
    expect(await services.timeline(limit: 5), hasLength(1));

    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();
    await enterNexText(tester, _field, '');
    await tester.pumpAndSettle();
    expect(await services.timeline(limit: 5), isEmpty);

    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(await services.timeline(limit: 5), isEmpty);
  });

  testWidgets('a line written around a link becomes its caption', (
    tester,
  ) async {
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();
    await enterNexText(
      tester,
      _field,
      'Friday dinner https://example.com/recipe',
    );
    await tester.pumpAndSettle();
    expect(find.text('example.com · Friday dinner'), findsOneWidget);
    await tester.tap(_send);
    await tester.pumpAndSettle();

    final note = (await services.timeline(limit: 5)).single;
    expect(note.type, NoteType.link);
    expect(note.linkUrl, 'https://example.com/recipe');
    expect(note.caption, 'Friday dinner');
  });

  testWidgets('closing the sheet keeps a complete link (UX-03)', (
    tester,
  ) async {
    // "Close keeps" is what text and checklists teach; a link asked
    // "Discard?" instead.
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();

    await enterNexText(tester, _field, 'example.com/kept');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final notes = await services.timeline(limit: 5);
    expect(notes.single.linkUrl, 'https://example.com/kept');
  });

  testWidgets('closing on something that is not a link keeps it as a note', (
    tester,
  ) async {
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();

    await enterNexText(tester, _field, 'not a link');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Nothing written is thrown away, and the reason is said.
    final notes = await services.timeline(limit: 5);
    expect(notes.single.type, NoteType.text);
    expect(notes.single.content, 'not a link');
    expect(
      find.text('That is not a link, so it stays a note.'),
      findsOneWidget,
    );
  });

  testWidgets('sending leaves with a ✓, not a locked grey sheet', (
    tester,
  ) async {
    await openComposer(tester);
    await enterNexText(tester, _field, 'optimistic words');
    await tester.pumpAndSettle();

    await tester.tap(_send);
    await tester.pump();
    // The moment of success reads as success: the button is a ✓ and the
    // sheet is on its way out — not greyed out and locked, waiting on the
    // database to deign to reload the timeline.
    expect(find.byKey(const ValueKey('sent')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsNothing);
    final notes = await services.timeline();
    expect(
      notes.any((n) => n.content?.contains('optimistic words') ?? false),
      isTrue,
    );
  });

  testWidgets('a link that is not a link is sent as the note it already is', (
    tester,
  ) async {
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();

    await enterNexText(tester, _field, 'javascript:alert(1)');
    await tester.pumpAndSettle();
    // The verdict waits for the words to be still — not the first character.
    expect(find.text('That does not look like a link.'), findsNothing);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('That does not look like a link.'), findsOneWidget);

    // Send says where the words are going instead of refusing: the note
    // glyph, not the arrow.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('capture-send')),
        matching: find.byIcon(Icons.notes_outlined),
      ),
      findsOneWidget,
    );
    await tester.tap(_send);
    await tester.pumpAndSettle();

    // No link is made; the words are kept as the note they already are, and
    // the reason is said — the same route back and swipe always took.
    final notes = await services.timeline(limit: 5);
    expect(notes.where((n) => n.type == NoteType.link), isEmpty);
    expect(notes.single.type, NoteType.text);
    expect(notes.single.content, 'javascript:alert(1)');
    expect(
      find.text('That is not a link, so it stays a note.'),
      findsOneWidget,
    );
  });

  testWidgets('a link box offers Paste only for an address', (tester) async {
    var clipboard = 'definitely not a url';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.hasStrings' => {'value': true},
        'Clipboard.getData' => {'text': clipboard},
        _ => null,
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CaptureSheet(
            services: services,
            preferences: preferences,
            initialKind: CaptureKind.link,
            onCamera: () {},
            onGallery: () {},
            onFile: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // A line of prose is not something a link box can paste: Send stays.
    expect(find.byKey(const ValueKey('paste')), findsNothing);
    expect(find.byKey(const ValueKey('up')), findsOneWidget);

    // The clipboard changed while the sheet was open.
    clipboard = 'https://example.com/a';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paste')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    expect(nexInputController(tester, _field).text, 'https://example.com/a');
  });

  testWidgets('the detail sheet ticks an item, and offers no title', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final note = (await services.captureChecklist(const [
      ChecklistItem(text: 'milk', done: false),
      ChecklistItem(text: 'bread', done: false),
    ]))!;
    await services.refreshTimeline();

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('milk').first);
    await tester.pumpAndSettle();

    // On the card the rows are a picture of the list; in the sheet they are
    // the list, and this is where ticking happens.
    expect(find.text('0 of 2'), findsOneWidget);
    await tester.tap(find.text('milk').last);
    await tester.pumpAndSettle();

    expect((await services.getById(note.id))!.checklistItems.first.done, true);
    expect(find.text('1 of 2'), findsOneWidget);

    // The last open line finishes the list: it says so, with one haptic tap.
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.text('bread').last);
    await tester.pumpAndSettle();
    expect(find.text('All done · 2 of 2'), findsOneWidget);
    expect(haptics, contains('HapticFeedbackType.mediumImpact'));

    // No title action: naming a note by hand was offered for one version and
    // taken back out. Nex is not a filing app, and a capture is meant to be
    // finished the moment it exists.
    expect(find.byIcon(Icons.title), findsNothing);
  });

  testWidgets('the detail sheet edits the list, and the ticks survive', (
    tester,
  ) async {
    // A checklist could be ticked and nothing else: no way to fix a typo, add
    // the thing you forgot, or drop a line. The editor is the capture sheet
    // seeded with the list, so all three are the same gesture — and the one
    // thing it cannot carry by itself is what has been done, which is what
    // the second half of this checks.
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final note = (await services.captureChecklist(const [
      ChecklistItem(text: 'milk', done: true),
      ChecklistItem(text: 'bread', done: false),
    ]))!;
    await services.refreshTimeline();

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('milk').first);
    await tester.pumpAndSettle();

    final edit = find.byTooltip('Edit');
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();

    // Lines, not the storage format: no `- [x]` reaches the person editing.
    final field = nexInputs().last;
    expect(nexInputController(tester, field).text, 'milk\nbread');

    await enterNexText(tester, field, 'milk\neggs');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final saved = (await services.getById(note.id))!.checklistItems;
    expect(saved.map((i) => i.text), ['milk', 'eggs']);
    expect(saved.map((i) => i.done), [
      true,
      false,
    ], reason: 'milk was ticked before the edit and was not retyped');
  });

  group('parseLinkPreview', () {
    test('prefers Open Graph, in either attribute order', () {
      const html = '''
<html><head>
<title>Fallback title</title>
<meta content="The real title" property="og:title">
<meta property="og:description" content="What the page is about">
</head></html>''';

      final preview = parseLinkPreview(html);
      expect(preview.title, 'The real title');
      expect(preview.excerpt, 'What the page is about');
    });

    test('falls back to <title> and the plain description', () {
      const html = '''
<html><head>
<title>  A  spaced   title  </title>
<meta name="description" content="Plain old description">
</head></html>''';

      final preview = parseLinkPreview(html);
      expect(preview.title, 'A spaced title');
      expect(preview.excerpt, 'Plain old description');
    });

    test('decodes the entities that actually turn up in titles', () {
      const html = '<html><head><title>Tom &amp; Jerry&#39;s</title></head>';
      expect(parseLinkPreview(html).title, "Tom & Jerry's");
    });

    test('a page with nothing useful is empty, not an error', () {
      expect(parseLinkPreview('<html><body>hi</body></html>').isEmpty, isTrue);
      expect(parseLinkPreview('').isEmpty, isTrue);
    });
  });
}
