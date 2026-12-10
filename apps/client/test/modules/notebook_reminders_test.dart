import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/sessions_learning/module.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart'
    show enterNotebook, scrollNotebook, settleNotebook;

/// The reminder a notebook page carries: which moment it hangs from, how far
/// ahead of it it rings, and what arming it does to the store — plus the
/// editor flow that chooses one and the archive that takes it down.
class AlarmStore extends NexModuleStore {
  AlarmStore(NexTestHarness h) : super(h.services, 'sessions_learning');
  final armed = <String>[], cleared = <String>[], withdrawn = <String>[];
  DateTime? at;
  String? body;

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    armed.add(key);
    this.at = at;
    this.body = body;
    return true;
  }

  @override
  Future<void> clearReminder(String key) async => cleared.add(key);

  @override
  Future<void> withdrawReminder(String key) async => withdrawn.add(key);
}

void main() {
  final appointments = const SessionsLearningModule().templates.firstWhere(
        (template) => template.key == 'appointments',
      );
  final keratin = const _Keratin().template;

  group('the moment a reminder hangs from', () {
    test('the anchor is the page’s own day, or its first due one', () {
      expect(notebookReminderAnchor(appointments), 'date');
      expect(notebookReminderAnchor(keratin), 'visitDate');
      final noDay = NotebookTemplate(
        99,
        'no_day',
        'No day',
        'بدون روز',
        titleKey: 'title',
        fields: const [NotebookField('title', 'Title', 'عنوان')],
      );
      expect(notebookReminderAnchor(noDay), isNull);
    });

    test('a time field names the hour; otherwise nine in the morning', () {
      final moment = notebookReminderMoment(appointments, {
        'date': '2026-12-18',
        'start': '14:30',
      });
      expect(moment, DateTime(2026, 12, 18, 14, 30));
      final quiet = notebookReminderMoment(keratin, {
        'visitDate': '2026-12-18',
      });
      expect(quiet, DateTime(2026, 12, 18, 9));
    });

    test('the lead counts back from the moment itself', () {
      final body = {'date': '2026-12-18', 'start': '14:30'};
      expect(
        notebookReminderAt(appointments, {...body, 'reminder': null}),
        isNull,
      );
      expect(
        notebookReminderAt(
          appointments,
          {...body, 'reminder': {'lead': 'at'}},
        ),
        DateTime(2026, 12, 18, 14, 30),
      );
      expect(
        notebookReminderAt(
          appointments,
          {...body, 'reminder': {'lead': 'hour'}},
        ),
        DateTime(2026, 12, 18, 13, 30),
      );
      expect(
        notebookReminderAt(
          appointments,
          {...body, 'reminder': {'lead': 'day'}},
        ),
        DateTime(2026, 12, 17, 14, 30),
      );
      // An off switch is not a lead, and neither is an unknown one.
      expect(
        notebookReminderAt(
          appointments,
          {...body, 'reminder': {'on': false, 'lead': 'at'}},
        ),
        isNull,
      );
      expect(
        notebookReminderAt(
          appointments,
          {...body, 'reminder': {'lead': 'whenever'}},
        ),
        isNull,
      );
    });

    test('a page without a day has nothing to ring about', () {
      expect(
        notebookReminderAt(appointments, {
          'reminder': {'lead': 'at'},
        }),
        isNull,
      );
    });
  });

  group('arming, from the record itself', () {
    late NexTestHarness harness;
    late AlarmStore store;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_reminder_');
      store = AlarmStore(harness);
    });
    tearDown(() => harness.dispose());

    test('a chosen lead arms one stable key at the right instant', () async {
      final ok = await armNotebookReminder(
        store,
        appointments,
        {
          'date': '2026-12-18',
          'start': '14:30',
          'reminder': {'lead': 'hour'},
        },
        'abc',
        kind: 'page',
        persian: false,
        now: DateTime(2026, 12, 10),
      );
      expect(ok, isTrue);
      expect(store.armed, ['nb:page:abc']);
      expect(store.at, DateTime(2026, 12, 18, 13, 30));
      // The words carry the page's own name and its moment, never a figure.
      expect(store.body, contains('14:30'));
    });

    test('a moment already gone by comes down without a sound', () async {
      await armNotebookReminder(
        store,
        appointments,
        {
          'date': '2026-12-05',
          'start': '09:00',
          'reminder': {'lead': 'at'},
        },
        'abc',
        kind: 'page',
        persian: false,
        now: DateTime(2026, 12, 10),
      );
      expect(store.armed, isEmpty);
      expect(store.withdrawn, ['nb:page:abc']);
    });

    test('no reminder on the page clears whatever was armed', () async {
      await armNotebookReminder(
        store,
        appointments,
        {'date': '2026-12-18', 'reminder': null},
        'abc',
        kind: 'page',
        persian: false,
        now: DateTime(2026, 12, 10),
      );
      expect(store.cleared, ['nb:page:abc']);
    });

    test('keepUp re-arms every dated record that carries one', () async {
      const module = SessionsLearningModule();
      await harness.preferences.setModuleOn(module.id, true);
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await store.put('page', 'one', {
        'template': 'appointments',
        'person': {'name': 'Sara'},
        'date': notebookDateText(tomorrow),
        'start': '10:00',
        'reminder': {'lead': 'at'},
      });
      await store.put('page', 'two', {
        'template': 'appointments',
        'person': {'name': 'Amin'},
        'date': notebookDateText(tomorrow),
        // No reminder chosen: nothing armed, and a record that never asked
        // has its key cleared, which on a key that never held an alarm is
        // the same as leaving it alone.
      });
      store.armed.clear();
      store.cleared.clear();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await module.keepUp(store, l10n);
      expect(store.armed, ['nb:page:one']);
      expect(store.cleared, ['nb:page:two']);
    });
  });

  group('the editor flow', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_reminder_flow_');
      await harness.preferences.setModuleOn('sessions_learning', true);
    });
    tearDown(() => harness.dispose());

    testWidgets('a reminder chosen on the page saves with it and rings',
      (tester) async {
    final store = AlarmStore(harness);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SessionsLearningModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-template-appointments')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-new')));
    await settleNotebook(tester);
    await enterNotebook(tester, 'person', 'Sara');
    await enterNotebook(tester, 'date', notebookDateText(tomorrow));
    await enterNotebook(tester, 'start', '10:00');

    // The reminder sits at the end of the form; bring it well inside the
    // viewport, not to the edge of it, before tapping its switch.
    Future<void> reveal(Finder finder) async {
      await scrollNotebook(tester, finder);
      await tester.drag(
        find
            .descendant(
              of: find.byKey(const ValueKey('notebook-editor-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
    }

    final reminder = find.byKey(const ValueKey('notebook-reminder-switch'));
    await reveal(reminder);
    await tester.tap(reminder);
    await settleNotebook(tester);
    // An hour before the page's own moment.
    final lead = find.byKey(const ValueKey('notebook-reminder-lead-hour'));
    await reveal(lead);
    await tester.tap(lead);
    await settleNotebook(tester);

    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);

    final records = await tester.runAsync(() => store.list('page'));
    expect(records, hasLength(1));
    expect(records!.single.body['reminder'], {'lead': 'hour'});
    expect(store.armed, ['nb:page:${records.single.id}']);
    expect(
      store.at,
      DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9),
    );

    // Archiving the page takes its day out of the ringing business.
    await store.put('page', records.single.id, {
      ...records.single.body,
      'archived': true,
    });
    await withdrawNotebookReminder(store, 'page', records.single.id);
    expect(store.cleared, ['nb:page:${records.single.id}']);
    });
  });
}

/// The keratin template is in another module's folder; a tiny copy of its
/// dated shape stands in for it, because the anchor and the moment are all
/// the reminder reads.
class _Keratin {
  const _Keratin();
  NotebookTemplate get template => NotebookTemplate(
    1,
    'keratin',
    'Keratin planner',
    'پلنر کراتین‌کار',
    titleKey: 'person',
    dateKey: 'visitDate',
    fields: const [
      NotebookField('person', 'Client', 'مشتری', input: NotebookInput.person),
      NotebookField(
        'visitDate',
        'Visit date',
        'تاریخ مراجعه',
        input: NotebookInput.date,
      ),
      NotebookField(
        'nextVisit',
        'Next visit',
        'مراجعهٔ بعدی',
        input: NotebookInput.date,
        due: true,
      ),
    ],
  );
}
