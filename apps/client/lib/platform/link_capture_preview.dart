import 'package:nex_core/nex_core.dart';

import 'link_art.dart';
import 'link_reader.dart';
import 'nex_services.dart';

/// Reads preview metadata only after a link is safely in the library.
Future<LinkPreview?> nexReadCapturedLink(
  NexServices services,
  Note note, {
  LinkReader? reader,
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
    final art = NexLinkArt.instance.fetch(
      note.id,
      url,
      allowed: allowed,
      reader: client,
      page: preview,
      onWords: wantsVideoTitle
          ? (title, excerpt) => nexSavePreviewWords(
              services,
              note.id,
              note.rev,
              title,
              excerpt ?? preview.excerpt,
            )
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
