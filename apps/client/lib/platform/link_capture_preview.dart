import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;

import 'link_art.dart';
import 'link_reader.dart';
import 'nex_services.dart';

@visibleForTesting
LinkReader Function()? nexCapturedLinkReaderForTest;

Future<void> nexEnrichCapturedLink(NexServices services, Note note) async {
  await _enrichCapturedLink(services, note);
}

/// Whether there was public text to hand off, regardless of the provider's
/// response. Only a failure before this point is safe to retry automatically.
Future<bool> _enrichCapturedLink(NexServices services, Note note) async {
  final reader = nexCapturedLinkReaderForTest?.call();
  var handedOff = false;
  try {
    await nexReadCapturedLink(
      services,
      note,
      reader: reader,
      onWords: services.canSummarizeCapturedLinks
          ? (preview) {
              handedOff = true;
              return services.summarizeCapturedLink(
                note,
                [?preview.title, ?preview.excerpt].join('\n'),
              );
            }
          : null,
    );
    return handedOff;
  } finally {
    reader?.close();
  }
}

Directory _pendingLinks(NexServices services) =>
    Directory(p.join(p.dirname(services.dbPath), 'captured_link_previews'));

/// The invisible Android Share window exits after capture. An authorised
/// summary can run in the foreground session without holding that window open.
bool nexDeferCapturedLink(NexServices services, Note note) {
  if (!(services.onlineLinkPreviews && services.canSummarizeCapturedLinks)) {
    return false;
  }
  try {
    final pending = _pendingLinks(services)..createSync(recursive: true);
    File(p.join(pending.path, note.id)).createSync();
    return true;
  } on FileSystemException {
    return false;
  }
}

Future<void> nexResumeCapturedLinks(NexServices services) async {
  final pending = _pendingLinks(services);
  try {
    if (!pending.existsSync()) return;
    for (final entry
        in pending.listSync(followLinks: false).whereType<File>()) {
      try {
        // Claim before any await. A second window or a resume during a
        // request cannot dispatch the same summary to the provider again.
        entry.deleteSync();
      } on FileSystemException {
        continue;
      }
      final note = await services.getById(p.basename(entry.path));
      if (note == null ||
          note.isSetAside() ||
          note.linkUrl == null ||
          note.summaryText?.trim().isNotEmpty == true ||
          !services.onlineLinkPreviews ||
          !services.canSummarizeCapturedLinks) {
        continue;
      }
      final handedOff = await _enrichCapturedLink(services, note);
      if (!handedOff) nexDeferCapturedLink(services, note);
    }
  } catch (_) {
    // The library may be closing. Capture itself is already durable.
  }
}

/// Reads preview metadata only after a link is safely in the library.
Future<LinkPreview?> nexReadCapturedLink(
  NexServices services,
  Note note, {
  LinkReader? reader,
  Future<void> Function(LinkPreview)? onWords,
}) async {
  final url = note.linkUrl;
  bool allowed() => services.onlineLinkPreviews;
  if (url == null || !allowed()) return null;
  final client = reader ?? LinkReader();
  try {
    final preview = await client.read(url);
    if (!allowed()) return null;
    final wantsVideoTitle =
        preview.title == null && NexLinkFace.of(url).youTubeId != null;
    Future<void> summarize(LinkPreview words) async {
      if (!words.isEmpty) await onWords?.call(words);
    }

    final art = NexLinkArt.instance.fetch(
      note.id,
      url,
      allowed: allowed,
      reader: client,
      page: preview,
      onWords: wantsVideoTitle
          ? (title, excerpt) async {
              final found = excerpt ?? preview.excerpt;
              await nexSavePreviewWords(
                services,
                note.id,
                note.rev,
                title,
                found,
              );
              if (preview.isEmpty) {
                await summarize(LinkPreview(title: title, excerpt: found));
              }
            }
          : null,
    );
    try {
      if (!wantsVideoTitle && !preview.isEmpty) {
        await nexSavePreviewWords(
          services,
          note.id,
          note.rev,
          preview.title,
          preview.excerpt,
        );
      }
      // Metadata is enough to start. A slow cover or icon is independent.
      await summarize(preview);
    } finally {
      await art;
    }
    return preview;
  } catch (_) {
    return null;
  } finally {
    if (reader == null) client.close();
  }
}

Future<void> nexSavePreviewWords(
  NexServices services,
  String id,
  int revision,
  String? title,
  String? excerpt,
) async {
  if (!services.onlineLinkPreviews) return;
  await services.setLinkMetadata(
    id,
    title: title,
    excerpt: excerpt,
    expectedRev: revision,
    keepTime: true,
  );
  await services.refreshTimeline();
}
