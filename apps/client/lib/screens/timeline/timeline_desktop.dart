part of '../timeline_screen.dart';

/// The gap between the window's edge (and the rail) and the grid.
const _desktopGutter = 28.0;

/// The home screen in a wide window (`docs/27-desktop.md`): each day, or the
/// pinned notes, is a small label above a grid of cards, instead of the
/// phone's single column of rows.
extension _TimelineDesktop on TimelineScreenState {
  List<Widget> _desktopSlivers(List<_NoteGroup> groups, AppLocalizations l10n) {
    final strings = nexCardStrings(
      context,
      solarCalendar: widget.preferences.solarCalendar,
    );
    return [
      for (final group in groups)
        SliverPadding(
          key: ValueKey(group.key),
          padding: const EdgeInsets.symmetric(horizontal: _desktopGutter),
          sliver: _GroupSliver(
            screen: this,
            group: group,
            folds: _groupFoldPulse,
            heading: () => _GridMotionTile(
              motion: _gridMotion,
              identity: (group.key, '#heading'),
              tile: _groupHeading(group, groups, l10n, compact: true),
            ),
            body: () => SliverMainAxisGroup(
              slivers: [
                if (group.notes.isNotEmpty)
                  SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 340,
                          mainAxisExtent: NexDesktopNoteCard.height,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                    itemCount: group.notes.length,
                    findChildIndexCallback: (key) => key is ValueKey<String>
                        ? group.noteIndices[key.value]
                        : null,
                    addRepaintBoundaries: false,
                    itemBuilder: (context, i) {
                      final note = group.notes[i];
                      final card = NexDesktopNoteCard(
                        note: note,
                        strings: strings,
                        cardOutline: group.echoes.contains(note.id)
                            ? null
                            : _viewedOutline(note, NexRadius.md),
                        onTap: () => _tapNote(note),
                        selected: _selecting
                            ? _selected.contains(note.id)
                            : null,
                        ringing: widget.services.ringing.value.contains(
                          note.id,
                        ),
                      );
                      return _GridMotionTile(
                        motion: _gridMotion,
                        identity: (group.key, note.id),
                        tile: NexTapGuarded(
                          controller: _guard,
                          child: NoteContextMenu(
                            emoji: note.emoji,
                            onEmoji: (emoji) => unawaited(
                              widget.services.setNoteEmoji(note.id, emoji),
                            ),
                            key: ValueKey('menu-${note.id}'),
                            cardRadius: NexRadius.md,
                            entriesBuilder: (menuContext, width) =>
                                _holdEntries(note, menuContext, width),
                            onHold: _selecting ? () => _pickNote(note) : null,
                            child: card,
                          ),
                        ),
                      );
                    },
                  ),
                if (!group.complete)
                  SliverToBoxAdapter(
                    child: _GridMotionTile(
                      motion: _gridMotion,
                      identity: (group.key, '#more'),
                      tile: _shelfMore(group, l10n),
                    ),
                  ),
              ],
            ),
            tail: const SliverToBoxAdapter(
              child: SizedBox(height: NexSpacing.lg),
            ),
          ),
        ),
    ];
  }
}
