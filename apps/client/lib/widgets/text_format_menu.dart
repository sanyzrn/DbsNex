import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'nex_dialog.dart';

enum NexFormatCommand { bold, italic, mono, strikethrough, quote, link, clear }

/// Localized label for a [NexFormatCommand], shared across all text editors
/// and contextual selection menus so command names never drift.
String nexFormatCommandLabel(AppLocalizations l10n, NexFormatCommand command) =>
    switch (command) {
      NexFormatCommand.bold => l10n.formatBold,
      NexFormatCommand.italic => l10n.formatItalic,
      NexFormatCommand.mono => l10n.formatMono,
      NexFormatCommand.strikethrough => l10n.formatStrikethrough,
      NexFormatCommand.quote => l10n.formatQuote,
      NexFormatCommand.link => l10n.formatLink,
      NexFormatCommand.clear => l10n.formatClear,
    };

/// The glyph a format command is known by, shared by every menu that offers
/// one. Icons carry the command in a narrow overflow menu where a full label
/// would not fit; the label stays beside it in the app's menu rows.
IconData nexFormatCommandIcon(NexFormatCommand command) => switch (command) {
  NexFormatCommand.bold => Icons.format_bold,
  NexFormatCommand.italic => Icons.format_italic,
  NexFormatCommand.mono => Icons.code,
  NexFormatCommand.strikethrough => Icons.format_strikethrough,
  NexFormatCommand.quote => Icons.format_quote,
  NexFormatCommand.link => Icons.link,
  NexFormatCommand.clear => Icons.format_clear,
};

/// Builds the seven formatting [ContextMenuButtonItem]s in canonical order so
/// native `TextField`s and `NexParagraphEditor` offer identical selection menus.
List<ContextMenuButtonItem> nexFormatMenuItems(
  AppLocalizations l10n, {
  required void Function(NexFormatCommand command) onCommand,
}) => [
  for (final command in NexFormatCommand.values)
    ContextMenuButtonItem(
      label: nexFormatCommandLabel(l10n, command),
      onPressed: () => onCommand(command),
    ),
];

/// The formatting half of a text field's own selection menu.
///
/// Bold, italic and the rest arrive where a phone already puts Cut and Copy —
/// the floating menu that appears over a selection — rather than on a toolbar
/// nailed above the keyboard. That is where the platform teaches people to
/// look for things done *to a selection*, and it costs the capture sheet no
/// vertical space, which matters in a sheet whose whole point is a text field
/// and nothing else.
///
/// The buttons are appended to the platform's own editing commands — Cut,
/// Copy, Paste, Select all — and never substituted for them. A text field
/// without those is a broken text field, whatever else is on the menu.
///
/// What is dropped is everything *other apps* put there — see
/// [nexOwnMenuItems], which is where that rule lives now, so that every
/// selection in the app gets it rather than these two fields alone.
///
/// [host] is the surface the field lives on, not the menu. The menu's own
/// context dies with the menu, and asking for a link's address outlives it.
EditableTextContextMenuBuilder nexFormatContextMenuBuilder(
  BuildContext host, {
  bool Function()? formatting,
  ContextMenuButtonItem? Function(EditableTextState)? imagePaste,
}) {
  return (BuildContext context, EditableTextState state) {
    final l10n = AppLocalizations.of(context);
    // One rule, in the design system, for every menu in the app. It used to
    // be written out here, which meant it applied to the two fields with a
    // menu of their own and to nothing else — see [nexOwnMenuItems].
    final items = nexOwnMenuItems(state.contextMenuButtonItems);
    if (imagePaste?.call(state) case final paste?) {
      final slot = items.indexWhere(
        (item) => item.type == ContextMenuButtonType.paste,
      );
      if (slot < 0) {
        items.insert(0, paste);
      } else {
        items[slot] = paste;
      }
    }
    final selection = state.textEditingValue.selection;

    // Everything here acts on a selection. With nothing selected the menu is
    // the platform's own — offering "Bold" for a caret would be offering to
    // embolden nothing.
    final controller = state.widget.controller;
    bool canFormat() =>
        state.mounted &&
        !state.widget.readOnly &&
        identical(state.widget.controller, controller);

    if ((formatting?.call() ?? true) &&
        canFormat() &&
        selection.isValid &&
        !selection.isCollapsed) {
      void write(NexFormattedText result) {
        if (!canFormat()) return;
        state.userUpdateTextEditingValue(
          TextEditingValue(
            text: result.text,
            selection: TextSelection(
              baseOffset: result.start,
              extentOffset: result.end,
            ),
          ),
          SelectionChangedCause.toolbar,
        );
      }

      void apply(NexFormattedText Function(String, int, int) edit) {
        final value = state.textEditingValue;
        final where = value.selection;
        if (!where.isValid || where.isCollapsed) return;
        write(edit(value.text, where.start, where.end));
        state.hideToolbar();
      }

      items.addAll(
        nexFormatMenuItems(
          l10n,
          onCommand: (command) async {
            if (!canFormat()) return;
            switch (command) {
              case NexFormatCommand.bold:
                apply(
                  (text, start, end) => NexTextFormatting.toggleInline(
                    text,
                    start,
                    end,
                    NexInlineFormat.bold,
                  ),
                );
              case NexFormatCommand.italic:
                apply(
                  (text, start, end) => NexTextFormatting.toggleInline(
                    text,
                    start,
                    end,
                    NexInlineFormat.italic,
                  ),
                );
              case NexFormatCommand.mono:
                apply(
                  (text, start, end) => NexTextFormatting.toggleInline(
                    text,
                    start,
                    end,
                    NexInlineFormat.mono,
                  ),
                );
              case NexFormatCommand.strikethrough:
                apply(
                  (text, start, end) => NexTextFormatting.toggleInline(
                    text,
                    start,
                    end,
                    NexInlineFormat.strikethrough,
                  ),
                );
              case NexFormatCommand.quote:
                apply(NexTextFormatting.toggleQuote);
              case NexFormatCommand.link:
                // Read the selection before the dialog, not after: opening one
                // takes the focus off the field, and where the selection is by
                // the time an answer comes back is not this code's business.
                final value = state.textEditingValue;
                final where = value.selection;
                state.hideToolbar();
                final url = await nexAskForLinkUrl(host);
                if (!canFormat() ||
                    !host.mounted ||
                    ModalRoute.of(host)?.isCurrent == false) {
                  return;
                }
                state.widget.focusNode.requestFocus();
                if (url == null ||
                    url.isEmpty ||
                    controller.text != value.text) {
                  return;
                }
                write(
                  NexTextFormatting.link(
                    value.text,
                    where.start,
                    where.end,
                    url,
                  ),
                );
              case NexFormatCommand.clear:
                apply(NexTextFormatting.clear);
            }
          },
        ),
      );
    }

    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: items,
    );
  };
}

/// Asks where a link should point. Null when the question was dismissed.
///
/// Shared by the selection menu and the editor's formatting menu: both put a
/// link on a selection, and there is one question to ask.
Future<String?> nexAskForLinkUrl(BuildContext context) async {
  ModalRoute<Object?>? route;
  final answer = await nexShowDialog<String>(
    context: context,
    builder: (dialogContext) {
      route = ModalRoute.of(dialogContext);
      return const _LinkDialog();
    },
  );
  // Navigator.push resolves at pop, while the input is still on screen for
  // the reverse transition. Hand focus back only after that input is gone.
  await route?.completed;
  return answer?.trim();
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog();

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final _controller = TextEditingController();
  bool _closing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish([String? value]) {
    if (_closing) return;
    _closing = true;
    FocusScope.of(context).unfocus();
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NexAlertDialog(
      title: Text(l10n.addLink),
      content: NexDialogBody(
        child: TextField(
          controller: _controller,
          selectionWidthStyle: BoxWidthStyle.tight,
          contextMenuBuilder: nexReadingMenu,
          autofocus: true,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          // A URL is left to right in every language, including in an
          // interface that is not.
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l10n.linkAddress),
          onSubmitted: _finish,
        ),
      ),
      actions: [
        TextButton(onPressed: _finish, child: Text(l10n.cancel)),
        TextButton(
          onPressed: () => _finish(_controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
