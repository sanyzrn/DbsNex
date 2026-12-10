part of 'notebook_screen.dart';

/// A page, ready to leave the app: the text it becomes shown in full, with
/// the two ways to send it — onto the clipboard, or through the system share
/// sheet. What a person reads here is exactly what arrives, in the language
/// the app is showing, amounts following the hidden-amounts choice.
class _NotebookShareSheet extends StatelessWidget {
  const _NotebookShareSheet({
    required this.template,
    required this.body,
  });

  final NotebookTemplate template;
  final Map<String, Object?> body;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final persian = NexModuleStrings.persian(context);
    final hidden = _notebookAmountsHidden(context);
    final text = notebookShareText(
      template,
      body,
      persian: persian,
      hideAmounts: hidden,
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: NexShelfHeading(
              icon: Icons.ios_share_outlined,
              title: words(context, 'shareTitle'),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                0,
                NexSpacing.md,
                NexSpacing.md,
              ),
              child: SelectableText(
                key: const ValueKey('notebook-share-text'),
                text,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              0,
              NexSpacing.md,
              NexSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('notebook-share-copy'),
                    onPressed: () async {
                      // ignore: avoid_print
                      print('COPY-PRESSED mounted=\${context.mounted}');
                      await nexModuleCopyText(text);
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        nexShowBanner(
                          context,
                          message: words(context, 'shareCopied'),
                        );
                      }
                    },
                    icon: const Icon(Icons.content_copy_outlined),
                    label: Text(words(context, 'shareCopy')),
                  ),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('notebook-share-send'),
                    onPressed: () async {
                      try {
                        await nexModuleShareText(text);
                      } catch (_) {
                        // The sheet belongs to the system; a refusal to
                        // open it is not this page's failure to be shared.
                      }
                    },
                    icon: const Icon(Icons.share_outlined),
                    label: Text(words(context, 'shareSend')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the share sheet for one saved record.
Future<void> _notebookShareRecord(
  BuildContext context,
  NotebookTemplate template,
  Map<String, Object?> body,
) => nexShowSheet<void>(
  context: context,
  builder: (sheetContext) => _NotebookShareSheet(template: template, body: body),
);
