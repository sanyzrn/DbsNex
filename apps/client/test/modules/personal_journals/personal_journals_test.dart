import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/personal_journals/module.dart';
import 'package:nex_client/modules/personal_journals/templates.dart';

import '../../support/notebook_test_flows.dart';

void main() {
  testNotebookModule(const PersonalJournalsModule(), [21, 29, 30, 31, 35]);

  group('Five Minutes with Myself keeps the half that is out of sight', () {
    final template = personalJournalsTemplates.firstWhere(
      (template) => template.key == 'five_minutes',
    );
    final morning = <String, Object?>{
      'template': 'five_minutes',
      'date': '2026-03-01T00:00:00.000',
      'phase': 'morning',
      'intention': 'Walk before work',
      'smallAction': 'Call Maryam',
      'future': 7,
    };

    test(
      'switching a saved morning page to evening keeps the morning text',
      () {
        final raw = {
          'date': '2026-03-01',
          'phase': 'evening',
          'important': 'A quiet lunch',
          'feelings': 'Calm',
        };
        expect(template.validate(raw), isEmpty);
        final saved = template.encode(morning, raw);
        expect(saved['phase'], 'evening');
        expect(saved['important'], 'A quiet lunch');
        expect(saved['intention'], 'Walk before work');
        expect(saved['smallAction'], 'Call Maryam');
        expect(saved['future'], 7, reason: 'unknown fields are kept');
      },
    );

    test('switching back shows and edits the kept text', () {
      final evening = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'evening',
        'important': 'A quiet lunch',
      });
      final back = template.encode(evening, {
        'date': '2026-03-01',
        'phase': 'morning',
        'intention': 'Walk after work',
        'smallAction': 'Call Maryam',
      });
      expect(back['intention'], 'Walk after work');
      expect(back['important'], 'A quiet lunch');
    });

    test('clearing a visible field still removes it', () {
      final saved = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'morning',
        'intention': '',
        'smallAction': 'Call Maryam',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['smallAction'], 'Call Maryam');
    });

    test('a new page never invents the hidden half', () {
      final saved = template.encode(const {}, {
        'date': '2026-03-01',
        'phase': 'evening',
        'intention': 'typed, then switched away before the first save',
        'important': 'A quiet lunch',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['important'], 'A quiet lunch');
    });
  });
}
