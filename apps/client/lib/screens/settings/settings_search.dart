part of '../settings_sheet.dart';

/// One labelled group of preferences, drawn as a card.
///
/// The label lost the icon it used to carry. With every row inside the card
/// now leading with an icon tile of its own, a seventh icon floating above
/// them was the one that meant least and drew the most.
/// A row that is not a [_Row] or [_SwitchRow], with the words Settings
/// search should find it by.
class _Searchable extends StatelessWidget {
  const _Searchable({required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The words a settings row can be found by (W6.6).
String _searchTextOf(Widget row) => switch (row) {
  _Row(:final title, :final value, :final keywords) =>
    '$title ${value ?? ''} $keywords',
  _SwitchRow(:final title, :final subtitle) => '$title ${subtitle ?? ''}',
  _Searchable(:final text) => text,
  _ => '',
};

final _settingsWhitespace = RegExp(r'\s+');

/// Case- and space-insensitive, and the same for Persian's two forms of
/// yeh and kaf, so a query typed on either keyboard finds the row.
String _fold(String text) => text
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll('\u200c', '')
    .replaceAll(_settingsWhitespace, ' ');

/// Holds the search field and what is typed in it, so the sheet around it can
/// stay stateless.
class _SettingsSearch extends StatefulWidget {
  const _SettingsSearch({required this.builder});

  final Widget Function(BuildContext context, String query, Widget field)
  builder;

  @override
  State<_SettingsSearch> createState() => _SettingsSearchState();
}

class _SettingsSearchState extends State<_SettingsSearch> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String _query = '';

  void _onControllerChanged() {
    final next = _controller.text.trim();
    if (next != _query) setState(() => _query = next);
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final field = Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.sm,
      ),
      child: NexSurface(
        key: const ValueKey('settings-search-surface'),
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        // The same shape and fill as the cards under it, not the app's
        // pill: a search box that is the odd one out reads as belonging to
        // something else. The surface is the box; the field draws only focus.
        child: NexSearchField(
          controller: _controller,
          focusNode: _focus,
          dense: true,
          ground: NexSearchFieldGround.surface,
          hintText: nexLabel(context, 'Search settings', 'جست‌وجو در تنظیمات'),
        ),
      ),
    );
    // The one field where a touch outside it, while typing, only closes the
    // keyboard (ADR-038): under it is a sheet of switches.
    return NexGuardedField(
      focusNode: _focus,
      child: widget.builder(context, _controller.text.trim(), field),
    );
  }
}
