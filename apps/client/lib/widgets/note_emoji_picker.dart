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
    this.progress = 0,
  });

  static final _columns = NoteEmoji.quick.length + 1;
  static final width = _columns * nexMinTapTarget;
  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onMore;
  final double progress;

  Widget _choice(String emoji) => _Choice(
    key: ValueKey('note-emoji-${progress == 0 ? 'quick' : 'pick'}-$emoji'),
    emoji: emoji,
    selected: emoji == selected,
    onSelect: onSelect,
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rows = (NoteEmoji.all.length / _columns).ceil();
    final height = nexMinTapTarget * (1 + (rows - 1) * progress);
    return Material(
      borderRadius: BorderRadius.circular(
        NexRadius.pill + (NexRadius.lg - NexRadius.pill) * progress,
      ),
      animationDuration: Duration.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainerHigh,
      child: SizedBox(
        width: width,
        height: height,
        child: SingleChildScrollView(
          primary: false,
          physics: progress == 1 ? null : const NeverScrollableScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: nexMinTapTarget,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final emoji in NoteEmoji.quick)
                      Expanded(child: _choice(emoji)),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (progress < 1)
                            Opacity(
                              opacity: 1 - progress,
                              child: IconButton(
                                key: const ValueKey('note-emoji-more'),
                                tooltip: AppLocalizations.of(context)
                                    .noteEmojiMore,
                                onPressed: onMore,
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: colors.onSurface.withValues(
                                    alpha: .08,
                                  ),
                                ),
                              ),
                            ),
                          if (progress > 0)
                            _appear(0, _choice(NoteEmoji.all[_columns - 1])),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (progress > 0)
                for (var row = 1; row < rows; row++)
                  _appear(
                    row / rows,
                    SizedBox(
                      height: nexMinTapTarget,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final emoji
                              in NoteEmoji.all
                                  .skip(row * _columns)
                                  .take(_columns))
                            Expanded(child: _choice(emoji)),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _appear(double start, Widget child) {
    final t = Interval(start, 1, curve: NexMotion.curve).transform(progress);
    return IgnorePointer(
      ignoring: progress < 1,
      child: Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 10),
          child: child,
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
    final colors = Theme.of(context).colorScheme;
    final useInk =
        selected &&
        (MediaQuery.highContrastOf(context) ||
            nexContrastRatio(colors.primary, colors.surfaceContainerHigh) < 3 ||
            nexContrastRatio(colors.primary, colors.onPrimary) < 3);
    final accent = useInk ? colors.onSurface : colors.primary;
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
            child: SizedBox.square(
              dimension: 40,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (selected)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: .14),
                          border: Border.all(color: accent, width: 1.5),
                        ),
                      ),
                    ),
                  Text(
                    widget.emoji,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontSize: 24, height: 1.15),
                  ),
                  if (selected)
                    PositionedDirectional(
                      end: -1,
                      bottom: -1,
                      child: ExcludeSemantics(
                        child: DecoratedBox(
                          key: const ValueKey('note-mark-selected'),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: useInk ? colors.surface : colors.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
