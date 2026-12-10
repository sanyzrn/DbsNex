part of 'notebook_screen.dart';

/// A notebook screen that is still reading its records. One quiet spinner,
/// announced to screen readers, instead of each screen drawing its own.
class _NotebookLoading extends StatelessWidget {
  const _NotebookLoading();

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: const CircularProgressIndicator(),
    ),
  );
}

/// A notebook screen that could not read its records. The reason is said in
/// words and the way out is a real button, not a sentence that happens to be
/// tappable.
class _NotebookFailure extends StatelessWidget {
  const _NotebookFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    return NexEmptyState(
      icon: Icons.error_outline,
      message: words(context, 'loadError'),
      action: FilledButton.tonalIcon(
        key: const ValueKey('notebook-retry'),
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: Text(words(context, 'retry')),
      ),
    );
  }
}

/// What a finished write tells the list it came from, so the list can say so.
enum _NotebookOutcome { saved, archived, restored }

void _notebookAnnounce(BuildContext context, _NotebookOutcome outcome) {
  final words = notebookScreenStrings;
  nexShowBanner(
    context,
    message: words(context, switch (outcome) {
      _NotebookOutcome.saved => 'saved',
      _NotebookOutcome.archived => 'archivedDone',
      _NotebookOutcome.restored => 'restoredDone',
    }),
  );
}

/// A line under the form that has to be read: the reason a save did not
/// happen. Announced when it appears, with an icon so colour is not the only
/// signal.
class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 18, color: color),
            const SizedBox(width: NexSpacing.xs),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
