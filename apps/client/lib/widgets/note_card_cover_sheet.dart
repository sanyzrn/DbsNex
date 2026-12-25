import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'nex_dialog.dart';
import 'tag_color_picker.dart';

/// Opened only from a timeline card's hold menu. The result distinguishes
/// dismissing the sheet from explicitly removing a previously saved cover.
Future<({NoteCardCover? cover})?> showNoteCardCover(
  BuildContext context,
  NoteCardCover? initial,
) => nexShowSheet<({NoteCardCover? cover})>(
  context: context,
  builder: (_) => NoteCardCoverSheet(initial: initial),
);

class NoteCardCoverSheet extends StatefulWidget {
  const NoteCardCoverSheet({super.key, required this.initial});

  final NoteCardCover? initial;

  @override
  State<NoteCardCoverSheet> createState() => _NoteCardCoverSheetState();
}

class _NoteCardCoverSheetState extends State<NoteCardCoverSheet> {
  late final _text = TextEditingController(text: widget.initial?.text);
  String? _background;
  String? _foreground;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scheme = Theme.of(context).colorScheme;
    _background ??= widget.initial?.background ?? _hex(scheme.primary);
    _foreground ??= widget.initial?.foreground ?? _hex(scheme.onPrimary);
  }

  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  NoteCardCover get _cover => NoteCardCover(
    background: _background!,
    foreground: _foreground!,
    text: _text.text,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(bool background) async {
    final current = background ? _background! : _foreground!;
    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    final result = await TagColorPicker.show(
      context,
      initial: current,
      title: background
          ? l10n.noteCardCoverBackground
          : l10n.noteCardCoverTextColor,
      defaultColor: nexParseTagColor(current),
    );
    if (!mounted || result == null || result.color == null) return;
    setState(() {
      if (background) {
        _background = result.color;
      } else {
        _foreground = result.color;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md,
        MediaQuery.viewInsetsOf(context).bottom + NexSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.noteCardCover, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.md),
          _ColorChoice(
            label: l10n.noteCardCoverBackground,
            hex: _background!,
            onTap: () => _pick(true),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexAutoDirection(
            controller: _text,
            builder: (_, direction) => TextField(
              key: const ValueKey('cover-text'),
              controller: _text,
              textDirection: direction,
              maxLength: NoteCardCover.maxCharacters,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textInputAction: TextInputAction.done,
              buildCounter:
                  (
                    context, {
                    required currentLength,
                    required isFocused,
                    required maxLength,
                  }) => Text(
                    nexDigits(
                      '$currentLength/$maxLength',
                      persian: l10n.localeName == 'fa',
                    ),
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.bodySmall,
                  ),
              decoration: InputDecoration(labelText: l10n.noteCardCoverText),
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          _ColorChoice(
            label: l10n.noteCardCoverTextColor,
            hex: _foreground!,
            onTap: () => _pick(false),
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton(
            onPressed: () => Navigator.pop(context, (cover: _cover)),
            child: Text(l10n.save),
          ),
          if (widget.initial != null)
            TextButton(
              onPressed: () => Navigator.pop<({NoteCardCover? cover})>(
                context,
                (cover: null),
              ),
              child: Text(l10n.noteCardCoverRemove),
            ),
        ],
      ),
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.label,
    required this.hex,
    required this.onTap,
  });

  final String label;
  final String hex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
    // The global filled-button theme also colors tonal buttons. Keep these
    // secondary choices quiet so Save remains the only primary action.
    style: FilledButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
    ),
    onPressed: onTap,
    child: Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: nexParseTagColor(hex),
            shape: BoxShape.circle,
            border: Border.all(color: Theme.of(context).colorScheme.outline),
          ),
          child: const SizedBox.square(dimension: NexSpacing.lg),
        ),
        const SizedBox(width: NexSpacing.sm),
        Expanded(child: Text(label)),
        Text(hex, textDirection: TextDirection.ltr),
      ],
    ),
  );
}
