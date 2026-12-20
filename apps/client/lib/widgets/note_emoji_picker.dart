import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'nex_dialog.dart';

class NoteEmojiStrip extends StatelessWidget {
  const NoteEmojiStrip({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onMore,
  });

  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainerHigh,
      elevation: 3,
      child: SizedBox(
        height: nexMinTapTarget,
        child: Row(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = (box.maxWidth / NoteEmoji.quick.length).clamp(
                    42.0,
                    nexMinTapTarget,
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final emoji in NoteEmoji.quick)
                          SizedBox(
                            width: width,
                            height: nexMinTapTarget,
                            child: _Choice(
                              key: ValueKey('note-emoji-quick-$emoji'),
                              emoji: emoji,
                              selected: emoji == selected,
                              onSelect: onSelect,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            IconButton(
              constraints: const BoxConstraints.tightFor(
                width: nexMinTapTarget,
              ),
              key: const ValueKey('note-emoji-more'),
              tooltip: AppLocalizations.of(context).noteEmojiMore,
              onPressed: onMore,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
              style: IconButton.styleFrom(
                backgroundColor: colors.onSurface.withValues(alpha: .08),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dismissal cancels. Returning the current mark toggles it off.
Future<String?> showNoteEmojiPicker(BuildContext context, String? current) =>
    nexShowSheet<String>(
      context: context,
      swipeToClose: true,
      builder: (context) {
        final l = AppLocalizations.of(context);
        final theme = Theme.of(context);
        return SizedBox(
          height: MediaQuery.sizeOf(context).height * .58,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.noteEmoji,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (current != null)
                        Flexible(
                          child: TextButton.icon(
                            onPressed: () => Navigator.pop(context, current),
                            icon: Text(current),
                            label: Text(l.noteEmojiRemove),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    NexSpacing.sm,
                    NexSpacing.md,
                    NexSpacing.sm,
                  ),
                  child: Text(
                    l.noteEmojiPriority,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: NexSpacing.sm,
                  vertical: NexSpacing.sm,
                ),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) => SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount:
                          (constraints.crossAxisExtent ~/ nexMinTapTarget)
                              .clamp(1, 10),
                      mainAxisExtent: nexMinTapTarget,
                    ),
                    itemCount: NoteEmoji.all.length,
                    itemBuilder: (context, index) {
                      final emoji = NoteEmoji.all[index];
                      return _Choice(
                        key: ValueKey('note-emoji-pick-$emoji'),
                        emoji: emoji,
                        selected: emoji == current,
                        onSelect: (value) => Navigator.pop(context, value),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.emoji,
    required this.selected,
    required this.onSelect,
  });
  final String emoji;
  final bool selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onSelect(emoji),
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
            ),
            child: SizedBox.square(
              dimension: 40,
              child: Center(
                child: Text(
                  emoji,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(fontSize: 24, height: 1.15),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
