import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/profile/profile_constellation.dart';
import 'package:nex_client/screens/profile/profile_header.dart';
import 'package:nex_client/screens/profile_screen.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

/// Settings is a page, like Tools and the library: it opens over the
/// timeline, its categories open pages of their own, and back walks out of
/// them one at a time.
void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_settings_dismiss_',
      onboarded: false,
    );
    services = harness.services;
    preferences = harness.preferences;
    preferences = await NexPreferences.load();
    await preferences.setLocale('en');
    // Every one of these tests starts from an empty preference store, which
    // is exactly what a first-ever launch looks like — so without this they
    // would all open on the onboarding screen instead of the timeline.
    // Onboarding has its own test file.
    await preferences.completeOnboarding();
    await preferences.completeTour();
  });

  tearDown(() => harness.dispose());

  testWidgets('a category opens its own page, and back returns', (
    tester,
  ) async {
    // Categories used to fold open in place, and remembered which were open.
    // Each now has its own page: the front page stays one line per category.
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    final about = find.byKey(const ValueKey('settings-category-about'));
    await tester.scrollUntilVisible(
      about,
      240,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('settings-home')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Check for updates automatically'), findsNothing);
    await tester.tap(about);
    await tester.pumpAndSettle();
    expect(find.text('Check automatically'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Check automatically'), findsNothing);
    expect(about, findsOneWidget);
  });

  testWidgets('Settings opens as a page, and back returns to the timeline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 16);
    tester.view.padding = const FakeViewPadding(bottom: 16);
    const gestureInset = 44.0;
    tester.view.systemGestureInsets = const FakeViewPadding(
      bottom: gestureInset,
    );
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsOneWidget);
    // A page has a way back, where the sheet had a close button.
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
    final search = find.byKey(const ValueKey('settings-search-surface'));
    expect(
      tester.getBottomLeft(search).dy,
      lessThanOrEqualTo(844 - gestureInset),
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);
    expect(homeProfileMenu(tester), findsOneWidget);
  });

  testWidgets(
    'Persian Settings puts AI first and keeps search above system UI',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(bottom: 24);
      tester.view.padding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.reset);
      await preferences.setDisplayName('سعید');
      await preferences.setProfileBio('طراح گرافیک');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.35),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: SettingsSheet(services: services, preferences: preferences),
        ),
      );
      await tester.pumpAndSettle();

      final card = find.byKey(const ValueKey('settings-profile-surface'));
      final ai = find.byKey(const ValueKey('settings-category-intelligence'));
      final search = find.byKey(const ValueKey('settings-search-surface'));
      expect(
        find.descendant(of: card, matching: find.byType(ProfileConstellation)),
        findsNothing,
      );
      expect(
        find.descendant(of: card, matching: find.text('طراح گرافیک')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-portrait-preview')),
        findsNothing,
      );
      expect(
        tester.getTopLeft(ai).dy,
        greaterThan(tester.getBottomLeft(card).dy),
      );
      expect(
        tester.getTopLeft(find.text('شخصی‌سازی')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(ai).dy),
      );
      final rect = tester.getRect(search);
      expect(rect.bottom, lessThanOrEqualTo(640 - 24));
      await tester.drag(
        find.byKey(const ValueKey('settings-home')),
        const Offset(0, -460),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(search), rect);

      tester.view.padding = const FakeViewPadding();
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      final input = find.descendant(
        of: search,
        matching: find.byType(TextField),
      );
      await tester.enterText(input, 'پشتیبان');
      await tester.pumpAndSettle();
      expect(tester.getRect(search).bottom, lessThanOrEqualTo(640 - 260));
      expect(find.byKey(const ValueKey('settings-results')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['fa', 'en']) {
    testWidgets(
      'Settings profile aligns every optional field combination in $language',
      (tester) async {
        tester.view.physicalSize = const Size(320, 680);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24);
        addTearDown(tester.view.reset);
        await preferences.setDisplayName('سعید · A long profile name');
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.65)),
              child: child!,
            ),
            home: SettingsSheet(services: services, preferences: preferences),
          ),
        );
        await tester.pumpAndSettle();
        final avatar = find.byKey(const ValueKey('settings-profile-avatar'));
        final card = find.byKey(const ValueKey('settings-profile-surface'));
        final info = find.byKey(const ValueKey('settings-profile-info'));
        final portrait = find.byKey(
          const ValueKey('settings-portrait-preview'),
        );
        const bio = 'طراح گرافیک · Graphic designer';
        final samplePortrait = NexPortrait(
          headline: 'A curious designer with a long profile headline',
          portrait: 'You make things simpler.',
          traits: const [
            NexPortraitTrait(name: 'Curiosity', score: 80, line: 'Explores.'),
            NexPortraitTrait(name: 'Clarity', score: 75, line: 'Simplifies.'),
            NexPortraitTrait(name: 'Rhythm', score: 65, line: 'Keeps at it.'),
          ],
          strengths: const [],
          invitation: '',
          writtenAt: DateTime(2026, 12, 1),
          basedOn: 12,
        );
        double? noOptionalHeight;
        for (var mask = 0; mask < 8; mask++) {
          final showBio = (mask & 1) != 0;
          final showBirthday = (mask & 2) != 0;
          final showPortrait = (mask & 4) != 0;
          await preferences.setProfileBio(showBio ? bio : '');
          await preferences.setProfileBirthday(
            showBirthday ? DateTime(1995, 5, 3) : null,
          );
          await preferences.setProfilePortrait(
            showPortrait ? samplePortrait : null,
          );
          await tester.pumpAndSettle();
          final avatarRect = tester.getRect(avatar);
          final cardRect = tester.getRect(card);
          expect(avatarRect.width, closeTo(nexProfileAvatarSize, 0.01));
          expect(avatarRect.center.dy, closeTo(cardRect.center.dy, 0.01));
          expect(
            tester.getRect(info).center.dy,
            closeTo(avatarRect.center.dy, 0.01),
          );
          expect(
            avatarRect.center.dx,
            language == 'fa' ? lessThan(160) : greaterThan(160),
          );
          expect(
            find.descendant(of: card, matching: find.text(bio)),
            showBio ? findsOneWidget : findsNothing,
          );
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(Icons.cake_outlined),
            ),
            showBirthday ? findsOneWidget : findsNothing,
          );
          final badge = find.byKey(const ValueKey('settings-profile-birthday'));
          expect(badge, showBirthday ? findsOneWidget : findsNothing);
          if (showBirthday) {
            expect(tester.widget<ProfileBirthdayBadge>(badge), isNotNull);
            final icon = tester.widget<Icon>(
              find.descendant(
                of: badge,
                matching: find.byIcon(Icons.cake_outlined),
              ),
            );
            expect(icon.size, 16);
          }
          expect(portrait, showPortrait ? findsOneWidget : findsNothing);
          expect(
            find.descendant(
              of: card,
              matching: find.byType(ProfileConstellation),
            ),
            findsNothing,
          );
          if (mask == 0) {
            noOptionalHeight = cardRect.height;
            expect(cardRect.height, nexProfileAvatarSize + 2 * NexSpacing.md);
          }
          if (mask == 7) {
            expect(cardRect.height, greaterThan(noOptionalHeight!));
            final element = tester.element(avatar);
            final scroll = tester
                .state<ScrollableState>(
                  find.descendant(
                    of: find.byKey(const ValueKey('settings-home')),
                    matching: find.byType(Scrollable),
                  ),
                )
                .position;
            final pinDistance = avatarRect.top - 24 - (kToolbarHeight - 48) / 2;
            scroll.jumpTo(pinDistance / 2);
            await tester.pump();
            expect(
              tester.getRect(avatar).width,
              closeTo((nexProfileAvatarSize + 48) / 2, 0.1),
            );
            scroll.jumpTo(pinDistance + 1);
            await tester.pump();
            expect(tester.getRect(avatar).width, closeTo(48, 0.01));
            expect(
              tester.getRect(avatar).bottom,
              lessThanOrEqualTo(24 + kToolbarHeight),
            );
            expect(identical(tester.element(avatar), element), isTrue);
            scroll.jumpTo(0);
            await tester.pump();
            expect(tester.getRect(avatar), avatarRect);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets('one Settings avatar follows the scroll in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 520);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      await preferences.setDisplayName('سعید · A long profile name');
      await preferences.setProfileBio('طراح گرافیک · Graphic designer');
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsSheet(services: services, preferences: preferences),
        ),
      );
      await tester.pumpAndSettle();

      final avatar = find.byKey(const ValueKey('settings-profile-avatar'));
      final card = find.byKey(const ValueKey('settings-profile-surface'));
      final search = find.byKey(const ValueKey('settings-search-surface'));
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(const ValueKey('settings-home')),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      final original = tester.getRect(avatar);
      final cardRect = tester.getRect(card);
      final element = tester.element(avatar);
      final searchRect = tester.getRect(search);
      expect(original.top, greaterThan(tester.getTopLeft(card).dy));
      expect(
        original.center.dx,
        language == 'fa' ? lessThan(160) : greaterThan(160),
      );

      scroll.jumpTo(40);
      await tester.pump();
      final midway = tester.getRect(avatar);
      expect(midway.top, lessThan(original.top));
      expect(midway.width, lessThan(original.width));
      expect(midway.width, greaterThan(48));

      expect(scroll.maxScrollExtent, greaterThan(90));
      scroll.jumpTo(90);
      await tester.pump();
      final pinned = tester.getRect(avatar);
      expect(pinned.top, greaterThanOrEqualTo(24));
      expect(pinned.bottom, lessThanOrEqualTo(24 + kToolbarHeight));
      expect(pinned.width, closeTo(48, 0.001));
      expect(
        language == 'fa' ? pinned.left : pinned.right,
        closeTo(language == 'fa' ? cardRect.left : cardRect.right, 0.001),
      );
      expect(
        pinned.center.dx,
        language == 'fa'
            ? lessThan(original.center.dx)
            : greaterThan(original.center.dx),
      );
      expect(identical(tester.element(avatar), element), isTrue);
      expect(tester.getRect(search), searchRect);

      scroll.jumpTo(0);
      await tester.pump();
      expect(tester.getRect(avatar), original);
      expect(identical(tester.element(avatar), element), isTrue);
      scroll.jumpTo(90);
      await tester.pump();
      await tester.tap(avatar);
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'saved portrait preview opens the portrait in the existing profile',
    (tester) async {
      await preferences.setProfilePortrait(
        NexPortrait(
          headline: 'A curious designer',
          portrait: 'You make things simpler.',
          traits: const [
            NexPortraitTrait(name: 'Curiosity', score: 80, line: 'Explores.'),
            NexPortraitTrait(name: 'Clarity', score: 75, line: 'Simplifies.'),
            NexPortraitTrait(name: 'Rhythm', score: 65, line: 'Keeps at it.'),
          ],
          strengths: const [],
          invitation: '',
          writtenAt: DateTime(2026, 12, 1),
          basedOn: 12,
        ),
      );
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();
      await openHomeSettings(tester);
      await tester.pumpAndSettle();
      final preview = find.byKey(const ValueKey('settings-portrait-preview'));
      expect(
        find.descendant(
          of: preview,
          matching: find.byWidgetPredicate(
            (w) => w is NexTextSurface && w.text == 'A curious designer',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      final portrait = find.byKey(const ValueKey('profile-portrait'));
      expect(portrait, findsOneWidget);
      final title = find.descendant(
        of: portrait,
        matching: find.text(
          lookupAppLocalizations(const Locale('en')).portraitTitle,
        ),
      );
      expect(title.hitTestable(), findsOneWidget);
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scroll.position.pixels, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );
}
