import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:nex_data/nex_data.dart' show NexBackupArchive;
import 'package:nex_data/schema/zip_file_writer.dart';
import 'package:path/path.dart' as p;

import 'authenticated_zip.dart';

/// Complete backups use authenticated WinZip AES-256 with a generated 256-bit
/// recovery key. Manual Android backups seal the entire legacy container as
/// one entry, so the library, settings and optional files are bound together.
abstract final class FullBackup {
  static const _sealedEntry = 'sealed.nexfull';

  /// Android document providers may rename a .nexfull copy to .zip or .bin.
  /// Recognize the container by entries, without decrypting or trusting it.
  /// The actual restore still performs all authentication and validation.
  static Future<bool> detect(String source) =>
      Isolate.run(() => isFullBackup(source));

  static bool isFullBackup(String source) {
    InputFileStream? input;
    try {
      input = InputFileStream(source);
      final archive = ZipDecoder().decodeStream(
        input,
        verify: true,
        throwOnError: true,
      );
      return archive.findFile(_sealedEntry) != null ||
          archive.length >= 3 &&
              archive.length <= 5 &&
              archive.findFile('format.json') != null &&
              archive.findFile('settings.aes.zip') != null &&
              archive.findFile('library.nexbak') != null;
    } catch (_) {
      return false;
    } finally {
      input?.closeSync();
    }
  }

  static String newKey() {
    // One secure generator for the key, not thirty-two of them. The bytes
    // were fine either way; creating a fresh platform RNG per byte was just
    // noise around the one call that matters.
    final random = Random.secure();
    return base64Url.encode(List.generate(32, (_) => random.nextInt(256)));
  }

  static void _validateKey(String key) {
    try {
      if (base64Url.decode(key).length == 32) return;
    } on FormatException {
      // A decoder error can include the text the user tried as a key.
    }
    throw const FormatException('Invalid recovery code');
  }

  static void create({
    required String library,
    required String output,
    required Map<String, dynamic> settings,
    required String key,
    String? model,
    String? modelHash,
    String? vaultFiles,
    bool encryptLibrary = false,
  }) {
    _validateKey(key);
    // The settings and the private attachment archive have to describe the
    // same backup. Writing a file whose encrypted settings say "vault" but
    // whose entries carry no vault-files.zip (or the reverse) produced a
    // backup that looked complete and could only fail at restore time, on
    // the one device that no longer has the original. Refuse it here, while
    // the library is still open and the error can be retried.
    final hasVault = settings.containsKey('vault');
    if (vaultFiles == null) {
      // A vault of passwords and notes has no attachment archive at all,
      // and that is the ordinary case. What is never allowed is settings
      // describing files that are not in this backup.
      if (settings.containsKey('vaultFilesKey') ||
          settings.containsKey('vaultFilesSha256')) {
        throw const FormatException('Vault files do not match settings');
      }
    } else if (!hasVault ||
        settings['vaultFilesKey'] is! String ||
        settings['vaultFilesSha256'] is! String) {
      throw const FormatException('Vault files do not match settings');
    }
    final privateZip = Archive()
      ..addFile(ArchiveFile.string('settings.json', jsonEncode(settings)));
    final encrypted = ZipEncoder(password: key).encode(privateZip);
    final encoder = ZipFileEncoder();
    final staging = File('$output.partial');
    final sealed = File('${p.withoutExtension(output)}-sealed.nexfull.partial');
    try {
      encoder.create(staging.path);
      encoder.addArchiveFile(
        ArchiveFile.string(
          'format.json',
          jsonEncode({
            'version': vaultFiles == null ? 1 : 2,
            'modelSha256': modelHash,
          }),
        ),
      );
      encoder.addArchiveFile(
        ArchiveFile('settings.aes.zip', encrypted.length, encrypted),
      );
      addBoundedZipFile(encoder, File(library), 'library.nexbak');
      if (vaultFiles != null) {
        addBoundedZipFile(encoder, File(vaultFiles), 'vault-files.zip');
      }
      if (model != null) {
        addBoundedZipFile(encoder, File(model), 'model.litertlm');
      }
      encoder.closeSync();
      if (encryptLibrary) {
        final wrapper = ZipFileEncoder(password: key);
        final input = InputFileStream(staging.path);
        try {
          wrapper.create(sealed.path);
          // The inner archive is already compressed. With a password, the
          // file-backed stored entry streams both on encode and on decode.
          wrapper.addArchiveFile(
            ArchiveFile.stream(_sealedEntry, input)
              ..compression = CompressionType.none,
          );
        } finally {
          try {
            wrapper.closeSync();
          } finally {
            input.closeSync();
          }
        }
        staging.deleteSync();
        sealed.renameSync(output);
      } else {
        staging.renameSync(output);
      }
    } catch (_) {
      try {
        encoder.closeSync();
      } catch (_) {}
      if (staging.existsSync()) staging.deleteSync();
      if (sealed.existsSync()) sealed.deleteSync();
      rethrow;
    }
  }

  /// Opens an encrypted complete backup inside caller-owned staging. Older
  /// complete backups already expose the inner container and use the same
  /// validation and settings-recovery path.
  static String openContainer(String source, String directory, String key) {
    final password = key.trim();
    _validateKey(password);
    final input = InputFileStream(source);
    try {
      final decoder = ZipDecoder();
      final archive = decoder.decodeStream(
        input,
        verify: true,
        throwOnError: true,
        password: password,
      );
      final sealed = archive.findFile(_sealedEntry);
      if (sealed == null) return source;
      if (decoder.directory.fileHeaders.length != 1 ||
          !sealed.isFile ||
          sealed.isSymbolicLink ||
          sealed.compression != CompressionType.none ||
          sealed.size <= 0 ||
          sealed.size >= File(source).lengthSync()) {
        throw const FormatException('Invalid encrypted backup');
      }
      assertAuthenticatedZip(decoder);
      final path = p.join(directory, 'container.nexfull');
      try {
        extractCheckedZipFile(sealed, path);
      } catch (_) {
        final partial = File(path);
        if (partial.existsSync()) partial.deleteSync();
        rethrow;
      }
      return path;
    } finally {
      input.closeSync();
    }
  }

  /// The digest of the model a backup says it carries, or null when it
  /// carries none or cannot be read. Unauthenticated: only good for choosing
  /// which model [unpack] should verify against, never for trusting the file.
  static String? modelHashOf(String source) {
    final input = InputFileStream(source);
    try {
      final meta = ZipDecoder()
          .decodeStream(input, verify: true, throwOnError: true)
          .findFile('format.json');
      if (meta == null || meta.size > 4096) return null;
      final format = jsonDecode(utf8.decode(meta.content));
      return format is Map ? format['modelSha256'] as String? : null;
    } catch (_) {
      return null;
    } finally {
      input.closeSync();
    }
  }

  /// Extract into a caller-owned staging directory. No live data is touched
  /// before decryption, entry validation and model verification have succeeded.
  static Map<String, dynamic> unpack(
    String source,
    String directory,
    String key, {
    required String modelHash,
    required int modelBytes,
  }) {
    _validateKey(key.trim());
    final input = InputFileStream(source);
    try {
      final archive = ZipDecoder().decodeStream(
        input,
        verify: true,
        throwOnError: true,
      );
      const names = {
        'format.json',
        'settings.aes.zip',
        'library.nexbak',
        'model.litertlm',
        'vault-files.zip',
      };
      if (archive.length < 3 ||
          archive.length > 5 ||
          archive.files.map((e) => e.name).toSet().length != archive.length ||
          archive.files.any((e) => !e.isFile || !names.contains(e.name))) {
        throw const FormatException('Invalid full backup');
      }
      final meta = archive.findFile('format.json');
      final secret = archive.findFile('settings.aes.zip');
      final library = archive.findFile('library.nexbak');
      if (meta == null ||
          meta.size > 4096 ||
          secret == null ||
          secret.size > 32 * 1024 * 1024 ||
          library == null) {
        throw const FormatException('Invalid full backup entries');
      }
      // The outer layer too, before anything is written: the inner archive's
      // own bound only runs once the library entry has been unpacked to
      // disk, and a hostile file could fill the phone first (1.99.96
      // reviews, SEC-11).
      NexBackupArchive.assertReasonableSize(archive, File(source).lengthSync());
      final format = jsonDecode(utf8.decode(meta.content)) as Map;
      if (format['version'] != 1 && format['version'] != 2) {
        throw const FormatException('Unsupported backup');
      }
      final privateDecoder = ZipDecoder();
      final privateZip = privateDecoder.decodeBytes(
        secret.content,
        verify: true,
        throwOnError: true,
        password: key.trim(),
      );
      assertAuthenticatedZip(privateDecoder);
      if (privateZip.length != 1 ||
          privateZip.first.name != 'settings.json' ||
          privateZip.first.size > 32 * 1024 * 1024) {
        throw const FormatException('Invalid settings');
      }
      final settings = jsonDecode(
        utf8.decode(privateZip.first.content),
      ) as Map<String, dynamic>;
      final vaultFiles = archive.findFile('vault-files.zip');
      if ((vaultFiles != null) != settings.containsKey('vaultFilesKey') ||
          (vaultFiles != null &&
              (!settings.containsKey('vault') || format['version'] != 2))) {
        throw const FormatException('Invalid vault file backup');
      }
      final model = archive.findFile('model.litertlm');
      if (model != null &&
          (format['modelSha256'] != modelHash || model.size != modelBytes)) {
        throw const FormatException('Unsupported model');
      }
      Directory(directory).createSync(recursive: true);
      extractCheckedZipFile(library, p.join(directory, 'library.nexbak'));
      if (vaultFiles != null) {
        final path = p.join(directory, 'vault-files.zip');
        extractCheckedZipFile(vaultFiles, path);
        // The digest is inside authenticated settings, binding every sealed
        // attachment to this backup, including its ids and encryption format.
        if (_sha256File(path) != settings['vaultFilesSha256']) {
          throw const FormatException('Vault attachment checksum mismatch');
        }
      }
      if (model != null) {
        final path = p.join(directory, 'model.litertlm');
        extractCheckedZipFile(model, path);
        final file = File(path).openSync();
        final sink = _HashSink();
        final hash = sha256.startChunkedConversion(sink);
        try {
          while (true) {
            final bytes = file.readSync(64 * 1024);
            if (bytes.isEmpty) break;
            hash.add(bytes);
          }
        } finally {
          file.closeSync();
          hash.close();
        }
        if (sink.value.toString() != modelHash) {
          throw const FormatException('Model checksum mismatch');
        }
      }
      return settings;
    } finally {
      input.closeSync();
    }
  }

  static String _sha256File(String path) {
    final file = File(path).openSync();
    final sink = _HashSink();
    final hash = sha256.startChunkedConversion(sink);
    try {
      while (true) {
        final bytes = file.readSync(64 * 1024);
        if (bytes.isEmpty) break;
        hash.add(bytes);
      }
    } finally {
      file.closeSync();
      hash.close();
    }
    return sink.value.toString();
  }
}

class _HashSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
