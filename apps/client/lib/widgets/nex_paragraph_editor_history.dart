part of 'nex_paragraph_editor.dart';

/// Whether the engine can undo or redo right now.
///
/// A [ChangeNotifier] rather than two getters read during `build`: the stack
/// moves with every edit and every undo, and the chrome that shows it — the
/// note sheet's Undo and Redo buttons — should rebuild when it moves, not on
/// every frame of the sheet. Only the two booleans are exposed; the
/// transactions themselves stay inside the engine.
class NexEditorHistory extends ChangeNotifier {
  bool _canUndo = false;
  bool _canRedo = false;

  /// There is an edit to take back.
  bool get canUndo => _canUndo;

  /// There is an undone edit to put back.
  bool get canRedo => _canRedo;

  void _set({required bool canUndo, required bool canRedo}) {
    if (canUndo == _canUndo && canRedo == _canRedo) return;
    _canUndo = canUndo;
    _canRedo = canRedo;
    notifyListeners();
  }
}
