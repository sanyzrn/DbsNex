import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
// NoteType arrives through nex_data, which re-exports nex_core — importing
// both is what `unnecessary_import` is for.
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../platform/timeline_shelves.dart';

/// Content and shortcuts for Nex's Android home-screen widgets.
class WidgetSettingsScreen extends StatefulWidget {
  const WidgetSettingsScreen({
    super.key,
    required this.preferences,
    required this.services,
  });

  final NexPreferences preferences;
  final NexServices services;

  @override
  State<WidgetSettingsScreen> createState() => _WidgetSettingsScreenState();
}

class _WidgetSettingsScreenState extends State<WidgetSettingsScreen> {
  /// Null until the read comes back, which is not the same as "no tags" —
  /// the same distinction the tag manager draws, and for the same reason.
  List<TagUsage>? _tags;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final tags = await widget.services.tagUsage();
    if (!mounted) return;
    setState(() => _tags = tags);
  }

  /// One tag on or off, leaving the rest alone.
  ///
  /// No "all tags selected means no filter" rule here, unlike the kinds
  /// above: the kinds are a closed set this app defines, so selecting every
  /// one of them is genuinely the same as selecting none. Tags are the user's
  /// own and a new one appears whenever they make it — somebody who has
  /// deliberately ticked all four of their tags has said something different
  /// from "whatever I happen to have".
  /// Writes run one after another.
  ///
  /// Each chip reads the stored selection, changes one item and writes the
  /// result back, so two quick taps that overlap at the await would both read
  /// the same old set and the second write would silently drop the first.
  Future<void> _writes = Future<void>.value();

  Future<void> _queue(Future<void> Function() write) {
    final next = _writes.then((_) => write());
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> _setTypes(Set<String> types) =>
      _queue(() => widget.preferences.setWidgetTypes(types));

  Future<void> _setTags(Map<String, String> tags) =>
      _queue(() => widget.preferences.setWidgetTags(tags));

  Future<void> _toggleTag(Tag tag) => _queue(() async {
    final tags = Map<String, String>.from(widget.preferences.widgetTags);
    if (tags.remove(tag.id) == null) tags[tag.id] = tag.name;
    await widget.preferences.setWidgetTags(tags);
  });

  Future<void> _toggle(NoteType type) => _queue(() async {
    final types = widget.preferences.widgetTypes;
    final wire = type.wireName;
    final next = types.contains(wire)
        ? (types.toSet()..remove(wire))
        : (types.toSet()..add(wire));
    // Every kind selected is the same picture as none selected, and "none"
    // is the encoding that means "no filter" — so the last one being turned
    // on clears the filter rather than storing a list of everything, which
    // would silently stop including a note type added later.
    await widget.preferences.setWidgetTypes(
      next.length == NoteType.values.length ? const {} : next,
    );
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.widgetSettingsTitle)),
      body: AnimatedBuilder(
        animation: widget.preferences,
        builder: (context, _) {
          final types = widget.preferences.widgetTypes;
          final tags = widget.preferences.widgetTags;
          return NexScrollFrame(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.lg + nexBottomInset(context),
              ),
              children: [
                Text(
                  l10n.widgetSettingsIntro,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                // Each question on a card of its own, the way every settings
                // page groups what belongs together.
                _Panel(
                  icon: Icons.category_outlined,
                  title: l10n.widgetSettingsKinds,
                  child: Wrap(
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.sm,
                    children: [
                      // "Everything" is a chip like the others rather than a
                      // switch above them: it is one of the answers to the same
                      // question, and it is the one most people want.
                      FilterChip(
                        label: Text(l10n.widgetSettingsEverything),
                        selected: types.isEmpty,
                        onSelected: (_) => unawaited(_setTypes(const {})),
                      ),
                      for (final type in NoteType.values)
                        FilterChip(
                          label: Text(
                            nexNoteTypeFilterLabel(l10n, type.wireName),
                          ),
                          selected: types.contains(type.wireName),
                          onSelected: (_) => unawaited(_toggle(type)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                _Panel(
                  icon: Icons.label_outline,
                  title: l10n.widgetSettingsTag,
                  child: _tags == null
                      ? const Center(child: CircularProgressIndicator())
                      : _tags!.isEmpty
                      ? Text(
                          l10n.widgetSettingsNoTags,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      : Wrap(
                          spacing: NexSpacing.sm,
                          runSpacing: NexSpacing.sm,
                          children: [
                            FilterChip(
                              label: Text(l10n.widgetSettingsAnyTag),
                              selected: tags.isEmpty,
                              onSelected: (_) => unawaited(_setTags(const {})),
                            ),
                            for (final usage in _tags!)
                              FilterChip(
                                avatar: usage.tag.color == null
                                    ? null
                                    : CircleAvatar(
                                        backgroundColor: nexParseTagColor(
                                          usage.tag.color,
                                        ),
                                        radius: 6,
                                      ),
                                label: Text(usage.tag.name),
                                selected: tags.containsKey(usage.tag.id),
                                // Each chip is its own on and off, the way the kinds
                                // above already are: tapping a chosen tag drops it,
                                // and dropping the last one is the same as "Any".
                                onSelected: (_) =>
                                    unawaited(_toggleTag(usage.tag)),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: NexSpacing.sm),
                _Panel(
                  padded: false,
                  child: Column(
                    children: [
                      NexSwitchTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: NexSpacing.md,
                          vertical: NexSpacing.xs,
                        ),
                        secondary: const Icon(Icons.push_pin_outlined),
                        title: Text(l10n.widgetSettingsPinnedFirst),
                        subtitle: Text(l10n.widgetSettingsPinnedFirstHint),
                        value: widget.preferences.widgetPinnedFirst,
                        onChanged: (value) => unawaited(
                          widget.preferences.setWidgetPinnedFirst(value),
                        ),
                      ),
                      // Only under a lock that is actually on. With no lock there is
                      // no state for this to describe, and a switch that cannot mean
                      // anything still has to be read before it can be dismissed.
                      if (widget.preferences.appLockEnabled) ...[
                        const Divider(height: 1),
                        NexSwitchTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: NexSpacing.md,
                            vertical: NexSpacing.xs,
                          ),
                          secondary: const Icon(Icons.lock_outline),
                          title: Text(l10n.widgetSettingsWhenLocked),
                          subtitle: Text(l10n.widgetSettingsWhenLockedHint),
                          value: widget.preferences.widgetShowWhenLocked,
                          onChanged: (value) => unawaited(
                            widget.preferences.setWidgetShowWhenLocked(value),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                Text(
                  l10n.widgetSettingsScanNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (Platform.isAndroid) ...[
                  const SizedBox(height: NexSpacing.md),
                  _Panel(
                    icon: Icons.bolt_outlined,
                    title: l10n.widgetSettingsCapturePair,
                    child: Wrap(
                      spacing: NexSpacing.sm,
                      runSpacing: NexSpacing.sm,
                      children: [
                        for (final (mode, type) in const [
                          (CaptureShortcut.voice, NoteType.voice),
                          (CaptureShortcut.camera, NoteType.photo),
                          (CaptureShortcut.checklist, NoteType.checklist),
                        ])
                          ChoiceChip(
                            label: Text(
                              nexNoteTypeFilterLabel(l10n, type.wireName),
                            ),
                            selected:
                                widget.preferences.captureWidgetSecondary ==
                                mode,
                            onSelected: (selected) {
                              if (selected) {
                                unawaited(
                                  widget.preferences.setCaptureWidgetSecondary(
                                    mode,
                                  ),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  _Panel(
                    padded: false,
                    child: NexSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: NexSpacing.md,
                        vertical: NexSpacing.xs,
                      ),
                      secondary: const Icon(Icons.event_note_outlined),
                      title: Text(l10n.widgetSettingsPlanTitles),
                      subtitle: Text(l10n.widgetSettingsPlanTitlesHint),
                      value: widget.preferences.planWidgetShowTitles,
                      onChanged: (value) => unawaited(
                        widget.preferences.setPlanWidgetShowTitles(value),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One group of the page on a rounded card, with its question as a heading.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.icon,
    this.title,
    this.padded = true,
  });

  final Widget child;
  final IconData? icon;
  final String? title;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = this.title;
    return NexSurface(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padded ? const EdgeInsets.all(NexSpacing.md) : EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: scheme.primary),
                    const SizedBox(width: NexSpacing.sm),
                  ],
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleSmall),
                  ),
                ],
              ),
              const SizedBox(height: NexSpacing.sm),
            ],
            child,
          ],
        ),
      ),
    );
  }
}
