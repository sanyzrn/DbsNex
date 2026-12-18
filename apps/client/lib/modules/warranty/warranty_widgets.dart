import 'dart:async';

import 'editor_checkpoint.dart';
import 'warranty_repository.dart';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'warranty_fields.dart';
import 'warranty_logic.dart';
import 'warranty_models.dart';
import 'warranty_parse.dart';
import 'warranty_strings.dart';

part 'warranty_widgets_more.dart';

/// The rows and sections of the warranties screen, kept apart so the
/// screen file stays about flow and storage. Every date a person reads is
/// shown on their saved calendar (Jalali for a Persian reader) through
/// the shared label; nothing is scheduled.

/// A section of the list: heading and rows under it.
class WarrantySection extends StatelessWidget {
  const WarrantySection({
    super.key,
    required this.icon,
    required this.title,
    required this.records,
    required this.onOpen,
    this.note,
  });

  final IconData icon;
  final String title;
  final List<ModuleRecord> records;
  final void Function(ModuleRecord) onOpen;

  /// A short count beside the heading, so a section says how much is in it
  /// before the person scrolls.
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      NexShelfHeading(icon: icon, title: title, note: note),
      const SizedBox(height: NexSpacing.sm),
      for (final record in records)
        WarrantyRow(
          key: ValueKey('warranty-row-${record.id}'),
          record: record,
          onOpen: () => onOpen(record),
        ),
      const SizedBox(height: NexSpacing.md),
    ],
  );
}

/// One purchase in the list: the product big enough to read, who made it
/// or which company covers it, its status in words beside the end date,
/// and the days its cover has left — or the days since it ended.
class WarrantyRow extends StatelessWidget {
  const WarrantyRow({super.key, required this.record, required this.onOpen});

  final ModuleRecord record;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = warrantyStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = record.body;
    final product = WarrantyModels.readString(body, 'product');
    final brand = WarrantyModels.readString(body, 'brand');
    final company = WarrantyModels.readString(body, 'company');
    final end = WarrantyModels.readDate(body, 'coverageEnd');
    final now = DateTime.now();
    // A missing or unreadable end is "date unavailable", never expired:
    // its own glyph, its own words.
    final status = end == null ? null : WarrantyLogic.statusOf(end, now);
    final statusIcon = end == null
        ? Icons.help_outline
        : status!.expired
        ? Icons.event_busy_outlined
        : status.expiring
        ? Icons.schedule_outlined
        : Icons.verified_outlined;
    final hue = end == null
        ? NexHue.slate
        : status!.expired
        ? NexHue.slate
        : status.expiring
        ? NexHue.amber
        : NexHue.teal;
    final accent = hue.of(theme.brightness);
    // The status is written out, not left to colour alone: a person who
    // cannot tell teal from amber or slate still reads the word, and the
    // leading glyph has its own shape for each state.
    final statusLabel = end == null
        ? strings(context, 'unknownDate')
        : status!.expired
        ? strings(context, 'statusExpired')
        : status.expiring
        ? strings(context, 'statusExpiring')
        : strings(context, 'statusActive');
    final expiringNow = end != null && status!.expiring && !status.expired;

    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.xs),
      child: ListTile(
        onTap: onOpen,
        leading: NexIconTile(statusIcon, color: accent),
        title: Text(
          product,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: NexSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (brand.isNotEmpty || company.isNotEmpty)
                Text(
                  brand.isNotEmpty ? brand : company,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              Wrap(
                spacing: NexSpacing.sm,
                runSpacing: NexSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  WarrantyStatusBadge(
                    key: ValueKey('warranty-status-${record.id}'),
                    label: statusLabel,
                    color: accent,
                  ),
                  if (end != null) WarrantyDateText(end: end),
                  if (end != null)
                    Text(
                      WarrantyFields.remaining(context, end, now),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: expiringNow
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                        fontWeight: expiringNow ? FontWeight.w600 : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A soft capsule naming the cover's state — Active, Expiring soon or
/// Expired. The tint matches the row's icon; the word carries the meaning
/// on its own, so colour is never the only signal.
class WarrantyStatusBadge extends StatelessWidget {
  const WarrantyStatusBadge({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(NexRadius.sm),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: NexSpacing.sm,
          vertical: NexSpacing.xs,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// One archived purchase, one tap from coming back.
class WarrantyArchivedRow extends StatelessWidget {
  const WarrantyArchivedRow({
    super.key,
    required this.record,
    required this.onUnarchive,
    required this.onOpen,
  });

  final ModuleRecord record;
  final VoidCallback onUnarchive;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onOpen,
      leading: NexIconTile(
        Icons.inventory_2_outlined,
        color: NexHue.slate.of(theme.brightness),
      ),
      title: Text(
        WarrantyModels.readString(record.body, 'product'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: TextButton(
        key: ValueKey('warranty-unarchive-${record.id}'),
        onPressed: onUnarchive,
        child: Text(warrantyStrings(context, 'unarchive')),
      ),
    );
  }
}

/// A coverage-end day on the person's saved calendar — Jalali for a
/// Persian reader — in the interface's digits, named so the date cannot be
/// mistaken for a purchase day.
class WarrantyDateText extends StatelessWidget {
  const WarrantyDateText({super.key, required this.end});

  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      warrantyStrings(context, 'endsOn', {
        'date': WarrantyFields.dayLabel(context, end),
      }),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurface,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

/// The small sheet a claim or service note is written in: the person's
/// own words, dated on save. No outcome is presumed.
