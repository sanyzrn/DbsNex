import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/sessions_learning/module.dart';
import 'package:nex_client/modules/sessions_learning/schedule.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

/// The controller behind one field of the editor's form.
TextEditingController fieldController(WidgetTester tester, String key) {
  final field = find.byKey(ValueKey('notebook-field-$key'));
  return (tester.widget(
    find.descendant(of: field, matching: find.byType(TextField)).first,
  ) as TextField).controller!;
}

/// How far a course has run (2.9.19): the tracker on the record, the
/// streak of its attendance, the schedule its sessions are read on, and
/// the one tap that books the next session.
void main() {
  final tutoring = const SessionsLearningModule().templates
      .where((template) => template.key == 'private_tutoring')
      .first;
  final now = DateTime(2026, 12, 10, 15);

  ModuleRecord session(
    String id,
    String day, {
    String? attendance,
    int? program,
  }) => ModuleRecord(
    module: 'sessions_learning',
    kind: 'page',
    id: id,
    body: {
      'template': 'private_tutoring',
      'person': {'id': 'sara', 'name': 'Sara'},
      'subject': 'Mathematics',
      'date': day,
      'attendance': ?attendance,
      'programSessions': ?program,
    },
    updatedAt: DateTime.now(),
  );

  group('how far a course has run', () {
    test(
      'the sessions of one course count oldest first, by their own days',
      () {
        final numbers = notebookSessionNumbers([
          session('c', '2026-11-05'),
          session('a', '2026-11-21'),
          session('b', '2026-10-14'),
        ], tutoring);
        expect(numbers, {'b': 1, 'c': 2, 'a': 3});
      },
    );

    test('another student’s sessions are another course', () {
      final other = session('x', '2026-11-01')
        ..body['person'] = {'id': 'omid', 'name': 'Omid'};
      final numbers = notebookSessionNumbers([
        session('a', '2026-11-21'),
        other,
      ], tutoring);
      expect(numbers, {'a': 1, 'x': 1});
    });

    test('the promise a record carries says how far it has run', () {
      expect(notebookCourseProgress({'programSessions': '12'}, 4), (
        number: 4,
        total: 12,
        remaining: 8,
      ));
      expect(notebookCourseProgress({'programSessions': '4'}, 4), (
        number: 4,
        total: 4,
        remaining: 0,
      ));
      // A course with no promise of its own stays open-ended.
      expect(notebookCourseProgress({}, 4), isNull);
      expect(notebookCourseTotal({'programSessions': '0'}), isNull);
    });
  });

  group('the streak of a course’s attendance', () {
    test('consecutive present sessions count, and an absence ends the run', () {
      final course = [
        session('c', '2026-12-07', attendance: 'present'),
        session('b', '2026-11-30', attendance: 'present'),
        session('a', '2026-11-23', attendance: 'absent'),
        session('z', '2026-11-16', attendance: 'present'),
      ];
      expect(notebookAttendanceStreak(course), 2);
    });

    test(
      'a session with no attendance breaks neither the run nor the count',
      () {
        final course = [
          session('c', '2026-12-07', attendance: 'present'),
          session('b', '2026-11-30'),
          session('a', '2026-11-23', attendance: 'present'),
        ];
        expect(notebookAttendanceStreak(course), 2);
        expect(notebookAttendanceStreak(const []), 0);
      },
    );
  });

  group('the schedule view', () {
    test('a session ahead sits on its own day, and today on today', () {
      final ahead = sessionsScheduleGroup(
        tutoring,
        session('a', '2026-12-16').body,
        now: now,
      );
      expect(ahead!.key, '2026-12-16');
      final today = sessionsScheduleGroup(
        tutoring,
        session('b', '2026-12-10').body,
        now: now,
      );
      expect(today!.key, 'today');
    });

    test('a held session stands for the next date its record still names', () {
      final held = sessionsScheduleGroup(tutoring, {
        ...session('a', '2026-12-01').body,
        'next': '2026-12-24',
      }, now: now);
      expect(held!.key, '2026-12-24');
      // A session over, with nothing ahead of it, is history.
      final over = sessionsScheduleGroup(
        tutoring,
        session('b', '2026-11-01').body,
        now: now,
      );
      expect(over!.key, 'held');
    });

    test('a next date already past is overdue, the first thing read', () {
      final overdue = sessionsScheduleGroup(tutoring, {
        ...session('a', '2026-12-01').body,
        'next': '2026-12-05',
      }, now: now);
      expect(overdue!.key, 'overdue');
      expect(overdue.order, greaterThan(3.0));
    });

    test('only open appointments are due, and missed bookings are overdue', () {
      final appointments = const SessionsLearningModule().templates.firstWhere(
        (template) => template.key == 'appointments',
      );
      String? group(String date, String status) => sessionsScheduleGroup(
        appointments,
        {'date': date, 'status': status},
        now: now,
      )?.key;

      expect(group('2026-12-09', 'booked'), 'overdue');
      expect(group('2026-12-10', 'booked'), 'today');
      expect(group('2026-12-10', 'completed'), 'held');
      expect(group('2026-12-09', 'completed'), 'held');
      expect(group('2026-12-09', 'cancelled'), 'cancelled');
    });

    test('a cancelled appointment keeps its own corner', () {
      final cancelled = sessionsScheduleGroup(tutoring, {
        ...session('a', '2026-12-16').body,
        'status': 'cancelled',
      }, now: now);
      expect(cancelled!.key, 'cancelled');
      expect(cancelled.order, lessThan(-1e12));
    });

    test('a study page’s exam is the day it waits for', () {
      final study = const SessionsLearningModule().templates
          .where((template) => template.key == 'study')
          .first;
      final exam = sessionsScheduleGroup(study, {
        'template': 'study',
        'subject': 'Physics',
        'date': '2026-12-01',
        'status': 'submitted',
        'exam': '2027-01-20',
      }, now: now);
      expect(exam!.key, '2027-01-20');
    });
  });

  group('on the record and in the list', () {
    late NexTestHarness harness;
    late NexModuleStore store;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'sl_prog_');
      await harness.preferences.setModuleOn('sessions_learning', true);
      store = NexModuleStore(harness.services, 'sessions_learning');
    });
    tearDown(() => harness.dispose());

    Future<void> openModule(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SessionsLearningModule().screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-private_tutoring')),
      );
      await settleNotebook(tester);
    }

    testWidgets(
      'the card tracks the course, and the list says how far it has run',
      (tester) async {
        await tester.runAsync(() async {
          await store.put('page', 's1', {
            ...session('s1', '2026-10-20', program: 3).body,
            'attendance': 'present',
          });
          await store.put('page', 's2', {
            ...session('s2', '2026-11-20', program: 3).body,
            'attendance': 'present',
          });
          await store.put('page', 's3', {
            ...session('s3', '2026-12-20', program: 3).body,
          });
        });
        await openModule(tester);

        // The third session of a course of three: the mark says how far it
        // has run, and nothing remains after it.
        await tester.tap(find.byKey(const ValueKey('notebook-page-s3')));
        await settleNotebook(tester);
        expect(find.text('Session 3 of 3'), findsOneWidget);
        expect(find.text('0 sessions remaining'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('notebook-course-progress')),
          findsOneWidget,
        );
        // Two attended in a row — the streak the card says.
        expect(find.text('Attended 2 in a row'), findsOneWidget);
      },
    );

    testWidgets('the next session is one tap, and it is a session of its own', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await store.put('page', 's1', {
          ...session('s1', '2026-12-01').body,
          'homework': 'Chapter five',
          'next': '2026-12-15',
        });
      });
      await openModule(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-page-s1')));
      await settleNotebook(tester);

      await tester.tap(find.byKey(const ValueKey('notebook-next-session')));
      await settleNotebook(tester);

      // The student is already written in, the subject is carried, and the
      // day is the next date the record named — the homework of this one
      // stays this one's.
      expect(fieldController(tester, 'person').text, 'Sara');
      final subject = find.byKey(const ValueKey('notebook-field-subject'));
      expect(
        (tester.widget(
          find.descendant(of: subject, matching: find.byType(TextField)).first,
        ) as TextField).controller!.text,
        'Mathematics',
      );
      final date = find.byKey(const ValueKey('notebook-field-date'));
      expect(
        (tester.widget(
          find.descendant(of: date, matching: find.byType(TextField)).first,
        ) as TextField).controller!.text,
        '2026-12-15',
      );
      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);
      final pages = await tester.runAsync(() => store.list('page'));
      expect(pages, hasLength(2));
      final fresh = pages!.firstWhere((page) => page.id != 's1');
      expect(fresh.body['subject'], 'Mathematics');
      expect(notebookText(fresh.body['person']), 'Sara');
      expect(notebookDay(fresh.body['date']), DateTime(2026, 12, 15));
      expect(fresh.body['homework'], isNull);
    });

    testWidgets('the schedule reads like the calendar page', (tester) async {
      await tester.runAsync(() async {
        await store.put('page', 'a', {
          'template': 'private_tutoring',
          'person': {'id': 'sara', 'name': 'Sara'},
          'subject': 'Mathematics',
          'date': '2026-12-16',
        });
        await store.put('page', 'b', {
          'template': 'private_tutoring',
          'person': {'id': 'omid', 'name': 'Omid'},
          'subject': 'Physics',
          'date': '2026-12-01',
          'next': '2026-12-24',
        });
      });
      await openModule(tester);
      await tester.tap(find.text('Schedule'));
      await settleNotebook(tester);
      // The band of the day ahead names its day; the held session stands
      // for the date its record names; and every record is in a band.
      expect(
        find.byKey(const ValueKey('notebook-view-band')),
        findsNWidgets(2),
      );
      expect(find.byKey(const ValueKey('notebook-page-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('notebook-page-b')), findsOneWidget);
    });

    testWidgets('the homework checklist is part of the session', (
      tester,
    ) async {
      await openModule(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-homeworkItems')),
        findsOneWidget,
      );
    });
  });

  group('the glance', () {
    late NexTestHarness harness;

    setUp(() async => harness = await NexTestHarness.create(name: 'sl_gl_'));
    tearDown(() => harness.dispose());

    test('the next session leads, with how far its course has run', () async {
      final store = NexModuleStore(harness.services, 'sessions_learning');
      await store.put('page', 'a', {
        'template': 'private_tutoring',
        'person': {'id': 'sara', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-12-16',
        'programSessions': 12,
      });
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final glance = await const SessionsLearningModule().glance(
        store,
        en,
        DateTime(2026, 12, 10),
      );
      expect(glance.headline, contains('Sara'));
      expect(glance.headline, contains('16 December'));
      // One session of the course has run — the first of twelve.
      expect(glance.detail, 'Session 1 of 12');
      expect(glance.progress, closeTo(1 / 12, 0.001));
    });

    test('a module with nothing ahead says so', () async {
      final store = NexModuleStore(harness.services, 'sessions_learning');
      await store.put('page', 'a', {
        'template': 'private_tutoring',
        'person': {'id': 'sara', 'name': 'Sara'},
        'date': '2026-11-01',
      });
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final glance = await const SessionsLearningModule().glance(
        store,
        en,
        DateTime(2026, 12, 10),
      );
      expect(glance.headline, 'No session ahead');
    });
  });
}
