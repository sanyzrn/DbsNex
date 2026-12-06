import 'dart:io';

import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late NexDatabase db;
  late SqliteCycleRepository cycle;
  late SqliteNoteRepository notes;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_cycle_');
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    cycle = SqliteCycleRepository(db);
    notes = SqliteNoteRepository(db, localDeviceId: 'd');
  });

  tearDown(() {
    db.close();
    tmp.deleteSync(recursive: true);
  });

  test('start, end, edit and delete a period', () {
    final p1 = cycle.startPeriod(DateTime(2026, 9, 3));
    expect(p1.isOpen, isTrue);
    cycle.endPeriod(p1.id, DateTime(2026, 9, 7));
    expect(cycle.periods().single.length, 5);

    // An end before the start is clamped, not stored backwards.
    cycle.endPeriod(p1.id, DateTime(2026, 9, 1));
    expect(cycle.periods().single.end, const CycleDate(2026, 9, 3));

    cycle.updatePeriod(p1.id, DateTime(2026, 9, 2), DateTime(2026, 9, 6));
    expect(cycle.periods().single.start, const CycleDate(2026, 9, 2));
    cycle.deletePeriod(p1.id);
    expect(cycle.periods(), isEmpty);
  });

  test('an edit that would overlap another period is refused (DATA-10)', () {
    final first = cycle.startPeriod(DateTime(2026, 8, 1));
    cycle.endPeriod(first.id, DateTime(2026, 8, 5));
    final second = cycle.startPeriod(DateTime(2026, 8, 29));
    cycle.endPeriod(second.id, DateTime(2026, 9, 2));

    expect(
      () => cycle.updatePeriod(
        second.id,
        DateTime(2026, 8, 3),
        DateTime(2026, 8, 7),
      ),
      throwsStateError,
    );
    expect(cycle.periods().map((p) => '${p.start}'), [
      '2026-08-01',
      '2026-08-29',
    ]);

    // Next to it, not on it, is fine.
    cycle.updatePeriod(second.id, DateTime(2026, 8, 6), DateTime(2026, 8, 9));
    expect('${cycle.periods().last.start}', '2026-08-06');
  });

  test('"started" twice, or a day late, is still one period', () {
    final first = cycle.startPeriod(DateTime(2026, 10, 1));
    expect(cycle.startPeriod(DateTime(2026, 10, 1)).id, first.id);
    expect(cycle.startPeriod(DateTime(2026, 10, 3)).id, first.id);
    expect(cycle.periods(), hasLength(1));
  });

  test('a forgotten open period is closed when the next one starts', () {
    cycle.startPeriod(DateTime(2026, 9, 1));
    cycle.startPeriod(DateTime(2026, 9, 29), closeAfter: 6);
    final all = cycle.periods();
    expect(all, hasLength(2));
    expect(all.first.end, const CycleDate(2026, 9, 6));
    expect(all.last.isOpen, isTrue);
  });

  test(
    'back-dating before an open period never closes it before its start',
    () {
      // The "I forgot to log last month" flow: a period is running, and an
      // earlier start is recorded before it. The open period must be closed
      // at a sane end — never earlier than its own start, which used to write
      // an inverted range (negative length, an overlap check that can never
      // fire again, and a record that disappears from the calendar).
      cycle.startPeriod(DateTime(2026, 1, 3));
      cycle.startPeriod(DateTime(2025, 12, 20), closeAfter: 5);
      final all = cycle.periods()..sort((a, b) => a.start.compareTo(b.start));
      expect(all, hasLength(2));
      for (final p in all) {
        expect(
          p.length == null || p.length! > 0,
          isTrue,
          reason: '${p.start}..${p.end}',
        );
      }
      // The January period closed at its own start (a one-day record), not
      // 2025-12-19.
      expect(all.last.start, const CycleDate(2026, 1, 3));
      expect(all.last.end, const CycleDate(2026, 1, 3));
      expect(all.last.isOpen, isFalse);
      // And the overlap invariant still sees both records.
      expect(
        () => cycle.updatePeriod(
          all.first.id,
          DateTime(2026, 1, 3),
          DateTime(2026, 1, 5),
        ),
        throwsStateError,
      );
    },
  );

  test('a day keeps everything noted, and an empty day is forgotten', () {
    final day = CycleDayLog(
      day: const CycleDate(2026, 10, 2),
      flow: CycleFlow.heavy,
      symptoms: {CycleSymptom.cramps, CycleSymptom.headache},
      mood: CycleMood.sensitive,
      energy: 2,
      painRelief: true,
      note: '  hot water bottle  ',
    );
    cycle.saveDay(day);
    final back = cycle.day(DateTime(2026, 10, 2))!;
    expect(back.flow, CycleFlow.heavy);
    expect(back.symptoms, {CycleSymptom.cramps, CycleSymptom.headache});
    expect(back.mood, CycleMood.sensitive);
    expect(back.energy, 2);
    expect(back.painRelief, isTrue);
    expect(back.intimacy, isFalse);
    expect(back.note, 'hot water bottle');
    expect(
      cycle.days(DateTime(2026, 10, 1), DateTime(2026, 10, 31)),
      hasLength(1),
    );

    cycle.saveDay(CycleDayLog(day: const CycleDate(2026, 10, 2)));
    expect(cycle.day(DateTime(2026, 10, 2)), isNull);
  });

  test('delete all removes the cycle and nothing else', () {
    final note = CaptureService(
      notes,
      deviceId: 'd',
    ).submitTextCapture('a note')!;
    cycle.startPeriod(DateTime(2026, 10, 1));
    cycle.saveDay(
      CycleDayLog(day: const CycleDate(2026, 10, 1), flow: CycleFlow.light),
    );
    cycle.deleteAll();
    expect(cycle.periods(), isEmpty);
    expect(cycle.days(DateTime(2000), DateTime(2100)), isEmpty);
    expect(notes.getById(note.id), isNotNull);
  });

  test('cycle data never reaches notes or search', () {
    cycle.saveDay(
      CycleDayLog(
        day: const CycleDate(2026, 10, 1),
        note: 'private words about cramps',
      ),
    );
    expect(notes.listTimeline(), isEmpty);
    expect(notes.search(const SearchFilters(query: 'cramps')), isEmpty);
  });

  test('fertility signs are kept, and alone make a day worth keeping', () {
    cycle.saveDay(
      CycleDayLog(
        day: const CycleDate(2026, 10, 12),
        temperature: 36.65,
        ovulationTest: CycleOvulationTest.positive,
        mucus: CycleMucus.eggWhite,
      ),
    );
    final back = cycle.day(DateTime(2026, 10, 12))!;
    expect(back.temperature, 36.65);
    expect(back.ovulationTest, CycleOvulationTest.positive);
    expect(back.mucus, CycleMucus.eggWhite);
  });

  test('a library from before fertility signs gains their columns', () {
    db.close();
    final path = p.join(tmp.path, 'nex.sqlite');
    // Simulate the 1.96 table: drop the new columns' table and recreate it
    // as it was.
    final raw = NexDatabase.open(path);
    raw.db.execute('DROP TABLE cycle_days');
    raw.db.execute('''
CREATE TABLE cycle_days (
  day TEXT PRIMARY KEY NOT NULL, flow TEXT, symptoms TEXT, mood TEXT,
  energy INTEGER, pain_relief INTEGER NOT NULL DEFAULT 0,
  intimacy INTEGER NOT NULL DEFAULT 0, pill INTEGER NOT NULL DEFAULT 0,
  note TEXT
)''');
    raw.db.execute(
      "INSERT INTO cycle_days (day, flow) VALUES ('2026-10-01', 'light')",
    );
    raw.close();
    db = NexDatabase.open(path);
    cycle = SqliteCycleRepository(db);
    notes = SqliteNoteRepository(db, localDeviceId: 'd');
    expect(cycle.day(DateTime(2026, 10, 1))!.flow, CycleFlow.light);
    cycle.saveDay(
      CycleDayLog(day: const CycleDate(2026, 10, 2), temperature: 36.4),
    );
    expect(cycle.day(DateTime(2026, 10, 2))!.temperature, 36.4);
  });
}
