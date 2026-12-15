import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

enum HomeMenuAction { profile, vault, settings, layout }

PopupMenuEntry<HomeMenuAction> homeMenuDivider() =>
    NexMenuControls<HomeMenuAction>(
      height: NexSpacing.sm,
      child: Builder(
        builder: (context) => Divider(
          height: NexSpacing.sm,
          thickness: 0.5,
          indent: NexSpacing.md,
          endIndent: NexSpacing.md,
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.5),
        ),
      ),
    );
