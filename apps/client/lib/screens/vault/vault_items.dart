part of '../vault_screen.dart';

/// What the vault list remembered, and what it was keyed on.
///
/// The list's rebuild triggers are mostly not search: a copy tap (the
/// copied-field feedback and the timer that clears it), a reveal toggle, a
/// favorite flip — each re-ran the whole join→fold→contains→sort
/// pass to arrive at the same list. Entries are immutable and every reload
/// produces a new list instance, so the identity of that instance, with the
/// query and toggles, is a sound key.
class _VaultFilterCache {
  _VaultFilterCache(
    this.source,
    this.query,
    this.favorites,
    this.kind,
    this.focusId,
    this.result,
  );

  final List<VaultEntry> source;
  final String query;
  final bool favorites;
  final VaultKind kind;
  final String? focusId;
  final List<VaultEntry> result;
}

/// The vault's list and what each item shows: logins, bank cards, their
/// fields and menus.
extension _VaultItems on _VaultScreenState {
  /// The entries the list shows, remembered across the rebuilds that change
  /// nothing about them.
  List<VaultEntry> _visibleEntries() {
    final query = nexSearchFold(search.text.trim()).toLowerCase();
    final cache = _filterCache;
    if (cache != null &&
        identical(cache.source, entries) &&
        cache.query == query &&
        cache.favorites == favorites &&
        cache.kind == widget.kind &&
        cache.focusId == widget.focusId) {
      return cache.result;
    }
    final items =
        [
          for (final e in entries)
            if (e.kind == widget.kind &&
                (widget.focusId == null || e.id == widget.focusId) &&
                (!favorites || e.favorite) &&
                // An empty query contains in everything; the haystack is not
                // even built for it.
                (query.isEmpty ||
                    nexSearchFold(
                      [
                        e.title,
                        e.value('login'),
                        e.value('website'),
                        e.value('bank'),
                        e.value('holder'),
                      ].join(' '),
                    ).toLowerCase().contains(query)))
              e,
        ]..sort((a, b) {
          final favorite = (b.favorite ? 1 : 0).compareTo(a.favorite ? 1 : 0);
          return favorite != 0 ? favorite : b.updatedAt.compareTo(a.updatedAt);
        });
    _filterCache = _VaultFilterCache(
      entries,
      query,
      favorites,
      widget.kind,
      widget.focusId,
      items,
    );
    return items;
  }

  Widget _list(AppLocalizations l, ThemeData theme) {
    final items = _visibleEntries();
    final password = widget.kind == VaultKind.password;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        12,
        NexSpacing.md,
        NexSpacing.xl,
      ),
      itemCount: items.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    // Private: what is searched for here is as private as
                    // what is kept.
                    child: NexSearchField(
                      controller: search,
                      private: true,
                      dense: true,
                      hintText: l.vaultSearch,
                      onChanged: (_) {
                        _touch();
                        _rebuild(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  IconButton.filledTonal(
                    tooltip: l.vaultFavorites,
                    isSelected: favorites,
                    onPressed: () => _rebuild(() => favorites = !favorites),
                    icon: const Icon(Icons.star_outline_rounded),
                    selectedIcon: const Icon(Icons.star_rounded),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  IconButton.filled(
                    tooltip: password ? l.vaultAddPassword : l.vaultAddCard,
                    onPressed: busy || draft != null
                        ? null
                        : () => _edit(VaultStore.empty(widget.kind)),
                    icon: Icon(
                      password ? Icons.add_moderator_outlined : Icons.add_card,
                    ),
                  ),
                ],
              ),
              if (draft != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: NexSurface(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: ListTile(
                      leading: const Icon(Icons.edit_note),
                      title: Text(l.vaultResume),
                      subtitle: Text(
                        draft!.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _edit(draft!),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(
                        password ? Icons.key_outlined : Icons.credit_card,
                        size: 44,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: NexSpacing.md),
                      Text(
                        _filterCache?.query.isNotEmpty == true || favorites
                            ? l.vaultNoResults
                            : l.vaultEmpty,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      Text(l.vaultEmptyHint, textAlign: TextAlign.center),
                      const SizedBox(height: NexSpacing.md),
                      FilledButton.icon(
                        onPressed: busy || draft != null
                            ? null
                            : () => _edit(VaultStore.empty(widget.kind)),
                        icon: Icon(
                          password
                              ? Icons.add_moderator_outlined
                              : Icons.add_card,
                        ),
                        label: Text(
                          password ? l.vaultAddPassword : l.vaultAddCard,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }
        if (index == items.length + 1) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(l.vaultBackupHint, style: theme.textTheme.bodySmall),
          );
        }
        final entry = items[index - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: widget.picking
              ? NexSurface(
                  key: ValueKey('vault-pick-${entry.id}'),
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: InkWell(
                    onTap: () => Navigator.pop(context, entry.id),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: _bankCard(theme, entry),
                    ),
                  ),
                )
              : entry.kind == VaultKind.card
              ? _cardItem(l, theme, entry)
              : _passwordItem(l, theme, entry),
        );
      },
    );
  }

  /// Everything about one password on the list itself.
  ///
  /// There used to be a details page between the list and the value, which
  /// made the most common thing anyone does here — copy a password — cost an
  /// extra tap and a page transition every time.
  Widget _passwordItem(AppLocalizations l, ThemeData theme, VaultEntry entry) {
    final scheme = theme.colorScheme;
    return NexSurface(
      key: ValueKey('vault-item-${entry.id}'),
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.xs,
          10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.key_rounded,
                    size: 20,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (entry.favorite)
                  Icon(Icons.star_rounded, size: 20, color: scheme.primary),
                _itemMenu(l, entry),
              ],
            ),
            for (final (key, label) in [
              ('login', l.vaultLogin),
              ('password', l.vaultPassword),
              ('website', l.vaultWebsite),
              ('notes', l.vaultNotes),
            ])
              if (entry.value(key).isNotEmpty)
                _fieldRow(theme, entry, key, label),
          ],
        ),
      ),
    );
  }

  /// The card, and everything about it, inside the card.
  ///
  /// What a card prints is on its face, each piece copied by a tap: the
  /// number, the name, CVV2 and expiry. What it does not print — IBAN,
  /// account number, bank, notes — follows on the same coloured card, below
  /// the face, tapped the same way. It used to be the face and then a list
  /// under it that repeated four of its lines.
  Widget _cardItem(AppLocalizations l, ThemeData theme, VaultEntry entry) =>
      KeyedSubtree(
        key: ValueKey('vault-item-${entry.id}'),
        child: _bankCard(
          theme,
          entry,
          menu: _itemMenu(l, entry),
          copyable: true,
        ),
      );

  Widget _itemMenu(AppLocalizations l, VaultEntry entry) =>
      NexPopupMenuButton<String>(
        tooltip: nexLabel(context, 'More', 'بیشتر'),
        enabled: !busy,
        icon: const Icon(Icons.more_vert),
        onSelected: (choice) {
          _touch();
          switch (choice) {
            case 'edit':
              if (draft == null) _edit(entry);
            case 'favorite':
              unawaited(_toggleFavorite(entry));
            case 'delete':
              unawaited(_confirmDelete(entry));
          }
        },
        itemBuilder: (context) => [
          nexMenuItem(
            value: 'edit',
            icon: Icons.edit_outlined,
            label: l.vaultEdit,
            enabled: draft == null,
          ),
          nexMenuItem(
            value: 'favorite',
            icon: entry.favorite ? Icons.star_rounded : Icons.star_outline,
            label: l.vaultFavorite,
          ),
          nexMenuItem(
            value: 'delete',
            icon: Icons.delete_outline,
            label: l.vaultDelete,
          ),
        ],
      );

  static const _ltrFields = {
    'password',
    'number',
    'iban',
    'expiry',
    'cvv2',
    'account',
    'website',
    'login',
  };

  /// One labelled value. The whole row copies; the icon says it did.
  Widget _fieldRow(
    ThemeData theme,
    VaultEntry entry,
    String key,
    String label,
  ) {
    final l = AppLocalizations.of(context);
    final id = '${entry.id}:$key';
    final copied = copiedField == id;
    final secret = key == 'password';
    final raw = entry.value(key);
    // A masked row prints dots of no particular length — the length of a
    // password is itself a fact about it — and the eye is the only way to
    // read the value back, for the few seconds [_revealSecret] allows.
    final shown = secret
        ? revealedSecret == id
              ? raw
              : '••••••••'
        : key == 'number'
        ? _groupDigits(vaultCardDigits(raw))
        : raw;
    final value = key == 'number' ? vaultCardDigits(raw) : raw;
    return InkWell(
      borderRadius: BorderRadius.circular(NexRadius.md),
      onTap: () => _copy(id, value),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 2, top: 2, bottom: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    shown,
                    textDirection: _ltrFields.contains(key)
                        ? TextDirection.ltr
                        : null,
                    maxLines: key == 'notes' ? 6 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontFeatures: _ltrFields.contains(key)
                          ? const [FontFeature.tabularFigures()]
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            if (secret)
              IconButton(
                tooltip: revealedSecret == id ? l.vaultHide : l.vaultShow,
                onPressed: () => _revealSecret(id),
                icon: Icon(
                  revealedSecret == id
                      ? Icons.visibility
                      : Icons.visibility_off,
                  size: 20,
                ),
              ),
            IconButton(
              tooltip: copied ? l.vaultCopied : '${l.copy} · $label',
              onPressed: () => _copy(id, value),
              icon: Icon(
                copied ? Icons.check_rounded : Icons.copy_outlined,
                size: 20,
                color: copied ? theme.colorScheme.primary : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _groupDigits(String digits) => [
    for (var i = 0; i < digits.length; i += 4)
      digits.substring(i, i + 4 > digits.length ? digits.length : i + 4),
  ].join(' ');

  Widget _bankCard(
    ThemeData theme,
    VaultEntry entry, {
    Widget? menu,
    bool copyable = false,
  }) {
    final l = AppLocalizations.of(context);
    final number = vaultCardDigits(entry.value('number'));
    final chosen = nexParseTagColor(entry.value('color'));
    final base = chosen ?? theme.colorScheme.primaryContainer;
    final second = chosen == null
        ? theme.colorScheme.secondaryContainer
        : Color.lerp(chosen, Colors.black, 0.35)!;
    // The number, holder, CVV2 and expiry all sit on the gradient's brighter
    // end, so the ink is chosen by measured contrast against it — not the
    // midpoint brightness estimator, which declares every mid-tone "dark" and
    // hands white ink to faces white cannot read on (2.0–2.8:1 on all five
    // shipped faces; the dark ink clears 6.4–9.0) (V-01).
    final ink = nexContrastRatio(Colors.white, base) >= 4.5
        ? Colors.white
        : const Color(0xFF14161A);
    final foreground = chosen == null
        ? theme.colorScheme.onPrimaryContainer
        : ink;
    const digits = [FontFeature.tabularFigures()];

    /// A printed piece of the card that copies itself when tapped, and says
    /// so with a tick beside it.
    Widget piece(String key, String value, Widget child, String label) {
      if (!copyable) return child;
      final id = '${entry.id}:$key';
      final copied = copiedField == id;
      return Semantics(
        button: true,
        label: copied ? l.vaultCopied : '${l.copy} · $label',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(NexRadius.sm),
          onTap: () => _copy(id, value),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: NexSpacing.xs,
              vertical: 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: child),
                if (copied) ...[
                  const SizedBox(width: NexSpacing.xs),
                  const Icon(Icons.check_rounded, size: 16),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final face = AspectRatio(
      aspectRatio: 1.9,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.xs,
          NexSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Padding(
                  padding: EdgeInsetsDirectional.only(start: NexSpacing.xs),
                  child: Icon(Icons.credit_card),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: foreground,
                    ),
                  ),
                ),
                if (entry.favorite) const Icon(Icons.star_rounded, size: 20),
                ?menu,
                if (menu == null) const SizedBox(height: 48),
              ],
            ),
            const Spacer(),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: piece(
                'number',
                number,
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _groupDigits(number),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 22,
                      letterSpacing: 1.5,
                      fontFeatures: digits,
                    ),
                  ),
                ),
                l.vaultNumber,
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: entry.value('holder').isEmpty
                          ? const SizedBox.shrink()
                          : piece(
                              'holder',
                              entry.value('holder'),
                              Text(
                                entry.value('holder'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              l.vaultHolder,
                            ),
                    ),
                  ),
                  // Printed the way a card prints them: CVV2 beside the
                  // expiry, both left to right in either language.
                  if (entry.value('cvv2').isNotEmpty)
                    piece(
                      'cvv2',
                      entry.value('cvv2'),
                      Text(
                        'CVV2 ${entry.value('cvv2')}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontFeatures: digits),
                      ),
                      l.vaultCvv2,
                    ),
                  if (entry.value('expiry').isNotEmpty)
                    piece(
                      'expiry',
                      entry.value('expiry'),
                      Text(
                        entry.value('expiry'),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontFeatures: digits),
                      ),
                      l.vaultExpiry,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // What a card does not print, on the same card under its face.
    final extras = [
      for (final (key, label) in [
        ('iban', l.vaultIban),
        ('account', l.vaultAccount),
        ('bank', l.vaultBank),
        ('notes', l.vaultNotes),
      ])
        if (copyable && entry.value(key).isNotEmpty)
          piece(
            key,
            entry.value(key),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: foreground.withValues(alpha: 0.75),
                    ),
                  ),
                  Text(
                    key == 'iban'
                        ? _groupDigits(entry.value(key))
                        : entry.value(key),
                    textDirection: _ltrFields.contains(key)
                        ? TextDirection.ltr
                        : null,
                    maxLines: key == 'notes' ? 6 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground,
                      fontFeatures: _ltrFields.contains(key) ? digits : null,
                    ),
                  ),
                ],
              ),
            ),
            label,
          ),
    ];

    return Material(
      color: base,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [base, second],
          ),
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: foreground),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                face,
                if (extras.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      NexSpacing.md,
                      0,
                      NexSpacing.md,
                      NexSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(
                          height: NexSpacing.md,
                          color: foreground.withValues(alpha: 0.2),
                        ),
                        for (final extra in extras)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: extra,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
