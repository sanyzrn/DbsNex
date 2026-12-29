import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'crash_reporter.dart';
import 'photo_metadata.dart';

/// Whether this platform has a share sheet worth offering.
///
/// share_plus compiles for Windows and does something there, but what it does
/// is not a share sheet a person recognises, and on a real machine it did not
/// work at all. An action that is present and does nothing is worse than an
/// action that is absent: the first teaches you the app is broken, the second
/// teaches you the platform does not do that.
///
/// Windows has an answer to "get this file out of the app", and it is not
/// sharing — it is Save As. See [nexSendFileOut].
bool get nexCanShare =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

/// What happened to a file the user asked to get out of the app.
enum SendOutcome {
  /// Handed to the share sheet.
  shared,

  /// Written to a location the user chose.
  saved,

  /// The user backed out of the picker. Not a failure.
  cancelled,
}

/// Gets a file out of the app by whichever route the platform actually has.
///
/// The export used to go straight to the share sheet, which is right on a
/// phone — a zip sitting in the app's cache is not a backup anyone can keep —
/// and on Windows meant the export silently went nowhere reachable. A save
/// dialog is the same intent expressed in the idiom of the platform.
Future<SendOutcome> nexSendFileOut(
  String path, {
  String? suggestedName,
  String? mimeType,
}) async {
  final name = suggestedName ?? path.split(Platform.pathSeparator).last;

  if (nexCanShare) {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: mimeType)],
        fileNameOverrides: [name],
      ),
    );
    return SendOutcome.shared;
  }

  final location = await getSaveLocation(suggestedName: name);
  if (location == null) return SendOutcome.cancelled;
  await File(path).copy(location.path);
  return SendOutcome.saved;
}

/// Hands one note to the platform's share sheet.
///
/// Its media where it has some — a photo shared as a photo is what anyone
/// expects — and its words otherwise. Returns false when there was nothing to
/// send, so the caller can say so rather than opening an empty share sheet.
///
/// Here rather than in the detail sheet because a swipe on the timeline can be
/// bound to the same thing, and a second copy would be a second answer to
/// "what does sharing a voice note actually send".
///
/// [attachments] are the files it carries after its own
/// (docs/14-attachments.md): all of them go, after its own file, and a text
/// note sends its words with them.
Future<bool> nexShareNote(
  Note note, {
  List<NoteAttachment> attachments = const [],
}) async => await _shareNote(note, attachments) != null;

Future<ShareResult?> _shareNote(
  Note note,
  List<NoteAttachment> attachments,
) async {
  final uri = note.mediaUri;
  final extra = [
    for (final a in attachments)
      if (File(a.mediaUri).existsSync()) a,
  ];
  if ((uri != null && File(uri).existsSync()) || extra.isNotEmpty) {
    final staged = <Directory>[];
    try {
      final words = switch (note.type) {
        NoteType.text || NoteType.link => _noteShareText(note),
        _ => note.caption?.trim(),
      };
      final files = <XFile>[];
      final names = <String>[];
      if (uri != null && File(uri).existsSync()) {
        final name = _noteShareFileName(note, uri);
        files.add(
          await _shareable(
            uri,
            photo:
                note.type == NoteType.photo ||
                _isImageForMetadataStrip(uri, note.mimeType),
            mimeType: note.mimeType,
            shareName: name,
            staged: staged,
          ),
        );
        names.add(name);
      }
      for (final a in extra) {
        final name = _attachmentName(a);
        files.add(
          await _shareable(
            a.mediaUri,
            photo:
                a.kind == AttachmentKind.photo ||
                _isImageForMetadataStrip(a.mediaUri, a.mimeType),
            mimeType: a.mimeType,
            shareName: name,
            staged: staged,
          ),
        );
        names.add(name);
      }
      return await SharePlus.instance.share(
        ShareParams(
          files: files,
          fileNameOverrides: names,
          text: words?.trim().isNotEmpty == true ? words : null,
        ),
      );
    } finally {
      _cleanUp(staged);
    }
  }
  final text = _noteShareText(note);
  // A fenced snippet's code is shared exactly as written, but a block that
  // is nothing but spaces is still nothing to share.
  if (text.trim().isEmpty) return null;
  return await SharePlus.instance.share(ShareParams(text: text));
}

/// Shares the source of a code note under the same name used for saving.
Future<bool> nexShareCodeFile(Note note) async {
  final target = nexSaveTargetFor(note);
  final text = target?.text;
  if (target == null || text == null) return false;
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(text), mimeType: target.mimeType)],
        fileNameOverrides: [target.name],
      ),
    );
    return true;
  } catch (error) {
    unawaited(NexCrashLog.handled('share.code', error));
    return false;
  }
}

String _noteShareText(Note note) {
  if (note.type == NoteType.link) return _linkShareText(note);
  final snippet = note.type == NoteType.text
      ? NexCodeSnippet.parse(note.content ?? '')
      : null;
  return snippet?.code ?? note.displayText?.trim() ?? '';
}

// A link's display text may be its caption or page title. Sharing must keep
// the actual address too, especially now that a link can carry attachments.
String _linkShareText(Note note) => [
  if (note.linkUrl?.isNotEmpty == true) note.linkUrl!,
  if (note.caption?.trim().isNotEmpty == true) note.caption!.trim(),
].join('\n\n');

/// Hands several notes to the share sheet at once, from the selection bar.
///
/// One note is exactly [nexShareNote]. Several go as one share: every file
/// the notes carry, and the words of the ones that are only words, a blank
/// line between each, in the order they were picked. Returns false when
/// none of them had anything to send.
Future<bool> nexShareNotes(List<Note> notes) async =>
    await nexShareSelection(notes) != SelectionShare.empty;

enum SelectionShare { empty, dismissed, sent }

Future<SelectionShare> nexShareSelection(List<Note> notes) async {
  SelectionShare outcome(ShareResult? result) => switch (result?.status) {
    null => SelectionShare.empty,
    ShareResultStatus.dismissed => SelectionShare.dismissed,
    // Some platforms hand off successfully without reporting a target.
    _ => SelectionShare.sent,
  };
  if (notes.length == 1) {
    return outcome(await _shareNote(notes.single, const []));
  }
  final files = <XFile>[];
  final names = <String>[];
  final words = <String>[];
  final staged = <Directory>[];
  for (final note in notes) {
    final uri = note.mediaUri;
    if (uri != null && File(uri).existsSync()) {
      final name = _noteShareFileName(note, uri);
      files.add(
        await _shareable(
          uri,
          photo:
              note.type == NoteType.photo ||
              _isImageForMetadataStrip(uri, note.mimeType),
          mimeType: note.mimeType,
          shareName: name,
          staged: staged,
        ),
      );
      names.add(name);
      final caption = note.caption?.trim() ?? '';
      if (caption.isNotEmpty) words.add(caption);
      continue;
    }
    final text = _noteShareText(note);
    if (text.trim().isNotEmpty) words.add(text);
  }
  if (files.isEmpty && words.isEmpty) return SelectionShare.empty;
  try {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: files.isEmpty ? null : files,
        fileNameOverrides: files.isEmpty ? null : names,
        text: words.isEmpty ? null : words.join('\n\n'),
      ),
    );
    return outcome(result);
  } finally {
    _cleanUp(staged);
  }
}

/// The file to hand to the share sheet for the media at [path].
///
/// A photo goes out without where and when it was taken (SEC-08): a copy
/// with its metadata stripped, staged in a temporary folder that is added to
/// [staged] for the caller to remove. Everything else, and a photo that is
/// not a JPEG or cannot be read, goes out as it is stored.
/// The name an attachment goes out under: the one it was given, or its
/// file's own.
String _noteShareFileName(Note note, String uri) {
  final named = note.originalFilename?.trim();
  if (named != null && named.isNotEmpty) return named;
  return uri.split(RegExp(r'[/\\]')).last;
}

bool _isImageForMetadataStrip(String path, String? mimeType) {
  final mime = mimeType?.toLowerCase() ?? '';
  if (mime.startsWith('image/')) return true;
  final lower = path.toLowerCase();
  return lower.endsWith('.jpg') || lower.endsWith('.jpeg');
}

String _attachmentName(NoteAttachment attachment) =>
    attachment.name ?? attachment.mediaUri.split(RegExp(r'[/\\]')).last;

/// Shares one file a note carries, on its own — a photo without where and
/// when it was taken, as everywhere else.
Future<bool> nexShareAttachment(NoteAttachment attachment) async {
  if (!File(attachment.mediaUri).existsSync()) return false;
  final staged = <Directory>[];
  try {
    final name = _attachmentName(attachment);
    final file = await _shareable(
      attachment.mediaUri,
      photo:
          attachment.kind == AttachmentKind.photo ||
          _isImageForMetadataStrip(attachment.mediaUri, attachment.mimeType),
      mimeType: attachment.mimeType,
      shareName: name,
      staged: staged,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [name],
        text: attachment.caption,
      ),
    );
    return true;
  } finally {
    _cleanUp(staged);
  }
}

/// Saves a copy of one attached file where the person chooses.
Future<SaveOutcome> nexSaveAttachmentToDevice(NoteAttachment attachment) async {
  if (!File(attachment.mediaUri).existsSync()) return SaveOutcome.failed;
  final staged = <Directory>[];
  try {
    final file = await _shareable(
      attachment.mediaUri,
      photo:
          attachment.kind == AttachmentKind.photo ||
          _isImageForMetadataStrip(attachment.mediaUri, attachment.mimeType),
      mimeType: attachment.mimeType,
      staged: staged,
    );
    return await nexSaveFileToDevice(
      file.path,
      name: _attachmentName(attachment),
      mimeType: attachment.mimeType ?? 'application/octet-stream',
    );
  } catch (error) {
    unawaited(NexCrashLog.handled('share.attachment', error));
    return SaveOutcome.failed;
  } finally {
    _cleanUp(staged);
  }
}

String? _safeShareName(String? raw) {
  final cleaned = raw
      ?.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1F]+'), ' ')
      .trim();
  if (cleaned == null || cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
    return null;
  }
  return cleaned;
}

Future<XFile> _shareable(
  String path, {
  required bool photo,
  required String? mimeType,
  required List<Directory> staged,
  String? shareName,
}) async {
  final original = XFile(path, mimeType: mimeType);
  final baseName = path.split(RegExp(r'[/\\]')).last;
  final desiredName = _safeShareName(shareName);
  final needsRename = desiredName != null && desiredName != baseName;
  try {
    Uint8List? clean;
    if (photo) {
      final bytes = await File(path).readAsBytes();
      // Off the UI isolate: the strip is a full-size copy of the photo's
      // bytes, and a share of many photos made the UI isolate make every one
      // of them between frames. `compute` cannot answer `identical`, so the
      // sentinel is null for "nothing to strip" — the original goes out as it
      // is, with no staged copy at all.
      clean = await compute(nexStrippedPhotoForShare, bytes);
    }
    if (clean == null && !needsRename) return original;
    final folder = await nexStagingFolder('nex-share-');
    staged.add(folder);
    final copy = File(
      '${folder.path}${Platform.pathSeparator}${desiredName ?? baseName}',
    );
    if (clean != null) {
      await copy.writeAsBytes(clean, flush: true);
    } else {
      await File(path).copy(copy.path);
    }
    return XFile(copy.path, mimeType: mimeType);
  } catch (_) {
    return original;
  }
}

/// [bytes] with where and when they were taken stripped away, or null when
/// they carry nothing to strip — the answer the caller needs to send the
/// original file as it is, staging no copy at all.
///
/// Compared by content rather than `identical`: the strip rebuilds every
/// well-formed JPEG even when it drops nothing from it, and a photo that
/// lost no metadata can go out as the file it already is. Before this,
/// every JPEG share paid for a staged copy — written, shared, and swept —
/// that said exactly what the original already said.
@visibleForTesting
Uint8List? nexStrippedPhotoForShare(Uint8List bytes) {
  final clean = jpegWithoutMetadata(bytes);
  if (clean.length != bytes.length) return clean;
  for (var i = 0; i < clean.length; i++) {
    if (clean[i] != bytes[i]) return clean;
  }
  return null;
}

/// A fresh folder for a copy on its way out of the app — a photo stripped of
/// where it was taken, a note written out as Markdown.
///
/// In the app's own cache, which the save channel accepts as the app's
/// storage. Dart's temporary folder on Android is `code_cache`, and the
/// channel refused it: "Save to device" failed for every photo and every
/// note of words. The system temporary folder is only the fallback, for a
/// platform without path_provider (tests).
Future<Directory> nexStagingFolder(String prefix) async {
  Directory base;
  try {
    base = await getTemporaryDirectory();
  } catch (_) {
    base = Directory.systemTemp;
  }
  return base.createTemp(prefix);
}

void _cleanUp(List<Directory> staged) {
  for (final folder in staged) {
    try {
      folder.deleteSync(recursive: true);
    } catch (_) {
      // The system clears its temporary folder on its own.
    }
  }
}

/// What "Save to device" did.
enum SaveOutcome {
  /// A copy was written where the person chose.
  saved,

  /// The person backed out of the save dialog. Not a failure.
  cancelled,

  /// The copy could not be written.
  failed,
}

/// What a note is saved as: an existing file at [sourcePath], or [text]
/// written to a new one, under [name].
typedef NoteSaveTarget = ({
  String name,
  String mimeType,
  String? sourcePath,
  String? text,
});

/// Decides what [note] is saved as, or null when it has nothing to save.
///
/// A note with a file saves that file: a file note under its own name, a
/// photo or recording under its caption or the moment it was taken. A note
/// of words saves as Markdown, using the same first-line filename as the
/// in-app conversion.
NoteSaveTarget? nexSaveTargetFor(Note note) {
  final uri = note.mediaUri;
  if (uri != null && uri.isNotEmpty) {
    final ext = fileExtensionOf(uri.split(Platform.pathSeparator).last);
    final mime = note.mimeType ?? _mimeFor(ext);
    if (note.hasNamedFile) {
      final own = note.originalFilename?.trim() ?? '';
      final ownExt = fileExtensionOf(own);
      final name =
          safeFileName(
            fileBaseNameOf(own),
            extension: ownExt.isEmpty ? ext : ownExt,
          ) ??
          'Nex file$ext';
      return (name: name, mimeType: mime, sourcePath: uri, text: null);
    }
    final kind = note.type == NoteType.voice ? 'voice' : 'photo';
    final caption = note.caption?.trim() ?? '';
    final name =
        safeFileName(caption, extension: ext) ??
        'Nex $kind ${_stamp(note.createdAt)}$ext';
    return (name: name, mimeType: mime, sourcePath: uri, text: null);
  }
  // A code note is its source. Copy and Share already hand over the code in
  // the fence, not the fence itself; saving it wrote the Markdown that stores
  // it, under `.md`, so the one way to get a `.dart` or `.py` file out of Nex
  // produced a document with backticks around it instead.
  if (note.type == NoteType.text) {
    final snippet = NexCodeSnippet.parse(note.content ?? '');
    if (snippet != null) {
      if (snippet.code.trim().isEmpty) return null;
      final extension = _sourceExtensionOf(snippet.language);
      return (
        name: _sourceFileNameFor(note, snippet, extension),
        mimeType: _sourceMimeFor(extension),
        sourcePath: null,
        text: snippet.code,
      );
    }
  }
  final text = _markdownOf(note);
  if (text == null) return null;
  return (
    name: markdownFileNameFor(
      note.title?.trim().isNotEmpty == true ? note.title! : text,
    ),
    mimeType: 'text/markdown',
    sourcePath: null,
    text: text,
  );
}

/// The file extension a snippet is saved under, by the language it is in.
/// A language this build does not know keeps the neutral `.txt`.
String _sourceExtensionOf(NexCodeLanguage language) => '.${language.extension}';

String _sourceMimeFor(String extension) => switch (_mimeFor(extension)) {
  'application/octet-stream' => switch (extension) {
    '.xml' => 'application/xml',
    '.yaml' => 'application/yaml',
    _ => 'text/plain',
  },
  final mime => mime,
};

/// The name a snippet is saved under: its title, or the first code line.
String _sourceFileNameFor(Note note, NexCodeSnippet snippet, String extension) {
  final title = note.title?.trim() ?? '';
  final firstLine = title.isNotEmpty
      ? (fileExtensionOf(title).toLowerCase() == extension
            ? fileBaseNameOf(title)
            : title)
      : LineSplitter.split(snippet.code)
            .map((line) => line.trim())
            .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  final short = String.fromCharCodes(firstLine.runes.take(55));
  return safeFileName(short, extension: extension) ?? 'Nex code$extension';
}

String? _markdownOf(Note note) {
  switch (note.type) {
    case NoteType.link:
      final url = note.linkUrl;
      if (url == null || url.isEmpty) return null;
      final title = note.title?.trim();
      final caption = note.caption?.trim();
      return [
        title == null || title.isEmpty ? '<$url>' : '[$title]($url)',
        if (caption != null && caption.isNotEmpty) caption,
        if (note.linkExcerpt?.trim().isNotEmpty == true)
          note.linkExcerpt!.trim(),
      ].join('\n\n');
    case NoteType.text:
    case NoteType.checklist:
      final body = note.content?.trim() ?? '';
      return body.isEmpty ? null : '$body\n';
    case NoteType.voice:
    case NoteType.photo:
    case NoteType.file:
    case NoteType.video:
      final words = note.displayText?.trim() ?? '';
      return words.isEmpty ? null : '$words\n';
  }
}

String _stamp(DateTime at) {
  final t = at.toLocal();
  return '${t.year}-${nexPad2(t.month)}-${nexPad2(t.day)} ${nexPad2(t.hour)}${nexPad2(t.minute)}';
}

String _mimeFor(String ext) => switch (ext.toLowerCase()) {
  '.jpg' || '.jpeg' => 'image/jpeg',
  '.png' => 'image/png',
  '.webp' => 'image/webp',
  '.m4a' => 'audio/mp4',
  '.aac' => 'audio/aac',
  '.wav' => 'audio/wav',
  '.ogg' => 'audio/ogg',
  '.mp3' => 'audio/mpeg',
  '.pdf' => 'application/pdf',
  '.md' => 'text/markdown',
  '.txt' => 'text/plain',
  '.json' => 'application/json',
  '.js' => 'text/javascript',
  '.html' => 'text/html',
  '.css' => 'text/css',
  '.dart' || '.py' || '.php' => 'text/plain',
  _ => 'application/octet-stream',
};

const _osChannel = MethodChannel('nex/os_capture');
bool _androidSavePending = false;

/// Saves a copy of [note] where the person chooses: the system's own save
/// dialog on Android, Save As on the desktop. Null when the note has nothing
/// to save. A photo goes without where and when it was taken, as it does
/// when shared (SEC-08).
Future<SaveOutcome?> nexSaveNoteToDevice(Note note) async {
  final target = nexSaveTargetFor(note);
  if (target == null) return null;
  final staged = <Directory>[];
  try {
    String path;
    if (target.sourcePath != null) {
      if (!File(target.sourcePath!).existsSync()) return SaveOutcome.failed;
      path = (await _shareable(
        target.sourcePath!,
        photo: note.type == NoteType.photo,
        mimeType: note.mimeType,
        staged: staged,
      )).path;
    } else {
      final folder = await nexStagingFolder('nex-save-');
      staged.add(folder);
      final file = File(
        '${folder.path}${Platform.pathSeparator}${target.name}',
      );
      await file.writeAsString(target.text!, flush: true);
      path = file.path;
    }
    return await nexSaveFileToDevice(
      path,
      name: target.name,
      mimeType: target.mimeType,
    );
  } catch (_) {
    return SaveOutcome.failed;
  } finally {
    _cleanUp(staged);
  }
}

/// Saves a copy of the file at [path] under [name] where the person chooses.
Future<SaveOutcome> nexSaveFileToDevice(
  String path, {
  required String name,
  String mimeType = 'application/octet-stream',
  @visibleForTesting bool? android,
}) async {
  if (android ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) {
    // There is one Android picker. A second tap while it is open has no
    // save result of its own and should not report a failure.
    if (_androidSavePending) return SaveOutcome.cancelled;
    _androidSavePending = true;
    try {
      final answer = await _osChannel.invokeMethod<String>('saveToDevice', {
        'path': path,
        'name': name,
        'mimeType': mimeType,
      });
      return switch (answer) {
        'saved' => SaveOutcome.saved,
        'cancelled' => SaveOutcome.cancelled,
        _ => SaveOutcome.failed,
      };
    } on PlatformException {
      return SaveOutcome.failed;
    } on MissingPluginException {
      return SaveOutcome.failed;
    } finally {
      _androidSavePending = false;
    }
  }
  if (!kIsWeb && Platform.isIOS) {
    // iOS has no save dialog an app can open; "Save to Files" lives in the
    // share sheet.
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: mimeType)],
        fileNameOverrides: [name],
      ),
    );
    return SaveOutcome.saved;
  }
  final location = await getSaveLocation(suggestedName: name);
  if (location == null) return SaveOutcome.cancelled;
  await File(path).copy(location.path);
  return SaveOutcome.saved;
}
