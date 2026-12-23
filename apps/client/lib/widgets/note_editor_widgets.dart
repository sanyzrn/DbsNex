part of 'note_editor_sheet.dart';

/// "Edited by AI — Undo", over the field it changed.
class _UndoBar extends StatelessWidget {
  const _UndoBar({required this.onUndo});

  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.only(
        start: NexSpacing.md,
        end: NexSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              l10n.aiEditApplied,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton(onPressed: onUndo, child: Text(l10n.aiEditUndo)),
        ],
      ),
    );
  }
}

/// The edits a model can make, as one row of chips scrolling sideways.
///
/// Full screen reveals the same tray on demand to leave room for the note.
class _AiActions extends StatelessWidget {
  const _AiActions({
    required this.running,
    required this.enabled,
    required this.onPick,
  });

  final NexRewriteStyle? running;
  final bool enabled;
  final ValueChanged<NexRewriteStyle> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.aiEditTools,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: NexSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final style in NexRewriteStyle.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
                  child: _styleChip(context, l10n, style),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _styleChip(
    BuildContext context,
    AppLocalizations l10n,
    NexRewriteStyle style,
  ) {
    final busy = running == style;
    // One at a time: avoid two rewrites racing for the field.
    final onTap = !enabled || running != null ? null : () => onPick(style);
    return NexPress(
      key: ValueKey(style),
      enabled: onTap != null,
      child: AnimatedScale(
        scale: busy ? 1.035 : 1,
        duration: NexMotion.of(context, NexMotion.standard),
        curve: NexMotion.curve,
        child: ActionChip(
          avatar: AnimatedSwitcher(
            duration: NexMotion.of(context, NexMotion.fast),
            child: busy
                ? _busySpinner(context, 14)
                : Icon(
                    _icon(style),
                    size: 18,
                    key: const ValueKey('style-icon'),
                  ),
          ),
          label: Text(_label(l10n, style)),
          onPressed: onTap,
        ),
      ),
    );
  }

  static String _label(AppLocalizations l10n, NexRewriteStyle style) =>
      switch (style) {
        NexRewriteStyle.autoStyle => l10n.aiEditAutoStyle,
        NexRewriteStyle.fix => l10n.aiEditFix,
        NexRewriteStyle.formal => l10n.aiEditFormal,
        NexRewriteStyle.friendly => l10n.aiEditFriendly,
        NexRewriteStyle.concise => l10n.aiEditConcise,
        NexRewriteStyle.simple => l10n.aiEditSimple,
      };

  static IconData _icon(NexRewriteStyle style) => switch (style) {
    NexRewriteStyle.autoStyle => Icons.auto_fix_high_outlined,
    NexRewriteStyle.fix => Icons.spellcheck,
    NexRewriteStyle.formal => Icons.work_outline,
    NexRewriteStyle.friendly => Icons.chat_bubble_outline,
    NexRewriteStyle.concise => Icons.compress,
    NexRewriteStyle.simple => Icons.wb_sunny_outlined,
  };
}

Widget _busySpinner(BuildContext context, double size, {Key? key}) =>
    SizedBox.square(
      key: key,
      dimension: size,
      child: CircularProgressIndicator(
        value: MediaQuery.disableAnimationsOf(context) ? 0.5 : null,
        strokeWidth: 2,
      ),
    );
