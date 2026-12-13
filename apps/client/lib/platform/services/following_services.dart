part of '../nex_services.dart';

extension NexFollowingServices on NexServices {
  /// A feed entry carries public metadata already fetched from its source.
  /// Save that with the note, in the same transaction as the exact-URL check.
  /// Reading the web article and keeping an offline copy remain explicit.
  Future<({String id, bool created})> saveFeedItem(NexFeedItem item) async {
    final result = await captureLinkRequest(
      'feed-${newUuidV7()}',
      item.url,
      includeSetAside: true,
      initialTitle: item.title,
      initialExcerpt: item.excerpt.isEmpty ? null : item.excerpt,
    );
    if (result.duplicateId case final id?) return (id: id, created: false);
    final note = result.note;
    if (note == null) throw StateError('Feed link was not saved');
    if (result.created) {
      // A failed view refresh cannot change the outcome of a committed save.
      try {
        await refreshTimeline();
      } catch (_) {}
    }
    return (id: note.id, created: result.created);
  }
}
