import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'nex_dialog.dart';

enum DuplicateLinkChoice { open, copy }

Future<DuplicateLinkChoice?> nexAskDuplicateLink(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return nexShowDialog<DuplicateLinkChoice>(
    context: context,
    builder: (context) => NexAlertDialog(
      title: Text(l10n.duplicateLinkTitle),
      content: NexDialogBody(child: Text(l10n.duplicateLinkBody)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.duplicateLinkLater),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, DuplicateLinkChoice.copy),
          child: Text(l10n.duplicateLinkCopy),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, DuplicateLinkChoice.open),
          child: Text(l10n.duplicateLinkOpen),
        ),
      ],
    ),
  );
}
