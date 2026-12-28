import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The hold menu's contents are the user's to choose.
void main() {
  test(
    'by default: pin, set aside, copy, edit, remind, folder and delete',
    () async {
      // Open and Add tag left the default: the card opens with a tap and tags
      // with a swipe, so both were a longer way to something already one
      // gesture away.
      SharedPreferences.setMockInitialValues({});
      final preferences = await NexPreferences.load();
      expect(preferences.holdMenuActions, [
        NexHoldAction.pin,
        NexHoldAction.setAside,
        NexHoldAction.copy,
        NexHoldAction.edit,
        NexHoldAction.remind,
        NexHoldAction.folder,
        NexHoldAction.delete,
      ]);
      expect(NexHoldAction.choices, contains(NexHoldAction.cover));
      expect(preferences.holdMenuActions, isNot(contains(NexHoldAction.cover)));
    },
  );

  test('cover is opt-in and its choice survives a reload', () async {
    SharedPreferences.setMockInitialValues({
      'hold_menu.actions': ['copy', 'delete'],
    });
    final preferences = await NexPreferences.load();
    expect(preferences.holdMenuActions, [
      NexHoldAction.copy,
      NexHoldAction.delete,
    ]);
    await preferences.setHoldMenuActions([
      ...preferences.holdMenuActions,
      NexHoldAction.cover,
    ]);
    final reloaded = await NexPreferences.load();
    expect(reloaded.holdMenuActions, [
      NexHoldAction.copy,
      NexHoldAction.cover,
      NexHoldAction.delete,
    ]);
    await reloaded.setHoldMenuActions(NexHoldAction.defaults);
    expect(
      (await NexPreferences.load()).holdMenuActions,
      isNot(contains(NexHoldAction.cover)),
    );
  });

  test('a choice is kept in menu order, Delete last', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await NexPreferences.load();
    await preferences.setHoldMenuActions([
      NexHoldAction.delete,
      NexHoldAction.translate,
      NexHoldAction.share,
    ]);
    final reloaded = await NexPreferences.load();
    expect(reloaded.holdMenuActions, [
      NexHoldAction.share,
      NexHoldAction.translate,
      NexHoldAction.delete,
    ]);
  });

  test('a name this build does not know is skipped', () async {
    SharedPreferences.setMockInitialValues({
      'hold_menu.actions': ['copy', 'teleport'],
    });
    final preferences = await NexPreferences.load();
    expect(preferences.holdMenuActions, [NexHoldAction.copy]);
  });

  test('Select is on every menu, never a choice in Settings', () async {
    SharedPreferences.setMockInitialValues({
      'hold_menu.actions': ['select', 'copy'],
    });
    final preferences = await NexPreferences.load();
    expect(preferences.holdMenuActions, [NexHoldAction.copy]);
    expect(NexHoldAction.choices, isNot(contains(NexHoldAction.select)));
  });
}
