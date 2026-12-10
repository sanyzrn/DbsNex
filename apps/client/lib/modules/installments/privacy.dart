import 'package:flutter/material.dart';

import 'strings.dart';

class InstallmentPrivacy extends StatefulWidget {
  const InstallmentPrivacy({super.key, required this.child});
  final Widget child;
  @override
  State<InstallmentPrivacy> createState() => _InstallmentPrivacyState();
}

class _InstallmentPrivacyState extends State<InstallmentPrivacy> {
  final value = ValueNotifier<bool>(false);
  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      InstallmentVisibility(notifier: value, child: widget.child);
}

class InstallmentVisibility extends InheritedNotifier<ValueNotifier<bool>> {
  const InstallmentVisibility({
    super.key,
    required super.notifier,
    required super.child,
  });
  static ValueNotifier<bool>? of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<InstallmentVisibility>()?.notifier;
}

bool instalmentHidden(BuildContext c) =>
    InstallmentVisibility.of(c)?.value ?? false;

Widget instalmentPrivateRoute(BuildContext c, Widget child) =>
    InstallmentVisibility(notifier: InstallmentVisibility.of(c), child: child);

class InstallmentPrivacyButton extends StatelessWidget {
  const InstallmentPrivacyButton({super.key});
  @override
  Widget build(BuildContext context) {
    final v = InstallmentVisibility.of(context);
    return IconButton(
      tooltip: installmentsStrings(
        context,
        instalmentHidden(context) ? 'showAmounts' : 'hideAmounts',
      ),
      icon: Icon(
        instalmentHidden(context)
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined,
      ),
      onPressed: v == null ? null : () => v.value = !v.value,
    );
  }
}

class InstallmentPrivateInput extends StatelessWidget {
  const InstallmentPrivateInput({
    super.key,
    required this.hidden,
    required this.child,
  });
  final bool hidden;
  final Widget child;
  @override
  Widget build(BuildContext context) => hidden
      ? SizedBox(
          height: kMinInteractiveDimension,
          child: Center(
            child: Text(
              '••••',
              semanticsLabel: installmentsStrings(context, 'amountHidden'),
            ),
          ),
        )
      : child;
}
