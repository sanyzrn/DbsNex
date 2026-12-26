import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../widgets/nex_shelf.dart';
import '../widgets/storage_panel.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import 'following/following_screen.dart';
import 'recently_deleted_screen.dart';
import 'scheduled_screen.dart';
import 'set_aside_screen.dart';
import 'threads_screen.dart';
import 'tag_manager_screen.dart';

/// Where the notes live that are not on the timeline.
///
/// Tags and Trash used to be reachable only through the gear icon. Neither is a
/// preference: Trash is a *content location* holding the user's own notes, and
/// Tags is content organisation. Recovering a note deleted by an accidental
/// swipe — which the swipe gesture makes likely enough to plan for — should not
/// begin with reasoning your way to Settings, the least discoverable path in
/// the app.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  // Started once, here. A future created inside `build` is a new future on
  // every rebuild, so its FutureBuilder resets to "waiting" each time and the
  // placeholder never goes away.
  late final Future<StorageSnapshot> _storage = widget.services.storage();

  /// How much each shelf holds, said on its tile; null until counted.
  LibraryShelfCounts? _counts;
  int? _followingCount;

  NexServices get services => widget.services;
  NexPreferences get preferences => widget.preferences;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCounts());
  }

  /// Fetches both shelf counts in parallel and commits one rebuild instead of
  /// two mid-transition `setState` bursts.
  Future<void> _loadCounts() async {
    Future<LibraryShelfCounts?> readLibrary() async {
      try {
        return await services.worker.libraryShelfCounts();
      } catch (_) {
        // The tiles still open their pages; only the counts are missing.
        return null;
      }
    }

    Future<int?> readFollowing() async {
      try {
        await services.following.open();
        return services.following.sources.length;
      } catch (_) {
        // The tile still opens Following; only the count is missing.
        return null;
      }
    }

    final (counts, following) = await (readLibrary(), readFollowing()).wait;
    if (!mounted) return;
    final nextCounts = counts ?? _counts;
    final nextFollowing = following ?? _followingCount;
    // A sub-page that closed without a change must not repaint these tiles
    // mid pop-transition; equal values need no second reading.
    if (nextCounts == _counts && nextFollowing == _followingCount) return;
    setState(() {
      _counts = nextCounts;
      _followingCount = nextFollowing;
    });
  }

  /// Opens [page], and counts again on the way back: a tag renamed into
  /// another, a thread made, the trash emptied.
  Future<void> _open(Widget page) async {
    await Navigator.push(context, NexPageRoute<void>(builder: (_) => page));
    if (mounted) await _loadCounts();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final counts = _counts;
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.libraryTitle)),
      body: NexScrollFrame(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            NexSpacing.md,
            NexSpacing.sm,
            NexSpacing.md,
            NexSpacing.md + nexBottomInset(context),
          ),
          children: [
            // The shelves, each in its own colour and saying how much it holds
            // — the shape Tools uses, for the same reason: a place you go into
            // reads faster as a tile than as a row. Each page it opens wears
            // the same colour (2.3.2). Scheduled sits beside the archive: both
            // hold notes that are not on the home screen yet.
            nexShelfPairs([
              NexShelfTile(
                key: const ValueKey('library-set-aside'),
                title: l10n.setAsideSection,
                subtitle: counts == null
                    ? l10n.setAsideSectionHint
                    : counts.aside == 0
                    ? l10n.setAsideSectionHint
                    : l10n.setAsideCountLabel(counts.aside),
                icon: Icons.archive_outlined,
                hue: NexHue.amber,
                onTap: () => unawaited(
                  _open(
                    SetAsideScreen(
                      services: services,
                      preferences: preferences,
                    ),
                  ),
                ),
              ),
              NexShelfTile(
                key: const ValueKey('library-scheduled'),
                title: l10n.scheduledTitle,
                subtitle: l10n.libraryScheduledCount(counts?.scheduled ?? 0),
                icon: Icons.schedule_send_outlined,
                hue: NexHue.sky,
                onTap: () =>
                    unawaited(_open(ScheduledScreen(services: services))),
              ),
              NexShelfTile(
                key: const ValueKey('library-tags'),
                title: l10n.tags,
                subtitle: counts == null
                    ? l10n.libraryTagsHint
                    : l10n.libraryTagCount(counts.tags),
                icon: Icons.label_outline,
                hue: NexHue.violet,
                onTap: () => unawaited(
                  _open(
                    TagManagerScreen(
                      services: services,
                      preferences: preferences,
                    ),
                  ),
                ),
              ),
              NexShelfTile(
                key: const ValueKey('library-threads'),
                title: l10n.threads,
                subtitle: counts == null
                    ? l10n.threadsSubtitle
                    : l10n.libraryThreadCount(counts.threads),
                icon: Icons.timeline_outlined,
                hue: NexHue.teal,
                onTap: () => unawaited(
                  _open(
                    ThreadsScreen(services: services, preferences: preferences),
                  ),
                ),
              ),
              NexShelfTile(
                key: const ValueKey('library-trash'),
                title: l10n.trash,
                subtitle: counts == null
                    ? l10n.libraryTrashHint
                    : l10n.libraryTrashCount(counts.deleted),
                icon: Icons.restore_from_trash_outlined,
                hue: NexHue.rose,
                onTap: () => unawaited(
                  _open(
                    RecentlyDeletedScreen(
                      services: services,
                      preferences: preferences,
                    ),
                  ),
                ),
              ),
              NexShelfTile(
                key: const ValueKey('library-following'),
                title: l10n.followingTitle,
                subtitle: _followingCount == null
                    ? l10n.followingSubtitle
                    : l10n.libraryFollowingCount(_followingCount!),
                icon: Icons.rss_feed,
                hue: NexHue.slate,
                onTap: () => unawaited(
                  _open(
                    FollowingScreen(
                      services: services,
                      preferences: preferences,
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: NexSpacing.md),
            NexPanel(
              padding: const EdgeInsets.symmetric(vertical: NexSpacing.md),
              child: FutureBuilder<StorageSnapshot>(
                future: _storage,
                builder: (context, snapshot) => snapshot.hasData
                    ? StoragePanel(snapshot: snapshot.requireData)
                    : const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: NexSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NexSkeleton(width: 120, height: 16),
                            SizedBox(height: NexSpacing.sm),
                            NexSkeleton(height: 10),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
