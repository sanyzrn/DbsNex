import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/ai_chat_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart'
    show FolderAction, FolderChange, HomeFolder;

import 'support/nex_harness.dart';
import 'support/text_input.dart';

http.Response _reply(String content) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'choices': [
        {
          'message': {'content': content},
        },
      ],
    }),
  ),
  200,
  headers: const {'content-type': 'application/json'},
);

String _localIso(DateTime dt) {
  final l = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)}T${two(l.hour)}:${two(l.minute)}';
}

String _nex(List<Map<String, Object?>> actions) =>
    actions.map((a) => '```nex\n${jsonEncode(a)}\n```').join('\n');

void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create();
    await harness.preferences.setAiEnabled(true);
    await harness.preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test-key'),
    );
    addTearDown(() => harness.dispose());
  });

  Future<void> openSheet(
    WidgetTester tester, {
    required List<Map<String, Object?>> actions,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AiChatSheet(
            key: UniqueKey(),
            preferences: harness.preferences,
            services: harness.services,
            history: harness.preferences.chatHistory,
            client: MockClient((_) async => _reply(_nex(actions))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> askAndApply(WidgetTester tester) async {
    final field = find.descendant(
      of: find.byType(AiChatSheet),
      matching: nexInputs(),
    );
    await enterNexText(tester, field, 'do it');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
  }

  Future<void> tapUndo(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pumpAndSettle();
  }

  Future<void> runAndExpectStaleRefusal(
    WidgetTester tester, {
    required List<Map<String, Object?>> actions,
    required Future<void> Function() mutateAfter,
  }) async {
    await openSheet(tester, actions: actions);
    await askAndApply(tester);
    await mutateAfter();
    await tapUndo(tester);
    expect(find.text('That action could not be undone.'), findsOneWidget);
  }

  group(
    'stale Undo refuses to overwrite newer edits or delete changed data',
    () {
      testWidgets('text edit and append preserve user edit', (tester) async {
        final note = (await harness.services.captureText('orig'))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'edit', 'id': note.id, 'text': 'ai body'},
            {'action': 'append', 'id': note.id, 'text': 'ai line'},
          ],
          mutateAfter: () =>
              harness.services.updateNote(note.id, 'user newer text'),
        );
        expect(
          (await harness.services.getById(note.id))!.content,
          'user newer text',
        );
      });

      testWidgets('checklist check preserves manual checklist edit', (
        tester,
      ) async {
        final note = (await harness.services.captureChecklist([
          const ChecklistItem(text: 'milk', done: false),
          const ChecklistItem(text: 'bread', done: false),
        ]))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'check', 'id': note.id, 'index': 0, 'done': true},
          ],
          mutateAfter: () => harness.services.toggleChecklistItem(note.id, 1),
        );
        final items = (await harness.services.getById(note.id))!.checklistItems;
        expect(items[0].done, isTrue);
        expect(items[1].done, isTrue);
      });

      testWidgets('link caption clears back to null and rejects stale Undo', (
        tester,
      ) async {
        final link = (await harness.services.captureLink(
          'https://example.com',
        ))!;
        expect(link.caption, isNull);

        // Valid Undo from null caption clears back to null (regression for
        // replaceCaption returning false on empty string).
        await openSheet(
          tester,
          actions: [
            {'action': 'caption', 'id': link.id, 'text': 'first cap'},
          ],
        );
        await askAndApply(tester);
        expect((await harness.services.getById(link.id))!.caption, 'first cap');
        await tapUndo(tester);
        expect(find.text('Undone.'), findsOneWidget);
        expect((await harness.services.getById(link.id))!.caption, isNull);

        // Stale Undo preserves newer caption.
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'caption', 'id': link.id, 'text': 'ai cap'},
          ],
          mutateAfter: () => harness.services.setCaption(link.id, 'user cap'),
        );
        expect((await harness.services.getById(link.id))!.caption, 'user cap');
      });

      testWidgets('create refuses to delete a manually edited note', (
        tester,
      ) async {
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'create', 'text': 'fresh draft'},
          ],
          mutateAfter: () async {
            final created = (await harness.services.timeline()).single;
            await harness.services.updateNote(created.id, 'user kept writing');
          },
        );
        final live = await harness.services.timeline();
        expect(live, hasLength(1));
        expect(live.single.content, 'user kept writing');
      });

      testWidgets(
        'to_checklist refuses to delete edited checklist or resurrect '
        'source',
        (tester) async {
          final src = (await harness.services.captureText('one\ntwo'))!;
          await runAndExpectStaleRefusal(
            tester,
            actions: [
              {'action': 'to_checklist', 'id': src.id},
            ],
            mutateAfter: () async {
              final list = (await harness.services.timeline())
                  .where((n) => n.type == NoteType.checklist)
                  .single;
              await harness.services.toggleChecklistItem(list.id, 0);
            },
          );
          expect(await harness.services.getById(src.id), isNull);
          final list = (await harness.services.timeline())
              .where((n) => n.type == NoteType.checklist)
              .single;
          expect(list.checklistItems.first.done, isTrue);
        },
      );

      testWidgets('merge refuses when merged note is edited', (tester) async {
        final a = (await harness.services.captureText('part A'))!;
        final b = (await harness.services.captureText('part B'))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {
              'action': 'merge',
              'ids': [a.id, b.id],
            },
          ],
          mutateAfter: () async {
            final merged = (await harness.services.timeline()).single;
            await harness.services.updateNote(merged.id, 'merged + user edit');
          },
        );
        expect(await harness.services.getById(a.id), isNull);
        expect(await harness.services.getById(b.id), isNull);
        expect(
          (await harness.services.timeline()).single.content,
          'merged + user edit',
        );
      });

      testWidgets('merge refuses when a source note was purged from Trash', (
        tester,
      ) async {
        final a = (await harness.services.captureText('alpha'))!;
        final b = (await harness.services.captureText('beta'))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {
              'action': 'merge',
              'ids': [a.id, b.id],
            },
          ],
          mutateAfter: () async {
            await harness.services.purgeNote(a.id);
          },
        );
        final live = await harness.services.timeline();
        expect(live, hasLength(1));
        expect(live.single.content, contains('alpha'));
      });

      testWidgets('restore refuses to re-delete an edited note', (
        tester,
      ) async {
        final note = (await harness.services.captureText('trashed text'))!;
        await harness.services.deleteNote(note.id);
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'restore', 'id': note.id},
          ],
          mutateAfter: () =>
              harness.services.updateNote(note.id, 'edited after restore'),
        );
        expect(
          (await harness.services.getById(note.id))!.content,
          'edited after restore',
        );
      });

      testWidgets('title, emoji, remind, pin, archive, unarchive, tag, delete, '
          'and schedule refuse stale Undo', (tester) async {
        final now = DateTime.now();
        final t1 = _localIso(now.add(const Duration(days: 2)));
        final t2 = now.add(const Duration(days: 5)).toUtc();

        // title
        final nTitle = (await harness.services.captureText('title body'))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'title', 'id': nTitle.id, 'text': 'AI Title'},
          ],
          mutateAfter: () => harness.services.setTitle(nTitle.id, 'User Title'),
        );
        expect(
          (await harness.services.getById(nTitle.id))!.title,
          'User Title',
        );

        // emoji
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'emoji', 'id': nTitle.id, 'emoji': '⭐'},
          ],
          mutateAfter: () => harness.services.setNoteEmoji(nTitle.id, '🔥'),
        );
        expect((await harness.services.getById(nTitle.id))!.emoji, '🔥');

        // remind
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'remind', 'id': nTitle.id, 'at': t1, 'repeat': 'once'},
          ],
          mutateAfter: () => harness.services.setDueAt(
            nTitle.id,
            t2,
            repeat: NoteRepeat.daily,
          ),
        );
        expect(
          (await harness.services.getById(nTitle.id))!.dueRepeat,
          NoteRepeat.daily,
        );

        // pin
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'pin', 'id': nTitle.id, 'pinned': true},
          ],
          mutateAfter: () => harness.services.unpinNote(nTitle.id),
        );
        expect((await harness.services.getById(nTitle.id))!.pinnedAt, isNull);

        // archive
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'archive', 'id': nTitle.id, 'until': t1},
          ],
          mutateAfter: () => harness.services.setAside(nTitle.id, until: t2),
        );
        expect(
          (await harness.services.getById(nTitle.id))!.isSetAside(),
          isTrue,
        );

        // unarchive
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'unarchive', 'id': nTitle.id},
          ],
          mutateAfter: () =>
              harness.services.updateNote(nTitle.id, 'edited after unarchive'),
        );
        expect(
          (await harness.services.getById(nTitle.id))!.isSetAside(),
          isFalse,
        );

        // tag
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {
              'action': 'tag',
              'id': nTitle.id,
              'add': ['ai'],
            },
          ],
          mutateAfter: () async {
            final tag = (await harness.services.listTags())
                .where((t) => t.name == 'ai')
                .single;
            await harness.services.renameTag(tag.id, 'renamed');
          },
        );
        expect(
          (await harness.services.getById(nTitle.id))!.tags.map((t) => t.name),
          contains('renamed'),
        );

        // delete
        final nDel = (await harness.services.captureText('del note'))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'delete', 'id': nDel.id},
          ],
          mutateAfter: () async {
            await harness.services.undelete(nDel.id);
            await harness.services.updateNote(nDel.id, 'back with edits');
          },
        );
        expect(
          (await harness.services.getById(nDel.id))!.content,
          'back with edits',
        );

        // schedule
        final nSched = (await harness.services.captureText('sched note'))!;
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'schedule', 'id': nSched.id, 'at': t1},
          ],
          mutateAfter: () => harness.services.rescheduleNote(nSched.id, t2),
        );
        final waiting = (await harness.services.scheduledNotes())
            .where((s) => s.id == nSched.id)
            .single;
        expect(waiting.releaseAt.toUtc().isAtSameMomentAs(t2), isTrue);
        await harness.services.discardScheduled(nSched.id);
      });

      testWidgets('folder, thread, tag, commitment, and setting refuse stale '
          'Undo', (tester) async {
        final n1 = (await harness.services.captureText('lib 1'))!;
        final n2 = (await harness.services.captureText('lib 2'))!;
        await harness.services.worker.changeFolder(
          FolderChange(
            FolderAction.create,
            HomeFolder(newUuidV7(), 'StartFolder'),
            selection: {n1.id: null},
          ),
        );

        // rename_folder
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {
              'action': 'rename_folder',
              'folder': 'StartFolder',
              'name': 'Renamed',
            },
          ],
          mutateAfter: () async {
            final f =
                (await harness.services.worker.folderIndex()).folders.single;
            await harness.services.worker.changeFolder(
              FolderChange(FolderAction.update, f.edit(name: 'UserFolder')),
            );
          },
        );
        expect(
          (await harness.services.worker.folderIndex()).folders.single.name,
          'UserFolder',
        );

        // pin_folder
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'pin_folder', 'folder': 'UserFolder', 'pinned': true},
          ],
          mutateAfter: () async {
            final f =
                (await harness.services.worker.folderIndex()).folders.single;
            await harness.services.worker.changeFolder(
              FolderChange(FolderAction.update, f.edit(pinned: false)),
            );
          },
        );
        expect(
          (await harness.services.worker.folderIndex()).folders.single.pinned,
          isFalse,
        );

        // newly created thread with extra note added externally
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {
              'action': 'thread',
              'ids': [n1.id],
              'name': 'NewThread',
            },
          ],
          mutateAfter: () async {
            final th = (await harness.services.threads()).single;
            await harness.services.addToThread(th.id, n2.id);
          },
        );
        expect(await harness.services.threads(), hasLength(1));

        // rename_tag & tag_color
        await harness.services.addTag(noteId: n1.id, name: 'origtag');
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'rename_tag', 'tag': 'origtag', 'name': 'aitag'},
          ],
          mutateAfter: () async {
            final tag = (await harness.services.listTags())
                .where((t) => t.name == 'aitag')
                .single;
            await harness.services.renameTag(tag.id, 'usertag');
          },
        );
        expect(
          (await harness.services.listTags()).map((t) => t.name),
          contains('usertag'),
        );

        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'tag_color', 'tag': 'usertag', 'color': '#1D4ED8'},
          ],
          mutateAfter: () async {
            final tag = (await harness.services.listTags())
                .where((t) => t.name == 'usertag')
                .single;
            await harness.services.setTagColor(tagId: tag.id, color: '#2E7D32');
          },
        );
        expect(
          (await harness.services.listTags())
              .where((t) => t.name == 'usertag')
              .single
              .color,
          '#2E7D32',
        );

        // newly created commitment paused externally
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {
              'action': 'commitment',
              'name': 'Water',
              'every': 1,
              'unit': 'days',
            },
          ],
          mutateAfter: () async {
            final c = (await harness.services.commitments()).single;
            await harness.services.saveCommitment(
              c.copyWith(paused: true, updatedAt: DateTime.now()),
            );
          },
        );
        expect(await harness.services.commitments(), hasLength(1));
        expect((await harness.services.commitments()).single.paused, isTrue);

        // setting changed externally
        await runAndExpectStaleRefusal(
          tester,
          actions: [
            {'action': 'setting', 'key': 'theme', 'value': 'dark'},
          ],
          mutateAfter: () =>
              harness.preferences.setAppearanceMode(NexAppearanceMode.night),
        );
        expect(harness.preferences.appearanceMode, NexAppearanceMode.night);
      });

      testWidgets('partial stale Undo reverts untouched note and preserves '
          'edited note', (tester) async {
        final n1 = (await harness.services.captureText('first'))!;
        final n2 = (await harness.services.captureText('second'))!;
        await openSheet(
          tester,
          actions: [
            {'action': 'edit', 'id': n1.id, 'text': 'first ai'},
            {'action': 'edit', 'id': n2.id, 'text': 'second ai'},
          ],
        );
        await askAndApply(tester);
        await harness.services.updateNote(n2.id, 'second user edit');
        await tapUndo(tester);
        expect(
          find.text('1 of 2 changes were undone. Some items changed since.'),
          findsOneWidget,
        );
        expect((await harness.services.getById(n1.id))!.content, 'first');
        expect(
          (await harness.services.getById(n2.id))!.content,
          'second user edit',
        );
      });
    },
  );

  group('chained reverse-order LIFO Undo succeeds cleanly', () {
    testWidgets('multi-step single-note chain reverts all 8 actions', (
      tester,
    ) async {
      final note = (await harness.services.captureText('start'))!;
      final due = _localIso(DateTime.now().add(const Duration(days: 3)));
      await openSheet(
        tester,
        actions: [
          {'action': 'edit', 'id': note.id, 'text': 'step1'},
          {'action': 'append', 'id': note.id, 'text': 'step2'},
          {'action': 'append', 'id': note.id, 'text': 'step3'},
          {'action': 'title', 'id': note.id, 'text': 'Plan'},
          {'action': 'emoji', 'id': note.id, 'emoji': '🚀'},
          {
            'action': 'tag',
            'id': note.id,
            'add': ['alpha'],
          },
          {'action': 'remind', 'id': note.id, 'at': due, 'repeat': 'once'},
          {'action': 'pin', 'id': note.id, 'pinned': true},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      final reverted = (await harness.services.getById(note.id))!;
      expect(reverted.content, 'start');
      expect(reverted.title, isNull);
      expect(reverted.emoji, isNull);
      expect(reverted.tags, isEmpty);
      expect(reverted.dueAt, isNull);
      expect(reverted.pinnedAt, isNull);
    });

    testWidgets(
      'chained checklist edit, check, append, check reverts cleanly',
      (tester) async {
        final list = (await harness.services.captureChecklist([
          const ChecklistItem(text: 'a', done: false),
        ]))!;
        await openSheet(
          tester,
          actions: [
            {'action': 'edit', 'id': list.id, 'text': '- [ ] x\n- [ ] y'},
            {'action': 'check', 'id': list.id, 'index': 0, 'done': true},
            {'action': 'append', 'id': list.id, 'text': 'z'},
            {'action': 'check', 'id': list.id, 'index': 2, 'done': true},
          ],
        );
        await askAndApply(tester);
        await tapUndo(tester);
        expect(find.text('Undone.'), findsOneWidget);
        final items = (await harness.services.getById(list.id))!.checklistItems;
        expect(items, hasLength(1));
        expect(items.single.text, 'a');
        expect(items.single.done, isFalse);
      },
    );

    testWidgets('chained link edit, append, caption reverts to null', (
      tester,
    ) async {
      final link = (await harness.services.captureLink('https://example.org'))!;
      await openSheet(
        tester,
        actions: [
          {'action': 'edit', 'id': link.id, 'text': 'cap1'},
          {'action': 'append', 'id': link.id, 'text': 'cap2'},
          {'action': 'caption', 'id': link.id, 'text': 'cap3'},
        ],
      );
      await askAndApply(tester);
      expect((await harness.services.getById(link.id))!.caption, 'cap3');
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect((await harness.services.getById(link.id))!.caption, isNull);
    });

    testWidgets('chained lifecycle batches unwind cleanly', (tester) async {
      final t1 = _localIso(DateTime.now().add(const Duration(days: 2)));
      final t2 = _localIso(DateTime.now().add(const Duration(days: 4)));

      // unarchive -> edit -> pin
      final archived = (await harness.services.captureText('archived body'))!;
      await harness.services.setAside(archived.id);
      await openSheet(
        tester,
        actions: [
          {'action': 'unarchive', 'id': archived.id},
          {'action': 'edit', 'id': archived.id, 'text': 'updated'},
          {'action': 'pin', 'id': archived.id, 'pinned': true},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      final archAfter = (await harness.services.getById(archived.id))!;
      expect(archAfter.pinnedAt, isNull);
      expect(archAfter.content, 'archived body');
      expect(archAfter.isSetAside(), isTrue);

      // restore -> edit -> tag
      final deleted = (await harness.services.captureText('deleted body'))!;
      await harness.services.deleteNote(deleted.id);
      await openSheet(
        tester,
        actions: [
          {'action': 'restore', 'id': deleted.id},
          {'action': 'edit', 'id': deleted.id, 'text': 'restored edit'},
          {
            'action': 'tag',
            'id': deleted.id,
            'add': ['tmp'],
          },
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect(await harness.services.getById(deleted.id), isNull);
      final trashed = (await harness.services.deletedNotes())
          .where((n) => n.id == deleted.id)
          .single;
      expect(trashed.content, 'deleted body');

      // edit -> archive
      final nArch = (await harness.services.captureText('live arch'))!;
      await openSheet(
        tester,
        actions: [
          {'action': 'edit', 'id': nArch.id, 'text': 'edited before arch'},
          {'action': 'archive', 'id': nArch.id},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect((await harness.services.getById(nArch.id))!.isSetAside(), isFalse);
      expect((await harness.services.getById(nArch.id))!.content, 'live arch');

      // edit -> delete
      final nDel = (await harness.services.captureText('live del'))!;
      await openSheet(
        tester,
        actions: [
          {'action': 'edit', 'id': nDel.id, 'text': 'edited before del'},
          {'action': 'delete', 'id': nDel.id},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect((await harness.services.getById(nDel.id))!.content, 'live del');

      // title -> tag -> to_checklist
      final nList = (await harness.services.captureText('item1\nitem2'))!;
      await openSheet(
        tester,
        actions: [
          {'action': 'title', 'id': nList.id, 'text': 'ListTitle'},
          {
            'action': 'tag',
            'id': nList.id,
            'add': ['listtag'],
          },
          {'action': 'to_checklist', 'id': nList.id},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      final listBack = (await harness.services.getById(nList.id))!;
      expect(listBack.type, NoteType.text);
      expect(listBack.title, isNull);
      expect(listBack.tags, isEmpty);

      // edit(n1) -> merge([n1, n2])
      final m1 = (await harness.services.captureText('merge 1'))!;
      final m2 = (await harness.services.captureText('merge 2'))!;
      await openSheet(
        tester,
        actions: [
          {'action': 'edit', 'id': m1.id, 'text': 'merge 1 edited'},
          {
            'action': 'merge',
            'ids': [m1.id, m2.id],
          },
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect((await harness.services.getById(m1.id))!.content, 'merge 1');
      expect((await harness.services.getById(m2.id))!.content, 'merge 2');

      // edit -> schedule(t1) -> schedule(t2)
      final s1 = (await harness.services.captureText('sched orig'))!;
      await openSheet(
        tester,
        actions: [
          {'action': 'edit', 'id': s1.id, 'text': 'sched edited'},
          {'action': 'schedule', 'id': s1.id, 'at': t1},
          {'action': 'schedule', 'id': s1.id, 'at': t2},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect(await harness.services.scheduledNotes(), isEmpty);
      expect((await harness.services.getById(s1.id))!.content, 'sched orig');
    });

    testWidgets('chained folder, thread, tag, commitment, and setting undo '
        'cleanly', (tester) async {
      final n1 = (await harness.services.captureText('chain 1'))!;
      final n2 = (await harness.services.captureText('chain 2'))!;
      final snooze = _localIso(DateTime.now().add(const Duration(days: 5)));

      // folder(A) -> folder(B) -> rename_folder(B, B2) -> pin_folder(B2)
      await openSheet(
        tester,
        actions: [
          {'action': 'folder', 'id': n1.id, 'folder': 'A'},
          {'action': 'folder', 'id': n1.id, 'folder': 'B'},
          {'action': 'rename_folder', 'folder': 'B', 'name': 'B2'},
          {'action': 'pin_folder', 'folder': 'B2', 'pinned': true},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      final index = await harness.services.worker.folderIndex();
      expect(index.owner[n1.id], isNull);
      expect(index.folders, isEmpty);

      // thread(n1, Trip) -> thread(n2, Trip) -> thread_rename(Trip, Rome)
      await openSheet(
        tester,
        actions: [
          {
            'action': 'thread',
            'ids': [n1.id],
            'name': 'Trip',
          },
          {
            'action': 'thread',
            'ids': [n2.id],
            'name': 'Trip',
          },
          {'action': 'thread_rename', 'thread': 'Trip', 'name': 'Rome'},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect(await harness.services.threads(), isEmpty);

      // rename_tag(old, mid) -> tag_color(mid, #1D4ED8)
      await harness.services.addTag(noteId: n1.id, name: 'old');
      final origColor = (await harness.services.listTags())
          .where((t) => t.name == 'old')
          .single
          .color;
      await openSheet(
        tester,
        actions: [
          {'action': 'rename_tag', 'tag': 'old', 'name': 'mid'},
          {'action': 'tag_color', 'tag': 'mid', 'color': '#1D4ED8'},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      final allTags = await harness.services.listTags();
      final tag = allTags.where((t) => t.name == 'old').single;
      expect(tag.color, origColor);
      expect(allTags.where((t) => t.name == 'mid'), isEmpty);

      // commitment(create Rent) -> snooze -> pause
      await openSheet(
        tester,
        actions: [
          {
            'action': 'commitment',
            'name': 'Rent',
            'every': 1,
            'unit': 'months',
          },
          {'action': 'commitment_snooze', 'name': 'Rent', 'at': snooze},
          {'action': 'commitment_pause', 'name': 'Rent', 'paused': true},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect(await harness.services.commitments(), isEmpty);

      // setting(theme, dark) -> setting(theme, night)
      await harness.preferences.setAppearanceMode(NexAppearanceMode.light);
      await openSheet(
        tester,
        actions: [
          {'action': 'setting', 'key': 'theme', 'value': 'dark'},
          {'action': 'setting', 'key': 'theme', 'value': 'night'},
        ],
      );
      await askAndApply(tester);
      await tapUndo(tester);
      expect(find.text('Undone.'), findsOneWidget);
      expect(harness.preferences.appearanceMode, NexAppearanceMode.light);
    });
  });
}
