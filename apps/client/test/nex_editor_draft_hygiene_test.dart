import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/editor_drafts.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/checklist_capture_sheet.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_client/widgets/snippet_editor_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A draft that is no longer an edit must not outlive the editor.
///
/// The sheets write a draft on every keystroke so a process death can bring
/// the words back. When the person undoes everything and the text is the
/// saved text again, that draft describes nothing unsaved — and if it stays,
/// it resurfaces the next time the editor opens, even when the note has been
/// edited somewhere else since. These tests pin the clear-on-reverted rule.
void main() {
  Future<NexPreferences> preferences() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await NexPreferences.load();
    addTearDown(preferences.dispose);
    // `NexPreferences.load` leaves the editor drafts to the profile loader;
    // a unit test has no profile, so give it a real directory to write to.
    // Created synchronously: a widget test runs in a fake-async zone, where a
    // real directory Future never completes.
    final dir = Directory(
      '${Directory.systemTemp.path}/nex-drafts-'
      '${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    preferences.editorDrafts = EditorDrafts(dir.path);
    addTearDown(() => dir.deleteSync(recursive: true));
    return preferences;
  }

  Widget host(Widget child) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  testWidgets('a note reverted to its saved text leaves no draft', (
    tester,
  ) async {
    final prefs = await preferences();
    const key = 'note-reverted';
    await tester.pumpWidget(
      host(
        NoteEditorSheet(initial: 'hello', preferences: prefs, draftKey: key),
      ),
    );
    await tester.pumpAndSettle();

    final editor = tester.widget<NexParagraphEditor>(
      find.byType(NexParagraphEditor),
    );
    editor.controller.text = 'hellox';
    await tester.pump();
    expect(prefs.editorDrafts?.read(key)?['text'], 'hellox');

    editor.controller.text = 'hello';
    await tester.pump();
    expect(prefs.editorDrafts?.read(key), isNull);

    // Unmounting runs the sheet's dispose, which flushes any draft still
    // pending. A cleared key must not be written back by that flush.
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();
    expect(prefs.editorDrafts?.read(key), isNull);
  });

  testWidgets(
    'a stale draft that already matches the note is cleared on open',
    (tester) async {
      final prefs = await preferences();
      const key = 'note-stale';
      prefs.editorDrafts!.write(key, {'text': 'hello'});
      await tester.pumpWidget(
        host(
          NoteEditorSheet(initial: 'hello', preferences: prefs, draftKey: key),
        ),
      );
      await tester.pumpAndSettle();
      expect(prefs.editorDrafts?.read(key), isNull);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();
      expect(prefs.editorDrafts?.read(key), isNull);
    },
  );

  testWidgets(
    'a stale checklist draft that matches the saved list is cleared',
    (tester) async {
      final prefs = await preferences();
      const key = 'checklist-stale';
      prefs.editorDrafts!.write(key, {'text': 'one'});
      await tester.pumpWidget(
        host(
          ChecklistCaptureSheet(
            preferences: prefs,
            initial: const [ChecklistItem(text: 'one', done: false)],
            draftKey: key,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(prefs.editorDrafts?.read(key), isNull);
    },
  );

  testWidgets('a stale snippet draft that matches the saved code is cleared', (
    tester,
  ) async {
    final prefs = await preferences();
    const key = 'snippet-stale';
    prefs.editorDrafts!.write(key, {
      'text': 'a',
      'language': 'text',
      'rawLanguage': null,
    });
    await tester.pumpWidget(
      host(
        NexSnippetEditorSheet(
          initial: const NexCodeSnippet(code: 'a'),
          preferences: prefs,
          draftKey: key,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(prefs.editorDrafts?.read(key), isNull);
  });

  testWidgets('a checklist reverted to its saved items leaves no draft', (
    tester,
  ) async {
    final prefs = await preferences();
    const key = 'checklist-reverted';
    await tester.pumpWidget(
      host(
        ChecklistCaptureSheet(
          preferences: prefs,
          initial: const [ChecklistItem(text: 'one', done: false)],
          draftKey: key,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final field = tester.widget<NexTextField>(find.byType(NexTextField));
    field.controller.text = 'onex';
    await tester.pump();
    expect(prefs.editorDrafts?.read(key)?['text'], 'onex');

    field.controller.text = 'one';
    await tester.pump();
    expect(prefs.editorDrafts?.read(key), isNull);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();
    expect(prefs.editorDrafts?.read(key), isNull);
  });

  testWidgets('a snippet reverted to its saved code leaves no draft', (
    tester,
  ) async {
    final prefs = await preferences();
    const key = 'snippet-reverted';
    await tester.pumpWidget(
      host(
        NexSnippetEditorSheet(
          initial: const NexCodeSnippet(code: 'a'),
          preferences: prefs,
          draftKey: key,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final field = tester.widget<NexTextField>(find.byType(NexTextField));
    field.controller.text = 'ax';
    await tester.pump();
    expect(prefs.editorDrafts?.read(key)?['text'], 'ax');

    field.controller.text = 'a';
    await tester.pump();
    expect(prefs.editorDrafts?.read(key), isNull);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();
    expect(prefs.editorDrafts?.read(key), isNull);
  });
}
