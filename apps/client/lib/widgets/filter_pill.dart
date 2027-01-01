import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

class NexFilterPill extends StatelessWidget {
  const NexFilterPill({
    super.key,
    required this.label,
    required this.icon,
    required this.picked,
    required this.onTap,
    this.master = false,
    this.tint,
    this.compact = false,
  });

  final Color? tint;
  final String label;
  final IconData icon;
  final bool picked, master, compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = picked ? tint ?? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      checked: picked,
      enabled: onTap != null,
      child: Material(
        color: picked
            ? Color.alphaBlend(ink.withValues(alpha: .12), colors.surface)
            : colors.surface,
        shape: StadiumBorder(
          side: BorderSide(color: picked ? ink : colors.outlineVariant),
        ),
        animationDuration: NexMotion.of(context, NexMotion.standard),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: nexMinTapTarget),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tint != null
                    ? NexSpacing.sm
                    : compact
                    ? NexSpacing.md
                    : NexSpacing.lg,
                vertical: NexSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (master) ...[
                    Icon(
                      picked
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 20,
                      color: ink,
                    ),
                    const SizedBox(width: NexSpacing.sm),
                  ],
                  if (tint == null)
                    Icon(icon, size: compact ? 18 : 20, color: ink)
                  else
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: ink.withValues(alpha: .09),
                      child: Icon(icon, size: 20, color: ink),
                    ),
                  const SizedBox(width: NexSpacing.sm),
                  Flexible(
                    fit: tint == null ? FlexFit.loose : FlexFit.tight,
                    child: Text(
                      label,
                      style: compact
                          ? theme.textTheme.labelLarge
                          : theme.textTheme.bodyMedium,
                    ),
                  ),
                  if (tint != null) ...[
                    const SizedBox(width: NexSpacing.xs),
                    Icon(
                      picked
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 20,
                      color: picked ? ink : colors.outline,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
