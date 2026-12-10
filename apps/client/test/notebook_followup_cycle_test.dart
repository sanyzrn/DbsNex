import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';

/// The touch-up cycle a salon notebook runs on (2.9.18): the day a
/// completed visit's follow-up is auto-calculated for, and the moment a
/// record's reminder follows once the day it was dated by has passed —
/// the reminder follows the record's next moment, never a day that is
/// gone.
void main() {
  final keratin = NotebookTemplate(
    1,
    'keratin',
    'Keratin',
    'کراتین',
    titleKey: 'person',
    dateKey: 'visitDate',
    cycle: (field: 'nextVisit', days: 28),
    repeatVisitFields: ['product'],
    ordered: [('visitDate', 'nextVisit')],
    fields: [
      NotebookField('person', 'Client', 'مشتری', input: NotebookInput.person),
      NotebookField(
        'visitDate',
        'Visit date',
        'تاریخ مراجعه',
        input: NotebookInput.date,
        required: true,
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
  final now = DateTime(2026, 12, 10, 15);

  group('the day a completed visit’s follow-up is calculated for', () {
    test('a visit that already happened books its own rhythm', () {
      expect(
        notebookCycleDay(keratin, {'visitDate': '2026-12-10'}, {}, now),
        DateTime(2027, 1, 7),
      );
      expect(
        notebookCycleDay(keratin, {'visitDate': '2026-12-01'}, {}, now),
        DateTime(2026, 12, 29),
      );
    });

    test('a visit still ahead is not completed — nothing is booked', () {
      expect(
        notebookCycleDay(keratin, {'visitDate': '2026-12-11'}, {}, now),
        isNull,
      );
    });

    test('a follow-up the record already holds is left as it is', () {
      expect(
        notebookCycleDay(
          keratin,
          {'visitDate': '2026-12-01', 'nextVisit': '2026-12-20'},
          {},
          now,
        ),
        isNull,
      );
    });

    test('a follow-up the person cleared stays cleared', () {
      expect(
        notebookCycleDay(
          keratin,
          {'visitDate': '2026-12-01'},
          {'nextVisit': '2026-12-20'},
          now,
        ),
        isNull,
      );
    });

    test('a notebook with no cycle books nothing', () {
      expect(
        notebookCycleDay(
          NotebookTemplate(
            2,
            'plain',
            'Plain',
            'ساده',
            titleKey: 'person',
            dateKey: 'visitDate',
            fields: [NotebookField('person', 'Client', 'مشتری')],
          ),
          {'visitDate': '2026-12-01'},
          {},
          now,
        ),
        isNull,
      );
    });
  });

  group('the moment a reminder is measured from', () {
    test('follows the follow-up once the visit has passed', () {
      final moment = notebookReminderMoment(keratin, {
        'visitDate': '2026-12-01',
        'nextVisit': '2026-12-20',
      }, now: now);
      expect(moment, isNotNull);
      expect(moment!.at, DateTime(2026, 12, 20, 9));
    });

    test('keeps the visit itself while it is still ahead', () {
      final moment = notebookReminderMoment(keratin, {
        'visitDate': '2026-12-20',
        'nextVisit': '2027-01-17',
      }, now: now);
      expect(moment!.at, DateTime(2026, 12, 20, 9));
    });

    test('keeps the visit on its own day, cycle or not', () {
      final moment = notebookReminderMoment(keratin, {
        'visitDate': '2026-12-10',
      }, now: now);
      expect(moment!.at, DateTime(2026, 12, 10, 9));
    });

    test('a past visit with no follow-up ahead keeps its own day', () {
      final moment = notebookReminderMoment(keratin, {
        'visitDate': '2026-12-01',
      }, now: now);
      expect(moment!.at, DateTime(2026, 12, 1, 9));
    });

    test('the earliest of the follow-ups ahead is the one that rings', () {
      final moment = notebookReminderMoment(keratin, {
        'visitDate': '2026-12-01',
        'nextVisit': '2026-12-24',
      }, now: now);
      expect(moment!.at, DateTime(2026, 12, 24, 9));
    });

    test('the plan arms the follow-up of a completed visit', () {
      final plan = notebookReminderPlan(keratin, {
        'remind': true,
        'visitDate': '2026-12-01',
        'nextVisit': '2026-12-20',
      }, now: now);
      expect(plan, [
        (lead: NotebookReminderLead.at, at: DateTime(2026, 12, 20, 9)),
      ]);
    });
  });
}
