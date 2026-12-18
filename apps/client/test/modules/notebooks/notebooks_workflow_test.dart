import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/notebooks/module.dart';
import 'package:nex_client/modules/notebooks/notebook_book.dart';
import 'package:nex_client/modules/notebooks/notebook_create_sheet.dart';
import 'package:nex_client/modules/notebooks/notebooks_home.dart';
import 'package:nex_client/screens/modules_screen.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, String key) async {
  final target = _key(key);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await settleNotebook(tester);
}

Future<void> _choose(WidgetTester tester, String field, String value) async {
  await _tap(tester, 'notebook-field-$field');
  await tester.tap(find.text(value).last);
  await settleNotebook(tester);
}

Future<void> _pop(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settleNotebook(tester);
}

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  ThemeData? theme,
  double scale = 1,
}) => MaterialApp(
  locale: locale,
  theme: theme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery.withClampedTextScaling(
    minScaleFactor: scale,
    maxScaleFactor: scale,
    child: child!,
  ),
  home: child,
);

void main() {
  for (final locale in [const Locale('en'), const Locale('fa')]) {
    for (final (appearance, theme) in [
      ('Light', nexSoftLightTheme()),
      ('Dark', nexSoftDarkTheme()),
      ('Night', nexOledNightTheme()),
    ]) {
      testWidgets(
        'picker and preview fit narrow ${locale.languageCode} $appearance at large text',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          NotebookCreationSpec? result;
          final fa = locale.languageCode == 'fa';
          await tester.pumpWidget(
            _host(
              Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () async {
                      result = await showCreateNotebookSheet(
                        context,
                        catalog: nexNotebookCatalog,
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
              locale: locale,
              theme: theme,
              scale: 1.6,
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final search = _key('notebook-template-search');
          tester.view.viewInsets = const FakeViewPadding(bottom: 285);
          await tester.enterText(
            search,
            fa ? 'كد رنگ برند' : 'shade code brand',
          );
          await tester.pumpAndSettle();
          final hair = _key('pick-template-beauty_services-hair_color');
          await tester.ensureVisible(hair);
          await tester.pumpAndSettle();
          expect(hair.hitTestable(), findsOneWidget);
          await tester.tap(hair);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();

          final name = _key('notebook-create-name');
          final editor = find.descendant(
            of: name,
            matching: find.byType(EditableText),
          );
          expect(
            tester.widget<EditableText>(editor).focusNode.hasFocus,
            isFalse,
          );
          await _tap(tester, 'notebook-create-back');
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: search,
                    matching: find.byType(EditableText),
                  ),
                )
                .controller
                .text,
            fa ? 'كد رنگ برند' : 'shade code brand',
          );
          await tester.ensureVisible(hair);
          await tester.pumpAndSettle();
          expect(hair.hitTestable(), findsOneWidget);
          await tester.tap(hair);
          await tester.pumpAndSettle();
          final confirm = _key('notebook-create-confirm');
          expect(confirm.hitTestable(), findsOneWidget);
          await tester.enterText(name, 'Studio 2');
          tester.view.viewInsets = const FakeViewPadding(bottom: 285);
          await tester.pumpAndSettle();
          expect(confirm.hitTestable(), findsOneWidget);
          await tester.tap(confirm);
          await tester.pumpAndSettle();

          expect(result?.templateKey, 'hair_color');
          expect(result?.name, 'Studio 2');
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Modules opens Notebooks and each family can save and reopen a first entry',
    (tester) async {
      tester.view.physicalSize = const Size(440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final harness = await NexTestHarness.create();
      addTearDown(harness.dispose);
      await harness.preferences.setModuleOn('notebooks', true);
      final root = NexModuleStore(harness.services, 'notebooks');
      await tester.pumpWidget(
        _host(
          ModulesScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await _tap(tester, 'module-notebooks-go');
      await _tap(tester, 'module-notebooks-open');

      for (final (family, template, rawField, value) in [
        ('orders_projects', 'order_intake', 'number', 'Order 431'),
        ('beauty_services', 'hair_color', 'formula.0.area', 'Roots only'),
        ('sessions_learning', 'private_tutoring', 'person', 'Student Iris'),
        ('home_care', 'housekeeping', 'area', 'Upstairs landing'),
        (
          'personal_journals',
          'gratitude',
          'first',
          'Quiet morning by the window',
        ),
        ('my_library', 'books', 'title', 'A book for winter'),
      ]) {
        final entry = nexNotebookCatalog.entryFor(family, template)!;
        final name = '${entry.template.en} sample';
        await _tap(tester, 'notebooks-create-fab');
        await tester.enterText(
          _key('notebook-template-search'),
          entry.template.en,
        );
        await settleNotebook(tester);
        await _tap(tester, 'pick-template-$family-$template');
        await tester.enterText(_key('notebook-create-name'), name);
        await _tap(tester, 'notebook-create-confirm');

        await _tap(
          tester,
          family == 'personal_journals' ? 'journals-new-entry' : 'notebook-new',
        );
        final heading = _key('notebook-record-head');
        expect(
          find.descendant(of: heading, matching: find.text(name)),
          findsOneWidget,
        );
        if (template == 'hair_color') {
          await _tap(tester, 'notebook-add-formula');
        }
        await enterNotebook(tester, rawField, value);
        final day = notebookDateText(DateTime.now());
        switch (template) {
          case 'order_intake':
            await _choose(tester, 'status', 'In progress');
            await _tap(tester, 'notebook-details');
            await enterNotebook(tester, 'person', 'Customer Jo');
            await enterNotebook(tester, 'depositRial', '10000');
            await enterNotebook(tester, 'delivery', day);
          case 'hair_color':
            await enterNotebook(tester, 'person', 'Client Noor');
            await enterNotebook(tester, 'formula.0.brandCode', 'Shade 7B');
          case 'private_tutoring':
            await _tap(tester, 'notebook-add-homeworkItems');
            await enterNotebook(
              tester,
              'homeworkItems.0.item',
              'Practice fractions',
            );
            await _choose(tester, 'status', 'Held');
            await _tap(tester, 'notebook-details');
            await _choose(tester, 'attendance', 'Present');
            await enterNotebook(tester, 'programSessions', '5');
          case 'housekeeping':
            await _tap(tester, 'notebook-add-tasks');
            await enterNotebook(tester, 'tasks.0.task', 'Check wall paint');
            final check = find.descendant(
              of: _key('notebook-field-tasks'),
              matching: find.byType(FilterChip),
            );
            await tester.ensureVisible(check);
            await tester.pumpAndSettle();
            expect(check.hitTestable(), findsOneWidget);
            await tester.tap(check);
          case 'books':
            await _choose(tester, 'state', 'Reading');
            await _tap(tester, 'notebook-add-quotes');
            await enterNotebook(tester, 'quotes.0.page', '68');
            await enterNotebook(
              tester,
              'quotes.0.quote',
              'Watch the late winter light',
            );
            await _tap(tester, 'notebook-details');
            await enterNotebook(tester, 'pages', '200');
            await enterNotebook(tester, 'currentPage', '70');
            await enterNotebook(tester, 'person', 'Reader Ava');
        }
        FocusManager.instance.primaryFocus?.unfocus();
        await _tap(tester, 'notebook-save');

        final books = await tester.runAsync(() => listNotebookBooks(root));
        final book = books!.singleWhere((book) => book.name == name);
        final store = NotebookBookStore(
          root,
          bookId: book.id,
          familyId: family,
        );
        final pages = await tester.runAsync(() => store.list('page'));
        expect(pages, hasLength(1), reason: '$template should save one entry');
        final page = pages!.single;
        expect(page.body['template'], template);
        switch (template) {
          case 'order_intake':
            expect(notebookText(page.body['person']), 'Customer Jo');
            expect(page.body['depositRial'], 10000);
            expect(page.body['status'], 'working');
            expect(notebookDay(page.body['delivery']), notebookDay(day));
          case 'hair_color':
            expect(notebookText(page.body['person']), 'Client Noor');
            expect(
              notebookRows(page.body['formula']).single['brandCode'],
              'Shade 7B',
            );
          case 'private_tutoring':
            expect(page.body['attendance'], 'present');
            expect(notebookCourseProgress(page.body, 1)?.remaining, 4);
            expect(
              notebookRows(page.body['homeworkItems']).single['item'],
              'Practice fractions',
            );
          case 'housekeeping':
            expect(notebookRows(page.body['tasks']).single['done'], ['done']);
          case 'gratitude':
            expect(notebookDay(page.body['date']), notebookDay(day));
            expect(page.body['first'], value);
          case 'books':
            expect(page.body['currentPage'], 70);
            expect(notebookText(page.body['person']), 'Reader Ava');
            expect(notebookRows(page.body['quotes']).single['page'], 68);
            expect(
              notebookRows(page.body['quotes']).single['quote'],
              'Watch the late winter light',
            );
        }

        final row = _key('notebook-page-${page.id}');
        await tester.scrollUntilVisible(
          row,
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await _tap(tester, 'notebook-page-${page.id}');
        expect(
          find.descendant(of: heading, matching: find.text(name)),
          findsOneWidget,
        );
        expect(
          tester
              .widget<NexTextField>(_key('notebook-field-$rawField'))
              .controller
              .text,
          value,
        );
        await _pop(tester);
        await _pop(tester);
        if (family == 'my_library' || family == 'personal_journals') {
          await _pop(tester);
        }
        expect(find.byType(NotebooksHome), findsOneWidget);
        if (template == 'order_intake') {
          final dueKey = 'today-desk-item-${book.id}-${page.id}.delivery';
          expect(
            find.descendant(of: _key(dueKey), matching: find.text(name)),
            findsOneWidget,
          );
          await _tap(tester, dueKey);
          expect(
            find.descendant(of: heading, matching: find.text(name)),
            findsOneWidget,
          );
          expect(find.text(value), findsWidgets);
          await _pop(tester);
          await _pop(tester);
        }
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pinning a shelf row preserves a surviving row in the first updated frame',
    (tester) async {
      tester.view.physicalSize = const Size(360, 660);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final harness = await NexTestHarness.create();
      addTearDown(harness.dispose);
      final root = NexModuleStore(harness.services, 'notebooks');
      for (var i = 0; i < 14; i++) {
        await createNotebookBook(
          root,
          catalog: nexNotebookCatalog,
          familyId: 'orders_projects',
          templateKey: 'order_intake',
          name: 'Order notebook ${i + 1}',
        );
      }
      final books = await listNotebookBooks(root);
      const module = NotebooksModule(catalog: nexNotebookCatalog);
      await tester.pumpWidget(_host(module.screen(root)));
      await settleNotebook(tester);

      final anchor = _key('notebook-book-${books[6].id}');
      final viewport = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      await viewport.ensureVisible(tester.renderObject(anchor), alignment: 0.5);
      await tester.pump();
      final before = tester.getTopLeft(anchor).dy;
      await tester.runAsync(
        () => setNotebookBookPinned(root, books.last, true),
      );
      final moved = _key('notebook-book-${books.last.id}');
      final priorFirst = _key('notebook-book-${books.first.id}');
      for (
        var i = 0;
        i < 20 &&
            tester.getTopLeft(moved).dy > tester.getTopLeft(priorFirst).dy;
        i++
      ) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      expect(
        tester.getTopLeft(moved).dy,
        lessThan(tester.getTopLeft(priorFirst).dy),
      );
      expect(tester.getTopLeft(anchor).dy, closeTo(before, 0.5));
    },
  );
}
