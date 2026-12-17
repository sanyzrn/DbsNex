import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/keyboard_dismisser.dart';
import 'package:nex_client/widgets/search_field_header.dart';
import 'package:nex_ui/nex_ui.dart';

/// The search field sits inside a pill that is already a bordered surface, so
/// the only correct decoration for the field itself is none at all.
///
/// These read the decoration off the [InputDecorator] rather than off the
/// [TextField], because that is the one the theme's defaults have already been
/// merged into — and the merge is the whole bug. `border: InputBorder.none`
/// was passed and a frame was drawn anyway: `border` is only the fallback for
/// `enabledBorder` and `focusedBorder`, and this theme supplies both, so the
/// inner box showed at rest *and* under the caret, in two different colours.
void main() {
  Future<InputDecoration> effective(
    WidgetTester tester, {
    required ThemeData theme,
    required bool searching,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                delegate: SearchFieldHeader(
                  controller: TextEditingController(),
                  focusNode: FocusNode(),
                  searching: searching,
                  onTap: () {},
                  onChanged: (_) {},
                  onClear: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return tester
        .widget<InputDecorator>(find.byType(InputDecorator))
        .decoration;
  }

  for (final (name, theme) in <(String, ThemeData)>[
    ('light', nexLightTheme()),
    ('dark', nexDarkTheme()),
  ]) {
    // Both, because the two frames were different theme entries in different
    // colours — fixing one would have left the other showing.
    for (final searching in [false, true]) {
      final state = searching ? 'ready to type' : 'at rest';
      testWidgets('the search field draws no box of its own, $state ($name)', (
        tester,
      ) async {
        final decoration = await effective(
          tester,
          theme: theme,
          searching: searching,
        );
        expect(decoration.border, InputBorder.none);
        expect(decoration.enabledBorder, InputBorder.none);
        expect(decoration.focusedBorder, InputBorder.none);
        expect(decoration.disabledBorder, InputBorder.none);
        expect(decoration.errorBorder, InputBorder.none);
        expect(decoration.focusedErrorBorder, InputBorder.none);
        // The pill is the surface; a fill here would be a second one.
        expect(decoration.filled, isFalse);
      });
    }
  }

  testWidgets('focused halo fades inside the scrolling clip', (tester) async {
    await effective(tester, theme: nexLightTheme(), searching: true);
    await tester.pumpAndSettle();
    final halo = find.byKey(const ValueKey('search-focus-halo'));
    final decoration =
        tester.widget<DecoratedBox>(halo).decoration as BoxDecoration;
    final shadow = decoration.boxShadow!.single;
    expect(shadow.color.a, greaterThan(0));
    final bounds = tester.getRect(halo);
    final clip = tester.getRect(
      find.ancestor(of: halo, matching: find.byType(ClipRect)).first,
    );
    // Three sigma leaves virtually no blue at the clip edge. The old 4/8px
    // vertical gutters cut through a 16px blur, creating a rectangular band.
    final fade = shadow.blurSigma * 3 + shadow.spreadRadius;
    expect(bounds.top - clip.top, greaterThanOrEqualTo(fade));
    expect(clip.bottom - bounds.bottom, greaterThanOrEqualTo(fade));
    expect(bounds.left - clip.left, greaterThanOrEqualTo(fade));
    expect(clip.right - bounds.right, greaterThanOrEqualTo(fade));
  });

  testWidgets('the header lays no band of colour across the background', (
    tester,
  ) async {
    // The tag row below is pinned and does need a backing; this header is not
    // and does not. Painted anyway it was an opaque strip drawn straight
    // across whatever background the reader had chosen.
    final theme = nexDarkTheme();
    await effective(tester, theme: theme, searching: false);
    // Scoped to this header's own subtree, so a ColoredBox belonging to the
    // scaffold or the viewport cannot fail it for the wrong reason.
    final bands = tester
        .widgetList<ColoredBox>(
          find.descendant(
            of: find.byWidgetPredicate(
              (widget) =>
                  widget is TapRegion && widget.groupId == nexSearchTapGroup,
            ),
            matching: find.byType(ColoredBox),
          ),
        )
        .where((box) => box.color == theme.colorScheme.surface);
    expect(bands, isEmpty);
  });

  testWidgets('and the theme it sits in really does frame a plain field', (
    tester,
  ) async {
    // Guards the test above from passing for the wrong reason. If the theme
    // ever stops bordering fields, these assertions stop meaning anything and
    // should be removed along with the overrides they justify.
    final theme = nexLightTheme();
    expect(theme.inputDecorationTheme.enabledBorder, isNotNull);
    expect(theme.inputDecorationTheme.focusedBorder, isNotNull);
    expect(theme.inputDecorationTheme.filled, isTrue);
  });

  testWidgets('the search pill uses the shared glass material', (tester) async {
    await effective(
      tester,
      theme: nexLightTheme(liquidGlass: true),
      searching: false,
    );
    expect(find.byType(BackdropFilter), findsNothing);
    final surface = tester.widget<Material>(
      find
          .ancestor(of: find.byType(TextField), matching: find.byType(Material))
          .first,
    );
    expect(surface.color, Colors.transparent);
    // An opacity layer changes destination-dependent glass blending while the
    // field scrolls into view, producing the reported one-second colour shift.
    expect(
      find.ancestor(
        of: find.byType(NexGlassSurface),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });

  testWidgets('the icon and empty side of the pill open search', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(liquidGlass: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                delegate: SearchFieldHeader(
                  controller: TextEditingController(),
                  focusNode: FocusNode(),
                  searching: false,
                  onTap: () => taps++,
                  onChanged: (_) {},
                  onClear: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.search));
    expect(taps, 1);
  });

  testWidgets('arrows and shift select visually in a Persian search query', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'سلام دنیا');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: NexSearchPill(
                controller: controller,
                focusNode: focus,
                searching: true,
                onTap: focus.requestFocus,
                onChanged: (_) {},
                onClear: controller.clear,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    controller.selection = const TextSelection.collapsed(offset: 2);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(controller.selection, const TextSelection.collapsed(offset: 1));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(controller.selection.baseOffset, 1);
    expect(controller.selection.extentOffset, 2);
    expect(focus.hasFocus, isTrue);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText))
          .magnifierConfiguration,
      TextMagnifier.adaptiveMagnifierConfiguration,
    );
  });

  testWidgets('one tap on the hint focuses the search field', (tester) async {
    final focus = FocusNode();
    final controller = TextEditingController();
    addTearDown(focus.dispose);
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(liquidGlass: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                delegate: SearchFieldHeader(
                  controller: controller,
                  focusNode: focus,
                  searching: false,
                  onTap: () => taps++,
                  onChanged: (_) {},
                  onClear: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final hint = find.text('Search notes…');
    expect(hint, findsOneWidget);
    // InputDecorator paints the hint, while RenderEditable handles the hit.
    await tester.tapAt(tester.getCenter(hint));
    await tester.pump();
    expect(taps, 1);
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('a narrow pill with large text keeps a named search target', (
    tester,
  ) async {
    final focus = FocusNode();
    final controller = TextEditingController();
    addTearDown(focus.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 120,
              child: NexSearchPill(
                controller: controller,
                focusNode: focus,
                searching: false,
                onTap: focus.requestFocus,
                onChanged: (_) {},
                onClear: () {},
              ),
            ),
          ),
        ),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.hintText, isNull);
    expect(find.bySemanticsLabel('Search'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
  });

  for (final (typed, keyboard, leaves) in [
    ('', true, true),
    ('boiler', true, false),
    ('boiler', false, false),
    ('', false, true),
  ]) {
    final state =
        '${typed.isEmpty ? 'nothing typed' : 'words typed'}, '
        'keyboard ${keyboard ? 'up' : 'down'}';
    testWidgets('a touch outside the field '
        '${leaves ? 'leaves' : 'only closes the keyboard'} ($state)', (
      tester,
    ) async {
      if (keyboard) {
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      }
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var cleared = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => NexKeyboardDismisser(child: child!),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverPersistentHeader(
                  delegate: SearchFieldHeader(
                    controller: TextEditingController(text: typed),
                    focusNode: focus,
                    searching: true,
                    onTap: () {},
                    onChanged: (_) {},
                    onClear: () => cleared++,
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: 300, child: Text('empty')),
                ),
              ],
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      await tester.tap(find.text('empty'));
      await tester.pump();
      expect(cleared, leaves ? 1 : 0);
      if (keyboard) expect(focus.hasFocus, isFalse);
    });
  }

  testWidgets('the filter and clear buttons sit on the middle of the field', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                delegate: SearchFieldHeader(
                  extent: 72,
                  controller: TextEditingController(text: 'boiler'),
                  focusNode: FocusNode(),
                  searching: true,
                  onTap: () {},
                  onChanged: (_) {},
                  onClear: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final middle = tester.getCenter(find.byIcon(Icons.search)).dy;
    expect(tester.getCenter(find.byIcon(Icons.close)).dy, closeTo(middle, 1));
    expect(tester.getCenter(find.byIcon(Icons.tune)).dy, closeTo(middle, 1));
  });

  testWidgets("the keyboard's Search key runs the search at once", (
    tester,
  ) async {
    var submitted = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                delegate: SearchFieldHeader(
                  controller: TextEditingController(text: 'boiler'),
                  focusNode: FocusNode(),
                  searching: true,
                  onTap: () {},
                  onChanged: (_) {},
                  onClear: () {},
                  onSubmitted: (_) => submitted++,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(TextField));
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(submitted, 1);
  });

  testWidgets(
    'a pill squeezed narrow gives ground in order and never overflows',
    (tester) async {
      for (final width in [152.0, 140.0, 132.0, 112.0, 92.0, 72.0, 60.0]) {
        final controller = TextEditingController();
        final focus = FocusNode();
        final resting = IconButton(
          tooltip: 'Resting filter',
          onPressed: () {},
          icon: const Icon(Icons.filter_list),
        );
        Future<void> pump({required bool searching}) => tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: NexSearchPill(
                    controller: controller,
                    focusNode: focus,
                    searching: searching,
                    onTap: focus.requestFocus,
                    onChanged: (_) {},
                    onClear: () {},
                    onShowFilters: () {},
                    resting: resting,
                  ),
                ),
              ),
            ),
          ),
        );

        await pump(searching: false);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'idle at $width');

        await pump(searching: true);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'searching at $width');
        expect(
          find.byTooltip('Close'),
          findsOneWidget,
          reason: 'search keeps its way out at $width',
        );

        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        focus.dispose();
      }
    },
  );
}
