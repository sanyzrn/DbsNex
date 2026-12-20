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
      shadowColor: nexMenuShadow,
      elevation: nexMenuElevation,
      child: SizedBox(
        width: (NoteEmoji.quick.length + 1) * nexMinTapTarget,
        height: nexMinTapTarget,
        child: Row(
          children: [
            for (final emoji in NoteEmoji.quick)
              Expanded(
                child: _Choice(
                  key: ValueKey('note-emoji-quick-$emoji'),
                  emoji: emoji,
                  selected: emoji == selected,
                  onSelect: onSelect,
                ),
              ),
            Expanded(
              child: IconButton(
                key: const ValueKey('note-emoji-more'),
                tooltip: AppLocalizations.of(context).noteEmojiMore,
                onPressed: onMore,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: colors.onSurface.withValues(alpha: .08),
                ),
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
      builder: (context) => _Palette(current: current),
    );

class _Palette extends StatefulWidget {
  const _Palette({required this.current});
  final String? current;

  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  bool _closing = false;

  void _pick(String emoji) {
    if (_closing || ModalRoute.of(context)?.isCurrent == false) return;
    _closing = true;
    nexTick();
    Navigator.pop(context, emoji);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final current = widget.current;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? null
        : ModalRoute.of(context)?.animation;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        0,
        NexSpacing.md,
        NexSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.noteEmoji, style: theme.textTheme.titleMedium),
              ),
              if (current != null)
                Flexible(
                  child: TextButton.icon(
                    onPressed: () => _pick(current),
                    icon: Text(current),
                    label: Text(l.noteEmojiRemove),
                  ),
                ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final columns = (bounds.maxWidth ~/ nexMinTapTarget).clamp(
                  1,
                  5,
                );
                final rows = (NoteEmoji.all.length / columns).ceil();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var row = 0; row < rows; row++)
                      _reveal(
                        motion,
                        row / rows,
                        SizedBox(
                          height: nexMinTapTarget + NexSpacing.xs,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final emoji
                                  in NoteEmoji.all
                                      .skip(row * columns)
                                      .take(columns))
                                Expanded(
                                  child: _Choice(
                                    key: ValueKey('note-emoji-pick-$emoji'),
                                    emoji: emoji,
                                    selected: emoji == current,
                                    onSelect: _pick,
                                  ),
                                ),
                              if (row == rows - 1 &&
                                  NoteEmoji.all.length % columns != 0)
                                Spacer(
                                  flex:
                                      columns - NoteEmoji.all.length % columns,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          Text(
            l.noteEmojiPriority,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // Follow the sheet's own progress, including when swiping it down.
  Widget _reveal(Animation<double>? motion, double position, Widget row) {
    if (motion == null) return row;
    final progress = motion.drive(
      CurveTween(
        curve: Interval(.08 + position * .32, 1, curve: NexMotion.curve),
      ),
    );
    return FadeTransition(
      opacity: progress,
      child: SlideTransition(
        position: progress.drive(
          Tween(begin: const Offset(0, .24), end: Offset.zero),
        ),
        child: row,
      ),
    );
  }
}

class _Choice extends StatefulWidget {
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
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  bool _pressed = false;
  bool _picked = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        customBorder: const CircleBorder(),
        onHighlightChanged: (down) => setState(() => _pressed = down),
        onTap: () {
          if (_picked) return;
          setState(() => _picked = true);
          widget.onSelect(widget.emoji);
        },
        child: Center(
          child: AnimatedScale(
            duration: NexMotion.of(context, NexMotion.fast),
            curve: NexMotion.curve,
            scale: _picked
                ? (selected ? .65 : 1.16)
                : _pressed
                ? .88
                : 1,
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
                    widget.emoji,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontSize: 24, height: 1.15),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
