part of 'capture_sheet.dart';

extension _CaptureCode on _CaptureSheetState {
  /// The note's content for the words in the box.
  ///
  /// A snippet has to travel as Markdown — one fenced block with its
  /// language on the opening fence — because that is what every other note
  /// surface already reads, exports and searches. Everything that writes or
  /// journals goes through here, so the database and the crash journal never
  /// disagree about whether the fence is there.
  String _wireContent(String text) {
    if (_kind != CaptureKind.code || text.trim().isEmpty) return text;
    return NexCodeSnippet(code: text, language: _codeLanguage).markdown;
  }

  void _codeChanged(String text) {
    if (_codeLanguage == NexCodeLanguage.plainText &&
        _latestText.trim().isEmpty &&
        text.length > 1) {
      if (nexSuggestCodeLanguage(text) case final language?) {
        _set(() {
          _codeLanguage = language;
          controller.language = language;
        });
      }
    }
    changed(text);
  }
}

bool get _hardwareCodeModifier {
  final keyboard = HardwareKeyboard.instance;
  return keyboard.isControlPressed ||
      keyboard.isAltPressed ||
      keyboard.isMetaPressed;
}
