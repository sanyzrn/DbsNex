part of '../note_detail_sheet.dart';

/// First-frame checks kept separate from rendering and AI actions.
extension _DetailReadiness on _NoteDetailSheetState {
  ({bool exists, int bytes, bool isImage}) _probeMedia(
    String? uri, {
    required bool checkImageHeader,
  }) {
    if (uri == null || uri.isEmpty) {
      _probedMediaUri = null;
      _probedMediaExists = false;
      _probedMediaBytes = 0;
      _probedMediaIsImage = null;
      return (exists: false, bytes: 0, isImage: false);
    }
    if (_probedMediaUri != uri) {
      _probedMediaUri = uri;
      _probedMediaIsImage = null;
      try {
        final stat = FileStat.statSync(uri);
        _probedMediaExists = stat.type == FileSystemEntityType.file;
        _probedMediaBytes = _probedMediaExists && stat.size > 0 ? stat.size : 0;
      } catch (_) {
        _probedMediaExists = false;
        _probedMediaBytes = 0;
      }
    }
    if (checkImageHeader && _probedMediaExists && _probedMediaIsImage == null) {
      _probedMediaIsImage = _looksLikeImageFile(uri);
    }
    return (
      exists: _probedMediaExists,
      bytes: _probedMediaBytes,
      isImage: _probedMediaIsImage ?? false,
    );
  }

  bool _hasCopyableText(Note note, NexCodeSnippet? snippet) {
    if (snippet != null) return _hasNonWhitespace(snippet.code);
    return switch (note.type) {
      NoteType.text || NoteType.checklist => _hasNonWhitespace(note.content),
      NoteType.voice =>
        _hasNonWhitespace(note.caption) ||
            _hasNonWhitespace(note.transcriptText),
      NoteType.photo =>
        _hasNonWhitespace(note.caption) || _hasNonWhitespace(note.ocrText),
      NoteType.file || NoteType.video =>
        _hasNonWhitespace(note.caption) || _hasNonWhitespace(note.content),
      NoteType.link =>
        _hasNonWhitespace(note.content) || _hasNonWhitespace(note.caption),
    };
  }

  bool _hasTranslationSource(Note note) {
    if (note.isImageMedia) return _hasNonWhitespace(note.ocrText);
    if (note.isAudioMedia) return _hasNonWhitespace(note.transcriptText);
    return switch (note.type) {
      NoteType.text =>
        _hasNonWhitespace(note.content) || _hasNonWhitespace(note.caption),
      NoteType.checklist => note.checklistItems.any(
        (item) => _hasNonWhitespace(item.text),
      ),
      NoteType.link =>
        _hasNonWhitespace(note.content) ||
            _hasNonWhitespace(note.linkExcerpt) ||
            _hasNonWhitespace(note.caption),
      NoteType.file || NoteType.video =>
        _hasNonWhitespace(note.ocrText) ||
            _hasNonWhitespace(note.transcriptText) ||
            _hasNonWhitespace(note.caption),
      _ => false,
    };
  }
}

/// Checks whether [text] contains any non-whitespace character without
/// allocating a trimmed copy of long notes.
bool _hasNonWhitespace(String? text) {
  if (text == null || text.isEmpty) return false;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit > 0x20 && unit < 0x85) return true;
    if (unit > 0xA0 && unit < 0x1680) return true;
    if (unit > 0x3000 && unit != 0xFEFF) return true;
    final space =
        (unit >= 0x09 && unit <= 0x0D) ||
        unit == 0x20 ||
        unit == 0x85 ||
        unit == 0xA0 ||
        unit == 0x1680 ||
        (unit >= 0x2000 && unit <= 0x200A) ||
        unit == 0x2028 ||
        unit == 0x2029 ||
        unit == 0x202F ||
        unit == 0x205F ||
        unit == 0x3000 ||
        unit == 0xFEFF;
    if (!space) return true;
  }
  return false;
}
