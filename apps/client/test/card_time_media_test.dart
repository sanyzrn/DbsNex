import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/card_strings.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_client/widgets/rounded_media.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  test('rounded frame follows the visible pixels without cropping', () {
    for (final source in [
      const Size(100, 300),
      const Size(500, 100),
      const Size(320, 200),
    ]) {
      const viewport = Size(320, 200);
      final clip = NexMediaClip(source).getClip(viewport);
      expect(
        clip.outerRect,
        Alignment.center.inscribe(
          applyBoxFit(BoxFit.contain, source, viewport).destination,
          Offset.zero & viewport,
        ),
      );
      expect(clip.tlRadiusX, NexRadius.md);
    }
  });
  for (final lang in ['fa', 'en']) {
    testWidgets('full relative time, $lang, compact to wide', (tester) async {
      final now = DateTime.now().toUtc();
      for (final density in NexCardDensity.values) {
        for (final markers in [false, true]) {
          final note = Note(
            id: 'time',
            type: NoteType.text,
            content: 'Body',
            createdAt: DateTime(2020),
            updatedAt: now.subtract(const Duration(minutes: 18)),
            rev: 1,
            deviceId: 'test',
            syncState: SyncState.pending,
            dueAt: markers ? now.add(const Duration(hours: 2)) : null,
            tags: [
              if (markers)
                for (var i = 0; i < 3; i++)
                  Tag(
                    id: '$i',
                    name: 'tag$i',
                    color: '#abcdef',
                    createdAt: now,
                  ),
            ],
          );
          final wide = density == NexCardDensity.readable;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(lang),
              theme: markers ? nexNightTheme() : nexSoftLightTheme(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Center(
                  child: MediaQuery(
                    data: MediaQueryData(
                      textScaler: TextScaler.linear(markers ? 1.6 : 1),
                    ),
                    child: NexCardDensityScope(
                      density: density,
                      child: Builder(
                        builder: (context) {
                          final metrics = NexGridMetrics.of(context);
                          return SizedBox(
                            width: wide
                                ? 288
                                : density == NexCardDensity.compact
                                ? 92
                                : 140,
                            height: wide ? null : metrics.heightFor(context),
                            child: NexNoteGridCard(
                              note: note,
                              strings: nexCardStrings(context),
                              onTap: () {},
                              listMarkers: wide,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final label = lookupAppLocalizations(Locale(lang)).timeMinutesAgo(18);
          final age = find.text(label);
          expect(age, findsOneWidget);
          expect(
            tester.widget<Text>(age).overflow,
            isNot(TextOverflow.ellipsis),
          );
          final bounds = tester.getRect(find.byType(NexNoteGridCard));
          expect(tester.getRect(age).intersect(bounds), tester.getRect(age));
          if (markers) {
            final reminder = find.descendant(
              of: find.byKey(const ValueKey('grid-reminder')),
              matching: find.byType(Text),
            );
            expect(
              tester.widget<Text>(reminder).overflow,
              isNot(TextOverflow.ellipsis),
            );
            expect(
              tester
                  .getRect(age)
                  .overlaps(
                    tester.getRect(find.byKey(const ValueKey('grid-reminder'))),
                  ),
              isFalse,
            );
          }
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
