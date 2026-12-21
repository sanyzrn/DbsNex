part of 'journals_home.dart';

/// One quiet figure of the journals' front row.
class _JournalsStatTile extends StatelessWidget {
  const _JournalsStatTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.labelKey,
  });

  final String label;
  final IconData icon;
  final String value;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: ValueKey('journals-stat-$labelKey'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: NexSpacing.sm,
        vertical: NexSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
