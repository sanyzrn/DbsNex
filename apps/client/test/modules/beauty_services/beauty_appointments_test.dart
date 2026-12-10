import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/appointments.dart';
import 'package:nex_client/modules/beauty_services/templates.dart';
import 'package:nex_client/modules/module_api.dart';

/// The appointment view of a salon notebook (2.9.18): where a record sits
/// when the notebook is read by the day it is waiting for — a visit booked
/// ahead on its own day, a finished one on its follow-up, a follow-up
/// already past at the top, a cancelled visit out of the appointment
/// reading altogether.
void main() {
  final now = DateTime(2026, 12, 10);
  final keratin = beautyServicesTemplates.firstWhere(
    (template) => template.key == 'keratin',
  );
  final lashes = beautyServicesTemplates.firstWhere(
    (template) => template.key == 'lashes',
  );
  final updo = beautyServicesTemplates.firstWhere(
    (template) => template.key == 'updo',
  );

  test('every salon notebook offers the appointment reading', () {
    for (final template in beautyServicesTemplates) {
      expect(
        template.views.map((view) => view.key),
        contains('appointments'),
        reason: template.key,
      );
    }
  });

  group('a visit booked ahead is an appointment on its own day', () {
    test('the day band says the day itself', () {
      final group = beautyAppointmentGroup(keratin, {
        'visitDate': '2026-12-16',
      }, now: now);
      expect(group!.key, '2026-12-16');
    });

    test('a nearer day reads before a farther one', () {
      final near = beautyAppointmentGroup(keratin, {
        'visitDate': '2026-12-12',
      }, now: now);
      final far = beautyAppointmentGroup(keratin, {
        'visitDate': '2026-12-20',
      }, now: now);
      expect(near!.order, greaterThan(far!.order));
      expect(near.key, '2026-12-12');
      expect(far.key, '2026-12-20');
    });

    test('today is its own band', () {
      final group = beautyAppointmentGroup(keratin, {
        'visitDate': '2026-12-10',
      }, now: now);
      expect(group!.key, 'today');
      expect(group.order, 3.0);
    });
  });

  group('a visit that already happened stands for its follow-up', () {
    test('the follow-up ahead names the band it waits on', () {
      final group = beautyAppointmentGroup(lashes, {
        'visitDate': '2026-12-03',
        'nextVisit': '2026-12-24',
      }, now: now);
      expect(group!.key, '2026-12-24');
    });

    test('a follow-up already past reads before everything else', () {
      final group = beautyAppointmentGroup(lashes, {
        'visitDate': '2026-11-19',
        'nextVisit': '2026-12-08',
      }, now: now);
      expect(group!.key, 'overdue');
      expect(group.order, 4.0);
      final upcoming = beautyAppointmentGroup(lashes, {
        'visitDate': '2026-12-11',
      }, now: now);
      expect(upcoming!.order, lessThan(group.order));
    });

    test('a due day before the visit is a step toward it, not a return', () {
      // The trial before a wedding updo is due before the ceremony; the
      // visit that happened cannot be waiting on a day that came first.
      expect(
        beautyFollowUpDay(updo, {
          'visitDate': '2026-12-20',
          'trialDate': '2026-12-13',
        }),
        isNull,
      );
      final group = beautyAppointmentGroup(updo, {
        'visitDate': '2026-12-01',
        'trialDate': '2026-11-27',
      }, now: now);
      expect(group!.key, 'past');
    });

    test('a visit with no follow-up is history, not an appointment', () {
      final group = beautyAppointmentGroup(keratin, {
        'visitDate': '2026-11-22',
      }, now: now);
      expect(group!.key, 'past');
    });
  });

  test('a cancelled visit or a no-show keeps its own corner', () {
    for (final body in [
      {'visitDate': '2026-12-11', 'status': 'cancelled'},
      {'visitDate': '2026-12-11', 'status': 'no_show'},
    ]) {
      final group = beautyAppointmentGroup(lashes, body, now: now);
      expect(group!.key, 'cancelled');
    }
  });

  test('a record with no day at all stays in the view’s own corner', () {
    expect(
      beautyAppointmentGroup(keratin, {'person': 'Sara'}, now: now),
      isNull,
    );
  });

  testWidgets('the band words read in both languages', (tester) async {
    final group = beautyAppointmentGroup(lashes, {
      'visitDate': '2026-11-19',
      'nextVisit': '2026-12-08',
    }, now: now);
    expect(group, isNotNull);
    Future<String> labelOf(Locale locale) async {
      late BuildContext captured;
      await tester.pumpWidget(
        Localizations(
          locale: locale,
          delegates: AppLocalizations.localizationsDelegates,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return group!.label(captured);
    }

    expect(await labelOf(const Locale('en')), 'Overdue follow-up');
    expect(await labelOf(const Locale('fa')), 'ترمیم عقب‌افتاده');
  });
}
