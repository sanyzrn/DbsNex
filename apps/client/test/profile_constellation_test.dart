import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/profile/profile_constellation.dart';
import 'package:nex_client/screens/profile/profile_header.dart';

/// The sky behind the profile's name is drawn across the whole header, from
/// the name, and moves only when animations may.
void main() {
  Widget header(String name, {bool still = false}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: Scaffold(
      body: SizedBox(
        width: 400,
        child: ProfileHeader(
          photo: null,
          name: name,
          bio: 'graphic designer',
          birthdayLine: null,
          onPhoto: () {},
        ),
      ),
    ),
  );

  Finder sky() => find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is ConstellationPainter,
  );

  testWidgets('the sky fills the header, not one point in its middle', (
    tester,
  ) async {
    await tester.pumpWidget(header('Saeed'));
    await tester.pumpAndSettle();
    final painted = tester.getSize(sky());
    final whole = tester.getSize(find.byType(ProfileHeader));
    expect(painted, whole);
    expect(painted.width, greaterThan(300));
  });

  testWidgets('every letter is a star, within bounds', (tester) async {
    expect(ProfileConstellation.starsFor(''), 10);
    expect(ProfileConstellation.starsFor('Saeed'), 13);
    expect(ProfileConstellation.starsFor('سعید'), 12);
    expect(ProfileConstellation.starsFor('a very very long name indeed'), 24);
    expect(
      ProfileConstellation.seedOf('Saeed'),
      ProfileConstellation.seedOf('Saeed'),
    );
    expect(
      ProfileConstellation.seedOf('Saeed'),
      isNot(ProfileConstellation.seedOf('Sara')),
    );
  });

  testWidgets('it moves when it may, and holds still when animations are off', (
    tester,
  ) async {
    ProfileConstellation.enabled = true;
    addTearDown(() => ProfileConstellation.enabled = false);
    await tester.pumpWidget(header('Saeed'));
    final painter =
        tester.widget<CustomPaint>(sky()).painter! as ConstellationPainter;
    final before = painter.sky.value;
    await tester.pump(const Duration(seconds: 2));
    expect(painter.sky.value, isNot(before));

    await tester.pumpWidget(header('Saeed', still: true));
    await tester.pump();
    final quiet =
        tester.widget<CustomPaint>(sky()).painter! as ConstellationPainter;
    expect(quiet.sky.value, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(quiet.sky.value, 0);
    // The repeating sky is gone, so the test can end.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pauses sky animation while its route is sliding in or out', (
    tester,
  ) async {
    ProfileConstellation.enabled = true;
    addTearDown(() => ProfileConstellation.enabled = false);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();

    nav.currentState!.push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => const Scaffold(
          body: SizedBox(
            width: 300,
            height: 120,
            child: ProfileConstellation(name: 'Saeed', color: Colors.black),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final painter =
        tester.widget<CustomPaint>(sky()).painter! as ConstellationPainter;
    final atPush = painter.sky.value;
    // Mid-entrance: constellation stays paused so it does not repaint at 120 Hz.
    await tester.pump(const Duration(milliseconds: 120));
    expect(painter.sky.value, atPush);

    // Once the route finishes entering, motion starts cleanly.
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final afterSettle = painter.sky.value;
    expect(afterSettle, greaterThan(atPush));

    // Mid-exit: pauses again until gone.
    nav.currentState!.pop();
    await tester.pump();
    final atPop = painter.sky.value;
    await tester.pump(const Duration(milliseconds: 120));
    expect(painter.sky.value, atPop);

    await tester.pumpAndSettle();
  });
}
