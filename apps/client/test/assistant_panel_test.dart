import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/ai_chat_sheet.dart';
import 'package:nex_client/widgets/assistant_settings.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ai/cloud.dart';

/// The chat had no way to reach the settings that decide what its next answer
/// looks like — the one place where you notice one needs changing.
void main() {
  late NexPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await NexPreferences.load();
  });

  testWidgets('the panel opens over the chat and lays out', (tester) async {
    // The same tall viewport its sibling below already uses, and for the same
    // reason: the panel is a lazy `ListView`, so a group past the fold is not
    // built at all and `find.text` cannot see it. At the default 800x600 this
    // test was really asserting "the panel is short enough", which is not
    // what it is for — one line of helper text added to the first group was
    // enough to push the last group out and fail it.
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AssistantSettingsPanel.show(
                  context,
                  preferences: preferences,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(AssistantSettingsBody), findsOneWidget);
    expect(find.text('Personalization'), findsOneWidget);
    // Nothing behind it was replaced: the conversation this is judged against
    // is the whole reason the panel exists.
    expect(find.text('open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a change made there is kept', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AssistantSettingsBody(preferences: preferences)),
      ),
    );
    await tester.pumpAndSettle();

    expect(preferences.aiNotesOnly, isTrue);
    await tester.tap(find.widgetWithText(NexSwitchTile, 'Stay in my notes'));
    await tester.pumpAndSettle();
    expect(preferences.aiNotesOnly, isFalse);
  });

  testWidgets('voice review is offered only where the assistant can hear', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: AssistantSettingsBody(preferences: preferences)),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show();
    expect(find.text('Check what I said before sending'), findsNothing);

    await preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'k'),
    );
    await show();
    expect(find.text('Check what I said before sending'), findsOneWidget);
    expect(preferences.aiVoiceReview, isFalse);
  });
  testWidgets('compact choices preserve tone, length and creativity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AssistantSettingsBody(preferences: preferences)),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(AssistantSettingsBody)),
    );
    final custom = find.widgetWithText(ChoiceChip, l10n.assistantStyleCustom);
    expect(custom, findsOneWidget);
    expect(
      find.widgetWithText(ChoiceChip, l10n.assistantStyleNatural),
      findsOneWidget,
    );
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(preferences.aiResponseStyle, AiResponseStyle.custom);
    expect(tester.widget<ChoiceChip>(custom).selected, isTrue);
    expect(find.text(l10n.assistantInstructionSubtitle), findsOneWidget);
    await tester.tap(find.text(l10n.assistantLengthFull));
    await tester.pumpAndSettle();
    expect(preferences.aiAnswerLength, AiAnswerLength.full);
    final slider = find.byKey(const ValueKey('assistant-creativity-slider'));
    tester.widget<Slider>(slider).onChanged!(2);
    await tester.pumpAndSettle();
    expect(preferences.aiCreativity, AiCreativity.inventive);
    expect(tester.takeException(), isNull);
  });

  for (final lang in ['en', 'fa']) {
    testWidgets('compact choices at large type on narrow phones ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 5000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
            child: Scaffold(
              body: AssistantSettingsBody(preferences: preferences),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(AssistantSettingsBody)),
      );
      final slider = find.byKey(const ValueKey('assistant-creativity-slider'));
      tester.widget<Slider>(slider).onChanged!(2);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Slider>(slider).label,
        l10n.assistantCreativityInventive,
      );
      await tester.tap(find.byTooltip(l10n.cropReset));
      await tester.pumpAndSettle();
      expect(preferences.aiCreativity, AiCreativity.balanced);
      expect(tester.takeException(), isNull);
    });
  }
}
