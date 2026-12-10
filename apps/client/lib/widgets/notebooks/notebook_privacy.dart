part of 'notebook_screen.dart';

/// The screen-wide choice to keep a notebook's amounts to oneself — the
/// notebook layer's answer to the cheques' own (cheques/privacy.dart), built
/// the same way: an [InheritedNotifier] carrying one notifier, so every
/// amount the shared screens say reads one place and turns with one tap.
/// Session-only by the same reasoning as the cheques': a preference would be
/// a setting to find before it is a state to want, and the tap is one away
/// wherever the amounts are.
class _NotebookPrivacy extends StatefulWidget {
  const _NotebookPrivacy({required this.child});

  final Widget child;

  @override
  State<_NotebookPrivacy> createState() => _NotebookPrivacyState();
}

class _NotebookPrivacyState extends State<_NotebookPrivacy> {
  final ValueNotifier<bool> _hidden = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hidden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotebookVisibility(notifier: _hidden, child: widget.child);
}

/// Carries the privacy of the notebook subtree — the same notifier down the
/// pushed routes, so an editor opened from a hiding list keeps hiding.
class NotebookVisibility extends InheritedNotifier<ValueNotifier<bool>> {
  const NotebookVisibility({
    super.key,
    required super.notifier,
    required super.child,
  });

  static ValueNotifier<bool>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NotebookVisibility>()
          ?.notifier;
}

bool notebookAmountsHidden(BuildContext context) =>
    NotebookVisibility.of(context)?.value ?? false;

/// The one tap, wherever the amounts are: an eye that says which way it is
/// looking, and the words that say what it does.
class _NotebookPrivacyButton extends StatelessWidget {
  const _NotebookPrivacyButton();

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final notifier = NotebookVisibility.of(context);
    final hidden = notifier?.value ?? false;
    return IconButton(
      key: const ValueKey('notebook-privacy'),
      tooltip: words(context, hidden ? 'showAmounts' : 'hideAmounts'),
      icon: Icon(
        hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
      ),
      onPressed:
          notifier == null
          ? null
          : () => notifier.value = !notifier.value,
    );
  }
}

/// What a money figure becomes while the amounts are hidden — the same
/// four bullets the cheques show, not a blur a determined eye could read
/// through. The figure is never re-shaped, re-rounded or re-scaled: hidden
/// means hidden, not smaller.
const notebookMaskedAmount = '••••';
