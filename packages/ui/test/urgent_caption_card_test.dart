import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  testWidgets(
    'emoji settles on change, fades out and respects reduced motion',
    (tester) async {
      Future<void> show(String? emoji, {bool reduced = false}) =>
          tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: Center(
                  child: NexNoteEmojiBadge(
                    emoji: emoji,
                    child: const SizedBox(width: 200, height: 72),
                  ),
                ),
              ),
            ),
          );
      final badge = find.byKey(const ValueKey('note-emoji-badge'));
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: badge, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      await show(null);
      await show('🔥');
      await tester.pump(const Duration(milliseconds: 80));
      expect(opacity(), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      final rect = tester.getRect(badge);
      await show('👍');
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('👍'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.getRect(badge), rect);
      await show(null);
      await tester.pump(const Duration(milliseconds: 70));
      expect(opacity(), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(badge, findsNothing);
      await show('❤️', reduced: true);
      expect(opacity(), 1);
      await show(null, reduced: true);
      await tester.pump();
      expect(badge, findsNothing);
    },
  );

  for (final rtl in [false, true]) {
    for (final dark in [false, true]) {
      for (final density in NexCardDensity.values) {
        testWidgets(
          '$rtl $dark $density urgency and caption preserve primary content',
          (tester) async {
            final now = DateTime.now();
            final body = rtl ? 'متن اصلی یادداشت' : 'Primary note text';
            final caption = rtl
                ? 'توضیح ثانویه یادداشت'
                : 'Secondary note caption';
            final note = Note(
              id: 'n',
              type: NoteType.text,
              content: body,
              caption: caption,
              emoji: '🔥',
              pinnedAt: now,
              dueAt: now.add(const Duration(hours: 1)),
              attachmentCount: 2,
              createdAt: now,
              updatedAt: now,
              deviceId: 'test',
              rev: 1,
              syncState: SyncState.pending,
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: dark ? nexDarkTheme() : nexLightTheme(),
                home: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.8),
                  ),
                  child: Directionality(
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    child: Scaffold(
                      body: NexCardDensityScope(
                        density: density,
                        child: SizedBox(
                          width: 320,
                          child: NoteCard(note: note),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text(body), findsOneWidget);
            expect(find.text(caption), findsOneWidget);
            final flame = find.byKey(const ValueKey('note-emoji-badge'));
            expect(flame, findsOneWidget);
            final marks = find.byKey(const ValueKey('note-status-marks'));
            expect(marks, findsOneWidget);
            expect(find.descendant(of: marks, matching: flame), findsNothing);
            expect(
              find.descendant(
                of: marks,
                matching: find.byIcon(Icons.attach_file),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: marks,
                matching: find.byIcon(Icons.notifications_active_outlined),
              ),
              findsOneWidget,
            );
            expect(
              tester.getRect(find.text(caption)).top,
              greaterThanOrEqualTo(tester.getRect(find.text(body)).bottom),
            );
            expect(note.displayText, body);
            expect(note.hasFireMark, isTrue);
            expect(note.pinnedAt, isNotNull);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
