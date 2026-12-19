import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/os_capture_bridge.dart';
import 'package:nex_client/screens/camera_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/commit_receipt.dart';
import 'package:nex_client/widgets/nex_banner.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_client/widgets/reminder_wheel.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_capture_polish_');
  });

  tearDown(() async {
    await harness.dispose();
  });

  Future<void> openSheet(
    WidgetTester tester, {
    Size size = const Size(360, 800),
    String locale = 'en',
    double viewInsetBottom = 300,
    double textScale = 1.0,
    bool widePanel = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  Widget builder(BuildContext _) => CaptureSheet(
                    services: harness.services,
                    preferences: harness.preferences,
                    onCamera: () {},
                    onGallery: () {},
                    onFile: () {},
                  );
                  if (widePanel) {
                    unawaited(
                      nexShowPanel<void>(context: context, builder: builder),
                    );
                  } else {
                    unawaited(
                      nexShowSheet<void>(
                        context: context,
                        dismissible: false,
                        swipeToClose: true,
                        builder: builder,
                      ),
                    );
                  }
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    if (viewInsetBottom > 0) {
      tester.view.viewInsets = FakeViewPadding(bottom: viewInsetBottom);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
    }
  }

  for (final locale in ['en', 'fa']) {
    testWidgets(
      '360dp empty checklist keeps 1 bottom row, same box height, and daily plan slot ($locale)',
      (tester) async {
        await openSheet(tester, size: const Size(360, 800), locale: locale);
        final sheet = find.byType(CaptureSheet);
        final l10n = AppLocalizations.of(tester.element(sheet));
        final field = find.byType(NexTextField);
        final noteRect = tester.getRect(field);
        final send = find.byKey(const ValueKey('capture-send'));
        final initialSendCenterY = tester.getCenter(send).dy;

        await tester.tap(
          find.descendant(of: sheet, matching: find.text(l10n.checklist)),
        );
        await tester.pumpAndSettle();

        expect(tester.getRect(field), noteRect);
        expect(
          find.byKey(const ValueKey('capture-daily-plan')),
          findsOneWidget,
        );
        final voiceButton = find.byTooltip(l10n.voice);
        expect(
          tester.getCenter(send).dy,
          closeTo(tester.getCenter(voiceButton).dy, 2),
          reason: 'bottom bar must stay on one row on a 360dp phone',
        );
        expect(tester.getCenter(send).dy, closeTo(initialSendCenterY, 1));
        if (locale == 'en') {
          expect(tester.getCenter(send).dx, greaterThan(180));
        } else {
          expect(tester.getCenter(send).dx, lessThan(180));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final locale in ['en', 'fa']) {
    testWidgets('320dp phone keeps Send anchored at trailing edge ($locale)', (
      tester,
    ) async {
      await openSheet(tester, size: const Size(320, 640), locale: locale);
      final send = find.byKey(const ValueKey('capture-send'));
      if (locale == 'en') {
        expect(tester.getCenter(send).dx, greaterThan(160));
      } else {
        expect(tester.getCenter(send).dx, lessThan(160));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    '360x640 phone with open keyboard, 1.3x text scale, and long text never overflows',
    (tester) async {
      await openSheet(
        tester,
        size: const Size(360, 640),
        viewInsetBottom: 280,
        textScale: 1.3,
      );
      final longBody = List.generate(
        20,
        (i) => 'Paragraph line $i with plenty of words to overflow.',
      ).join('\n');
      await enterNexText(tester, nexInputs(), longBody);
      await tester.pumpAndSettle();

      final send = find.byKey(const ValueKey('capture-send'));
      expect(tester.getRect(send).bottom, lessThanOrEqualTo(640 - 280 + 1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty close shows no checkmark and resting empty Send uses subdued surface fill',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.hasStrings') return {'value': false};
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await openSheet(tester, viewInsetBottom: 0);
      final sendBtnFinder = find.descendant(
        of: find.byKey(const ValueKey('capture-send')),
        matching: find.byType(IconButton),
      );
      final emptyButton = tester.widget<IconButton>(sendBtnFinder);
      final scheme = Theme.of(tester.element(sendBtnFinder)).colorScheme;
      expect(
        emptyButton.style?.backgroundColor?.resolve({}),
        scheme.surfaceContainerHighest,
      );

      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pump();
      expect(find.byKey(const ValueKey('sent')), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(CaptureSheet), findsNothing);
    },
  );

  testWidgets(
    'whitespace keeps remind disabled and clearing text resets alarm_on icon',
    (tester) async {
      await openSheet(tester, viewInsetBottom: 0);
      final field = nexInputs();

      await enterNexText(tester, field, '   \n  ');
      await tester.pump();
      final remindFinder = find.byKey(const ValueKey('capture-remind'));
      expect(tester.widget<IconButton>(remindFinder).onPressed, isNull);

      await enterNexText(tester, field, 'Call dentist');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(tester.widget<IconButton>(remindFinder).onPressed, isNotNull);

      final note = (await harness.db.timeline()).single;
      await harness.db.setDueAt(
        note.id,
        DateTime.now().add(const Duration(hours: 2)).toUtc(),
      );
      await tester.tap(remindFinder);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(ReminderWheel))).pop();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Icon>(
              find.descendant(of: remindFinder, matching: find.byType(Icon)),
            )
            .icon,
        Icons.alarm_on,
      );

      await enterNexText(tester, field, '');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(
        tester
            .widget<Icon>(
              find.descendant(of: remindFinder, matching: find.byType(Icon)),
            )
            .icon,
        Icons.alarm_add_outlined,
      );
    },
  );

  testWidgets(
    'switching Note -> Code detects language and clearing Code resets it',
    (tester) async {
      await openSheet(tester, viewInsetBottom: 0);
      final field = nexInputs();
      final sheet = find.byType(CaptureSheet);
      final l10n = AppLocalizations.of(tester.element(sheet));

      await enterNexText(tester, field, 'void main() {\n  print("hi");\n}');
      await tester.pump();
      await tester.tap(
        find.descendant(of: sheet, matching: find.text(l10n.code)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();

      var notes = await harness.db.timeline();
      expect(notes.single.content, startsWith('```dart\n'));

      await openSheet(tester, viewInsetBottom: 0);
      await tester.tap(
        find.descendant(
          of: find.byType(CaptureSheet),
          matching: find.text('Code'),
        ),
      );
      await tester.pumpAndSettle();
      final codeField = nexInputs();
      await enterNexText(tester, codeField, 'void main() {\n  print("hi");\n}');
      await tester.pump();
      await enterNexText(tester, codeField, '');
      await tester.pump();
      await enterNexText(tester, codeField, 'def greet():\n    return "hi"');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();

      notes = await harness.db.timeline();
      expect(notes.first.content, startsWith('```python\n'));
    },
  );

  testWidgets(
    'Link mode Paste accepts title+URL and whitespace clipboard clears Paste offer',
    (tester) async {
      var clipText = 'Read this https://example.com/post';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          switch (call.method) {
            case 'Clipboard.hasStrings':
              return {'value': true};
            case 'Clipboard.getData':
              return {'text': clipText};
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

      await openSheet(tester, viewInsetBottom: 0);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CaptureSheet)),
      );
      await tester.tap(find.text(l10n.link));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('paste')), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      clipText = '   \n\t ';
      await openSheet(tester, viewInsetBottom: 0);
      expect(find.byKey(const ValueKey('paste')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.captureClipboardEmpty), findsOneWidget);
      expect(find.byKey(const ValueKey('paste')), findsNothing);
    },
  );

  testWidgets(
    'nexShowPanel lifts above keyboard and zeroes viewInsets for children',
    (tester) async {
      await openSheet(
        tester,
        size: const Size(1200, 800),
        viewInsetBottom: 300,
        widePanel: true,
      );
      final panelRect = tester.getRect(find.byType(CaptureSheet));
      expect(panelRect.bottom, lessThanOrEqualTo(500));
      expect(
        MediaQuery.viewInsetsOf(tester.element(find.byType(CaptureSheet)))
            .bottom,
        0,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'capturing while filtered offers Show banner that clears filters and reveals note',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await harness.services.captureText('Reminder note');
      final reminderNote = (await harness.db.timeline()).single;
      await harness.services.setDueAt(
        reminderNote.id,
        DateTime.now().add(const Duration(days: 1)).toUtc(),
      );
      await harness.services.refreshTimeline();

      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      final timelineState = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      await timelineState.model.selectOnlyReminders(true);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await enterNexText(
        tester,
        find.descendant(of: find.byType(CaptureSheet), matching: nexInputs()),
        'Plain thought without reminder',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      expect(find.text(l10n.captureSavedHiddenByFilter), findsOneWidget);
      expect(find.text('Plain thought without reminder'), findsNothing);

      await tester.tap(find.text(l10n.captureShowInTimeline));
      await tester.pumpAndSettle();
      expect(find.text('Plain thought without reminder'), findsOneWidget);
      expect(timelineState.model.filtering, isFalse);
      nexHideBanner();
    },
  );

  testWidgets(
    'capturing into a collapsed Today group automatically unfolds it',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await harness.services.captureText('Earlier today');
      await harness.preferences.setCollapsedTimelineGroups({'today'});
      await harness.services.refreshTimeline();

      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      expect(find.text('Earlier today'), findsNothing);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await enterNexText(
        tester,
        find.descendant(of: find.byType(CaptureSheet), matching: nexInputs()),
        'Fresh capture',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();

      expect(find.text('Fresh capture'), findsOneWidget);
      expect(
        tester
            .state<TimelineScreenState>(find.byType(TimelineScreen))
            .model
            .collapsedGroups,
        isNot(contains('today')),
      );
    },
  );

  testWidgets('Ctrl+N does not stack a second CaptureSheet', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('CommitReceipt uses RTL-aware BorderRadiusDirectional', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: CommitReceipt(
            active: true,
            onDone: () {},
            child: const SizedBox(width: 80, height: 40),
          ),
        ),
      ),
    );
    await tester.pump();
    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.borderRadius, isA<BorderRadiusDirectional>());
    final directional = decoration.borderRadius! as BorderRadiusDirectional;
    expect(directional.topStart, const Radius.circular(NexRadius.xs));
    expect(directional.topEnd, Radius.zero);
  });

  testWidgets(
    'camera sheet has a top handle and ignores viewPadding.top in status overlay',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(top: 50);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(
                  showNexCamera(
                    context,
                    cameras: () async => const [
                      CameraDescription(
                        name: '0',
                        lensDirection: CameraLensDirection.back,
                        sensorOrientation: 90,
                      ),
                    ],
                    video: true,
                  ),
                ),
                child: const Text('cam'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('cam'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.chevron_left), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
      final handle = find.byType(NexSheetHandle);
      expect(handle, findsOneWidget);
      final hint = find.byKey(const ValueKey('hint'));
      final sheetRect = tester.getRect(
        find.ancestor(of: hint, matching: find.byType(ClipRRect)).first,
      );
      expect(tester.getTopLeft(hint).dy - sheetRect.top, NexSpacing.md);
      expect(tester.getTopLeft(handle).dy, sheetRect.top);
      await tester.pump(const Duration(seconds: 9));
      await tester.pump(const Duration(seconds: 9));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(handle, findsNothing);
    },
  );

  testWidgets(
    'OsCaptureBridge exposes lastCapturedNoteId for shared_file and OS capture exits inline search',
    (tester) async {
      final sample = File('${harness.root.path}/sample.txt')
        ..writeAsStringSync('hello');
      final bridge = OsCaptureBridge(harness.services);
      addTearDown(bridge.dispose);

      final saved = await tester.runAsync(
        () => bridge.handle({
          'type': 'shared_file',
          'path': sample.path,
          'filename': 'sample.txt',
          'mimeType': 'text/plain',
        }),
      );
      expect(saved, isTrue);
      final note = (await harness.db.timeline()).single;
      expect(bridge.lastCapturedNoteId, note.id);

      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        NexApp(
          services: harness.services,
          preferences: harness.preferences,
          osCapture: bridge,
        ),
      );
      await tester.pumpAndSettle();

      final timelineState = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      unawaited(timelineState.revealSearch());
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(TimelineScreen),
          matching: find.byIcon(Icons.close),
        ),
        findsOneWidget,
      );

      await bridge.handle({'type': 'text_capture', 'mode': 'text'});
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CaptureSheet), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CaptureSheet), findsNothing);
      expect(find.byType(TimelineScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TimelineScreen),
          matching: find.byIcon(Icons.close),
        ),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
