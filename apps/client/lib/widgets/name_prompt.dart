part of 'nex_dialog.dart';

/// The keyboard action and the visible button share one validation path.
/// The route owns the controller until its closing animation finishes.
class NexNamePrompt extends StatefulWidget {
  const NexNamePrompt({
    super.key,
    required this.title,
    required this.label,
    required this.action,
    this.initial = '',
    this.sheetHint,
    this.fieldKey,
    this.saveKey,
    this.maxLength,
    this.validate,
  });

  final String title;
  final String label;
  final String action;
  final String initial;
  final String? sheetHint;
  final Key? fieldKey;
  final Key? saveKey;
  final int? maxLength;
  final String? Function(String)? validate;

  @override
  State<NexNamePrompt> createState() => _NexNamePromptState();
}

class _NexNamePromptState extends State<NexNamePrompt> {
  late final _name = TextEditingController(text: widget.initial);
  bool _edited = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String? validate(String text) =>
        text.isEmpty ? l.enterName : widget.validate?.call(text);
    final problem = validate(_name.text.trim());
    void submit() {
      final text = _name.text.trim();
      if (validate(text) == null) {
        Navigator.pop(context, text);
      } else {
        setState(() => _edited = true);
      }
    }

    final field = NexAutoDirection(
      controller: _name,
      builder: (context, direction) => TextField(
        key: widget.fieldKey,
        controller: _name,
        selectionWidthStyle: BoxWidthStyle.tight,
        contextMenuBuilder: nexReadingMenu,
        autofocus: true,
        textDirection: direction,
        maxLength: widget.maxLength,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: _edited ? problem : null,
        ),
        onChanged: (_) => setState(() => _edited = true),
        onSubmitted: (_) => submit(),
      ),
    );
    final actions = [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l.cancel),
      ),
      FilledButton(
        key: widget.saveKey,
        onPressed: problem == null ? submit : null,
        child: Text(widget.action),
      ),
    ];
    if (widget.sheetHint case final hint?) {
      final theme = Theme.of(context);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: NexSpacing.sm),
            Text(hint, style: theme.textTheme.bodySmall),
            const SizedBox(height: NexSpacing.md),
            field,
            const SizedBox(height: NexSpacing.md),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: NexSpacing.sm,
              children: actions,
            ),
          ],
        ),
      );
    }
    return NexAlertDialog(
      title: Text(widget.title),
      content: NexDialogBody(child: field),
      actions: actions,
    );
  }
}
