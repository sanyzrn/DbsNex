import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/screens/ai_provider_screen.dart';
import 'package:nex_ui/nex_ui.dart';

/// Saving a provider used to be a button that did nothing observable: no
/// confirmation, no error, and the button looked exactly the same afterwards.
/// There was no way to tell whether a key had been kept.
void main() {
  late NexPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await NexPreferences.load();
    await preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'first'),
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    http.Client? client,
    bool reducedMotion = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: reducedMotion ? nexDarkTheme() : nexLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: child!,
      ),
      home: AiProviderScreen(preferences: preferences, client: client),
    ),
  );

  Finder screenBeam(WidgetTester tester) {
    final size = tester.getSize(find.byType(Scaffold));
    return find.byElementPredicate((element) {
      if (element.widget case CustomPaint(:final painter)
          when painter != null) {
        final render = element.findRenderObject();
        return render is RenderBox && render.hasSize && render.size == size;
      }
      return false;
    }, description: 'the full-screen border paint');
  }

  const resultKey = ValueKey('ai-connection-result');

  // The action bar is pinned, so the button is on screen whatever the list
  // above it is scrolled to.
  Finder saveButton() => find.widgetWithText(OutlinedButton, 'Save');

  /// The key field sits below six provider rows, so it has to be scrolled to
  /// — exactly as a person would. The action bar is what must *not* need
  /// scrolling, and it does not.
  Future<Finder> keyField(WidgetTester tester) async {
    final finder = find.widgetWithText(TextField, 'API key');
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    return finder;
  }

  bool saveEnabled(WidgetTester tester) =>
      tester.widget<OutlinedButton>(saveButton()).onPressed != null;

  for (final locale in ['en', 'fa']) {
    testWidgets(
      '$locale advanced model routes save on a small large-text screen',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await preferences.setAiProvider(
          const AiProviderConfig(
            provider: AiProvider.custom,
            apiKey: 'key',
            baseUrl: 'https://example.com/chat',
            model: 'chat',
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            theme: locale == 'fa' ? nexDarkTheme() : nexLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: AiProviderScreen(
              preferences: preferences,
              client: MockClient(
                (request) async => http.Response(
                  jsonEncode(
                    request.url.path == '/transcribe'
                        ? {'text': ''}
                        : {
                            'choices': [
                              {
                                'message': {'content': 'ok'},
                              },
                            ],
                          },
                  ),
                  200,
                ),
              ),
            ),
          ),
        );
        final title = find.text(
          locale == 'fa' ? 'مدل‌های گفتار و جستجو' : 'Speech and search models',
        );
        await tester.scrollUntilVisible(
          title,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title);
        await tester.pumpAndSettle();
        final url = find.byKey(const ValueKey('ai-custom-audio-url'));
        await tester.scrollUntilVisible(
          url,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(url, 'https://example.com/transcribe');
        await tester.pump();
        await tester.tap(
          find.text(locale == 'fa' ? 'تست اتصال' : 'Test connection'),
        );
        await tester.pumpAndSettle();
        expect(
          preferences.aiProvider.transcriptionUrl,
          'https://example.com/transcribe',
        );
        // Found by asking the address that was typed (2.1.8).
        expect(preferences.aiProvider.audio, AiCapabilityMode.enabled);
        expect(preferences.aiProvider.supportsTranscription, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'a delayed successful test never saves a newly selected provider',
    (tester) async {
      final pending = Completer<http.Response>();
      final client = MockClient((_) => pending.future);
      await pump(tester, client: client);
      await tester.tap(find.text('Test connection'));
      await tester.pump();
      await tester.tap(find.text(AiProvider.gemini.label));
      await tester.pump();
      pending.complete(
        http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'ok'},
              },
            ],
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(preferences.aiProvider.provider, AiProvider.openai);
      expect(preferences.configFor(AiProvider.gemini).apiKey, isEmpty);
      expect(find.textContaining('Connected. Model'), findsNothing);
      expect(screenBeam(tester), findsNothing);
    },
  );

  testWidgets('editing credentials cannot bypass connection testing', (
    tester,
  ) async {
    await pump(tester);
    expect(
      saveEnabled(tester),
      isFalse,
      reason: 'nothing on screen differs from what is stored',
    );

    await tester.enterText(await keyField(tester), 'second');
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
    expect(preferences.aiProvider.apiKey, 'first');
  });

  testWidgets(
    'successful testing confirms, stores, and disables itself again',
    (tester) async {
      await pump(
        tester,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'ok'},
                },
              ],
            }),
            200,
          ),
        ),
      );
      await tester.enterText(await keyField(tester), 'second');
      await tester.pump();
      expect(saveEnabled(tester), isFalse);
      await tester.tap(find.text('Test connection'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(screenBeam(tester), findsOneWidget);
      await tester.pumpAndSettle();
      expect(screenBeam(tester), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(resultKey),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      final result = tester.widget<Container>(find.byKey(resultKey));
      final style = result.decoration! as BoxDecoration;
      final border = style.border! as Border;
      expect(style.color, isNotNull);
      expect(border.top.color.g, greaterThan(border.top.color.r));
      expect(find.textContaining('Connected. Model'), findsOneWidget);

      expect(find.text('Provider saved.'), findsOneWidget);
      expect(preferences.aiProvider.apiKey, 'second');
      expect(
        saveEnabled(tester),
        isFalse,
        reason: 'what is on screen is now what is in effect',
      );
    },
  );

  testWidgets('reduced motion keeps the green confirmation without a sweep', (
    tester,
  ) async {
    await pump(
      tester,
      reducedMotion: true,
      client: MockClient(
        (_) async =>
            http.Response('{"choices":[{"message":{"content":"ok"}}]}', 200),
      ),
    );
    await tester.tap(find.text('Test connection'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(screenBeam(tester), findsNothing);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(resultKey),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    final banner = find.byKey(resultKey);
    expect(banner, findsOneWidget);
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: banner,
              matching: find.byIcon(Icons.check_circle_outline),
            ),
          )
          .color
          ?.g,
      greaterThan(0.75),
    );
  });

  testWidgets('choosing no provider can be saved', (tester) async {
    // The save button used to live inside the block that only renders when a
    // provider is chosen, so picking "none" was a choice with nowhere to go.
    await pump(tester);
    await tester.tap(find.text(AiProvider.none.label));
    await tester.pumpAndSettle();

    expect(saveEnabled(tester), isTrue);
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect(preferences.aiProvider.provider, AiProvider.none);
  });

  testWidgets(
    "switching providers shows each one's own key, not the one just left",
    (tester) async {
      // Gemini was configured once before, then OpenAI was made active again —
      // Gemini's key must still be there when the screen switches back to it.
      await preferences.setAiProvider(
        const AiProviderConfig(
          provider: AiProvider.gemini,
          apiKey: 'gemini-key',
        ),
      );
      await preferences.setAiProvider(
        const AiProviderConfig(provider: AiProvider.openai, apiKey: 'first'),
      );
      await pump(tester);

      await tester.tap(find.text(AiProvider.gemini.label));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(await keyField(tester)).controller!.text,
        'gemini-key',
        reason: 'Gemini\'s own saved key, not OpenAI\'s',
      );
      // Selecting even an already stored cloud provider requires a fresh test.
      expect(saveEnabled(tester), isFalse);

      await tester.tap(find.text(AiProvider.openai.label));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(await keyField(tester)).controller!.text,
        'first',
        reason: 'back to OpenAI, whose key was never touched',
      );
      expect(
        saveEnabled(tester),
        isFalse,
        reason: 'already active, and its fields still match what is stored',
      );
    },
  );
  testWidgets(
    'empty or rejected credentials never change the active provider',
    (tester) async {
      var requests = 0;
      await pump(
        tester,
        client: MockClient((_) async {
          requests++;
          return http.Response('Unauthorized', 401);
        }),
      );
      await tester.enterText(await keyField(tester), '');
      await tester.pump();
      expect(saveEnabled(tester), isFalse);
      await tester.tap(find.text('Test connection'));
      await tester.pumpAndSettle();
      expect(requests, 0);
      expect(preferences.aiProvider.apiKey, 'first');
      await tester.enterText(await keyField(tester), 'rejected');
      await tester.pump();
      await tester.tap(find.text('Test connection'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(preferences.aiProvider.apiKey, 'first');
      expect(saveEnabled(tester), isFalse);
      expect(screenBeam(tester), findsNothing);
    },
  );
}
