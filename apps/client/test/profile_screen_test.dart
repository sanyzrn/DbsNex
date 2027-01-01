import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/display_date.dart';
import 'package:nex_client/platform/profile_photo.dart';
import 'package:nex_client/screens/profile/profile_header.dart';
import 'package:nex_client/screens/profile/profile_photo_editor.dart';
import 'package:nex_client/screens/profile_screen.dart';

import 'support/nex_harness.dart';

class _ProfileGallery extends ImagePickerPlatform {
  _ProfileGallery(this.path);

  final String path;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    expect(source, ImageSource.gallery);
    return XFile(path);
  }
}

void main() {
  group('the next birthday', () {
    test('counts down to the day and turns a year older on it', () {
      final born = DateTime(2000, 3, 10);
      expect(profileBirthdayInfo(born, DateTime(2026, 3, 9), solar: false), (
        age: 25,
        daysUntil: 1,
      ));
      expect(
        profileBirthdayInfo(born, DateTime(2026, 3, 10, 18), solar: false),
        (age: 26, daysUntil: 0),
      );
      expect(profileBirthdayInfo(born, DateTime(2026, 3, 11), solar: false), (
        age: 26,
        daysUntil: 364,
      ));
    });

    test('29 February comes round on the 28th in other years', () {
      expect(
        profileBirthdayInfo(
          DateTime(2004, 2, 29),
          DateTime(2027, 2, 27),
          solar: false,
        ),
        (age: 22, daysUntil: 1),
      );
    });

    test('a Persian birthday comes round on its Persian day', () {
      final born = nexGregorianDate(1370, 1, 1);
      final eve = nexGregorianDate(
        1405,
        1,
        1,
      ).subtract(const Duration(days: 1));
      expect(profileBirthdayInfo(born, eve, solar: true), (
        age: 34,
        daysUntil: 1,
      ));
    });
  });

  testWidgets(
    'Persian profile toolbar fits a narrow screen and respects reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.6),
            ),
            child: ProfilePhotoEditor(
              image: File('assets/branding/text_logo_light.png')
                  .readAsBytesSync(),
            ),
          ),
        ),
      );
      final frame = find.byKey(const ValueKey('profile-photo-frame'));
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && frame.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          await tester.pump();
        }
      });
      expect(frame, findsOneWidget);
      final save = find.byKey(const ValueKey('profile-photo-confirm'));
      final rotate = find.byIcon(Icons.rotate_90_degrees_cw_outlined);
      expect(tester.getCenter(save).dx, lessThan(tester.getCenter(rotate).dx));
      expect(tester.getSize(save).height, greaterThanOrEqualTo(48));
      await tester.tap(rotate);
      await tester.pump();
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  group('the page', () {
    late NexTestHarness harness;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'nex_profile_');
    });

    tearDown(() => harness.dispose());

    Future<void> show(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ProfileScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the header shows the name while it is typed', (tester) async {
      await show(tester);
      final save = find.byKey(const ValueKey('profile-save'));
      expect(save, findsNothing);
      expect(
        find.descendant(
          of: find.byType(ProfileHeader),
          matching: find.text('Your name'),
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField).first, 'Sara Rahimi');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(ProfileHeader),
          matching: find.text('Sara Rahimi'),
        ),
        findsOneWidget,
      );
      // No picture: the initials stand in for one.
      expect(find.text('S‌R'), findsOneWidget);
      expect(save, findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pumpAndSettle();
      expect(save, findsNothing);
    });

    testWidgets('a birthday-only change exposes Save', (tester) async {
      await harness.preferences.setProfileBirthday(DateTime(1995, 5, 3));
      await show(tester);
      final save = find.byKey(const ValueKey('profile-save'));
      expect(save, findsNothing);
      final clear = find.descendant(
        of: find.byKey(const ValueKey('profile-birthday')),
        matching: find.byIcon(Icons.close),
      );
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(save, findsOneWidget);
      expect(find.byType(ProfileBirthdayBadge), findsNothing);
      expect(harness.preferences.profileBirthday, DateTime(1995, 5, 3));
    });

    testWidgets('gallery photo is framed before replacing the local avatar', (
      tester,
    ) async {
      final old = nextProfilePhotoPath(harness.services.mediaDir, '.png');
      File(old)
        ..createSync(recursive: true)
        ..writeAsBytesSync(img.encodePng(img.Image(width: 8, height: 8)));
      await harness.preferences.setProfilePhotoPath(old);
      final input = img.Image(width: 160, height: 240);
      for (final pixel in input) {
        pixel.setRgb(pixel.x, pixel.y, 190);
      }
      final raw = File('${harness.services.mediaDir}/profile-input.png')
        ..writeAsBytesSync(img.encodePng(input));
      final previous = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = _ProfileGallery(raw.path);
      addTearDown(() => ImagePickerPlatform.instance = previous);
      await show(tester);

      final confirm = find.byKey(const ValueKey('profile-photo-confirm'));
      Future<void> waitFor(bool Function() check) async {
        await tester.runAsync(() async {
          final end = DateTime.now().add(const Duration(seconds: 8));
          while (!check() && DateTime.now().isBefore(end)) {
            await tester.pump(const Duration(milliseconds: 16));
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
        });
        expect(check(), isTrue);
        await tester.pumpAndSettle();
      }

      Future<void> pick() async {
        await tester.tap(find.byTooltip('Change profile photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('profile-photo-gallery')));
        await waitFor(
          () =>
              confirm.evaluate().isNotEmpty &&
              tester.widget<FilledButton>(confirm).onPressed != null,
        );
      }

      await pick();
      final frame = find.byKey(const ValueKey('profile-photo-frame'));
      expect(frame, findsOneWidget);
      final save = tester.getRect(confirm);
      for (final label in ['Rotate', 'Flip']) {
        final tool = tester.getRect(find.widgetWithText(TextButton, label));
        expect(tool.height, save.height);
        expect(tool.center.dy, save.center.dy);
      }
      expect(find.byIcon(Icons.draw_outlined), findsNothing);
      expect(find.byIcon(Icons.restart_alt), findsNothing);
      expect(find.byIcon(Icons.rotate_90_degrees_cw_outlined), findsOneWidget);
      expect(find.byIcon(Icons.flip_outlined), findsOneWidget);
      expect(harness.preferences.profilePhotoPath, old);
      expect(profilePhotoFiles(harness.services.mediaDir).single.path, old);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(harness.preferences.profilePhotoPath, old);

      await pick();
      final boundary = tester.renderObject<RenderRepaintBoundary>(frame);
      Future<Color> sample([int dx = 0, int dy = 0]) async {
        final shot = boundary.toImageSync();
        try {
          final pixels = (await tester.runAsync(
            () => shot.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!;
          final at =
              ((shot.height ~/ 2 + dy) * shot.width + shot.width ~/ 2 + dx) * 4;
          return Color.fromARGB(
            255,
            pixels.getUint8(at),
            pixels.getUint8(at + 1),
            pixels.getUint8(at + 2),
          );
        } finally {
          shot.dispose();
        }
      }

      final center = tester.getCenter(frame);
      final initial = await sample();
      final outer = await sample(64);
      expect(initial.b * 255, closeTo(190, 2));
      final left = await tester.startGesture(center - const Offset(24, 0));
      final right = await tester.startGesture(center + const Offset(24, 0));
      await left.moveBy(const Offset(-65, 0));
      await right.moveBy(const Offset(65, 0));
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
      expect((await sample(64)).r, lessThan(outer.r));
      await tester.dragFrom(center, const Offset(45, 28));
      await tester.pumpAndSettle();
      final focus = await sample();
      expect(focus.r, lessThan(initial.r));
      final rightEdge = await sample(64);
      final leftEdge = await sample(-64);
      for (final icon in [
        Icons.rotate_90_degrees_cw_outlined,
        Icons.flip_outlined,
      ]) {
        final before = await sample(64);
        await tester.tap(find.byIcon(icon));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        expect(tester.renderObject(frame), same(boundary));
        final middle = await sample();
        expect(middle.b * 255, closeTo(190, 2));
        expect(middle.r * 255, closeTo(focus.r * 255, 2));
        final during = await sample(64);
        expect(during, isNot(before));
        await tester.pumpAndSettle();
        expect(await sample(64), isNot(during));
        expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      }
      expect((await sample(0, 64)).r * 255, closeTo(rightEdge.r * 255, 2));
      expect((await sample(0, -64)).r * 255, closeTo(leftEdge.r * 255, 2));
      final shown = await sample();
      await tester.tap(confirm);
      await waitFor(
        () =>
            harness.preferences.profilePhotoPath != old &&
            !File(old).existsSync(),
      );
      final target = harness.preferences.profilePhotoPath!;
      final square = img.decodePng(File(target).readAsBytesSync())!;
      expect(square.width, square.height);
      expect(square.width, inInclusiveRange(40, 159));
      final saved = square.getPixel(square.width ~/ 2, square.height ~/ 2);
      expect(saved.r, closeTo(shown.r * 255, 2));
      expect(saved.g, closeTo(shown.g * 255, 2));
      expect(
        square.getPixel(square.width - 1, 0).g,
        greaterThan(square.getPixel(0, 0).g),
      );
      expect(profilePhotoFiles(harness.services.mediaDir).single.path, target);
      expect(raw.existsSync(), isTrue);
    });

    testWidgets('the photo goes only from its own menu', (tester) async {
      final path = nextProfilePhotoPath(harness.services.mediaDir, '.png');
      File(path)
        ..createSync(recursive: true)
        ..writeAsBytesSync(img.encodePng(img.Image(width: 8, height: 8)));
      await harness.preferences.setProfilePhotoPath(path);
      await show(tester);

      // A tap beside the picture, where the full-width Remove button used
      // to reach, does nothing.
      final avatar = tester.getRect(find.byTooltip('Change profile photo'));
      await tester.tapAt(avatar.centerRight + const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(find.text('Remove photo'), findsNothing);
      expect(harness.preferences.profilePhotoPath, path);

      await tester.tap(find.byTooltip('Change profile photo'));
      await tester.pumpAndSettle();
      expect(find.text('Choose from gallery'), findsOneWidget);
      expect(find.text('Take a photo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-photo-remove')));
      await tester.pumpAndSettle();
      expect(harness.preferences.profilePhotoPath, isNull);
      expect(File(path).existsSync(), isFalse);
    });
  });
}
