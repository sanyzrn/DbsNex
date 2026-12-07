part of 'warranty_widgets.dart';

class WarrantyClaimSheet extends StatefulWidget {
  const WarrantyClaimSheet({
    super.key,
    required this.store,
    required this.parentId,
    required this.kind,
  });

  final String kind;
  final NexModuleStore store;
  final String parentId;

  @override
  State<WarrantyClaimSheet> createState() => _WarrantyClaimSheetState();
}

class _WarrantyClaimSheetState extends State<WarrantyClaimSheet> {
  final _note = TextEditingController();
  final _cost = NexMoneyController();
  final _date = TextEditingController();
  bool get _service => widget.kind == WarrantyModels.serviceKind;
  bool _invalidServiceDate = false;
  bool _invalidCost = false;
  bool _showError = false;
  late final EditorCheckpoint _session;
  @override
  void initState() {
    super.initState();
    // The red line under the field says what is missing — it does not stay
    // there while the person is already writing the answer to it.
    _note.addListener(_onNoteChanged);
    _session = EditorCheckpoint(
      widget.store,
      'claim',
      null,
      {'note': _note, if (_service) 'date': _date, if (_service) 'cost': _cost},
      () => {'parentId': widget.parentId, 'kind': widget.kind},
      (_) {},
      () {
        if (mounted) {
          setState(() {});
        }
      },
    );
    unawaited(_session.load());
  }

  void _onNoteChanged() {
    if (_showError && _note.text.trim().isNotEmpty && mounted) {
      setState(() => _showError = false);
    }
  }

  @override
  void dispose() {
    _note.removeListener(_onNoteChanged);
    _session.dispose();
    _note.dispose();
    _cost.dispose();
    _date.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = warrantyStrings;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    return CheckpointFrame(
      session: _session,
      checkpointBack: true,
      strings: strings,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings(
                  context,
                  widget.kind == WarrantyModels.claimKind
                      ? 'addClaim'
                      : 'addService',
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: NexSpacing.md),
              NexTextField(
                key: const ValueKey('warranty-claim-field'),
                controller: _note,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: strings(context, 'claimPlaceholder'),
                  helperText: _showError
                      ? strings(context, 'claimRequired')
                      : null,
                ),
              ),
              if (_service) ...[
                const SizedBox(height: NexSpacing.md),
                NexModuleDateEntry(
                  controller: _date,
                  child: TextField(
                    key: const ValueKey('warranty-service-date'),
                    controller: _date,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: strings(context, 'serviceDateOptional'),
                      errorText: _invalidServiceDate
                          ? strings(context, 'badServiceDate')
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                TextField(
                  key: const ValueKey('warranty-service-cost'),
                  controller: _cost,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: strings(context, 'serviceCostOptional'),
                    errorText: _invalidCost
                        ? strings(context, 'badServiceCost')
                        : null,
                  ),
                ),
              ],
              const SizedBox(height: NexSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('warranty-claim-save'),
                  onPressed: _session.busy
                      ? null
                      : () async {
                          if (_note.text.trim().isEmpty) {
                            setState(() => _showError = true);
                            return;
                          }
                          final at = WarrantyParse.date(_date.text);
                          final cost = WarrantyParse.rials(
                            _cost.text,
                            inTomans: false,
                          );
                          final invalidDate =
                              at == WarrantyParse.invalid ||
                              at != null && at.isAfter(DateTime.now());
                          final invalidCost =
                              _cost.text.trim().isNotEmpty && cost == null;
                          if (_service && (invalidDate || invalidCost)) {
                            setState(() {
                              _invalidServiceDate = invalidDate;
                              _invalidCost = invalidCost;
                            });
                            return;
                          }
                          setState(() => _session.busy = true);
                          try {
                            await WarrantyRepository.claim(
                              widget.store,
                              widget.parentId,
                              _session.recordId,
                              widget.kind,
                              _note.text,
                              at: at,
                              costRial: cost,
                            );
                            await _session.draft.clear();
                            if (context.mounted) {
                              Navigator.of(context).pop();
                            }
                          } catch (_) {
                            if (context.mounted) {
                              NexBannerHost.of(context)?.show(
                                kind: NexBannerKind.failed,
                                message: strings(context, 'saveFailed'),
                              );
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _session.busy = false);
                            }
                          }
                        },
                  child: Text(AppLocalizations.of(context).save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One dated claim or service note: its day and kind first, because that is
/// what a service desk asks for, then what the person wrote.
class WarrantyClaimRow extends StatelessWidget {
  const WarrantyClaimRow({super.key, required this.claim, this.onDelete});

  final ModuleRecord claim;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = warrantyStrings;
    final theme = Theme.of(context);
    final at = WarrantyModels.readDate(claim.body, 'at')?.toLocal();
    final kind = WarrantyModels.readString(claim.body, 'kind');
    final knownKind = const [
      WarrantyModels.claimKind,
      WarrantyModels.serviceKind,
    ].contains(kind);
    final isClaim = kind == WarrantyModels.claimKind;
    final cost = WarrantyModels.readCount(claim.body, 'costRial');
    final label = strings(
      context,
      !knownKind
          ? 'unknownLog'
          : isClaim
          ? 'claimed'
          : 'serviced',
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        isClaim ? Icons.report_outlined : Icons.build_outlined,
        color: (isClaim ? NexHue.rose : NexHue.slate).of(theme.brightness),
      ),
      title: Text(
        WarrantyModels.readString(claim.body, 'note'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          label,
          if (at != null) WarrantyFields.instantLabel(context, at),
          if (cost != null) WarrantyFields.money(context, cost),
        ].join(' · '),
      ),
      trailing: IconButton(
        key: ValueKey('warranty-claim-delete-${claim.id}'),
        tooltip: AppLocalizations.of(context).delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    );
  }
}

/// The claims and service section of the purchase's page: the two add
/// actions and the dated notes under them, each deletable as a
/// correction.
class WarrantyClaimsSection extends StatelessWidget {
  const WarrantyClaimsSection({
    super.key,
    required this.claims,
    required this.onAdd,
    required this.onDeleteClaim,
  });

  final List<ModuleRecord> claims;

  /// Adds a claim or a service note, per [WarrantyModels.claimKind] and
  /// [WarrantyModels.serviceKind].
  final void Function(String kind) onAdd;
  final void Function(ModuleRecord claim) onDeleteClaim;

  @override
  Widget build(BuildContext context) {
    final strings = warrantyStrings;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings(context, 'claimsTitle'),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: NexSpacing.sm),
        // The shared button family: a tonal fill, not an outline.
        Wrap(
          spacing: NexSpacing.sm,
          runSpacing: NexSpacing.xs,
          children: [
            FilledButton.tonalIcon(
              key: const ValueKey('warranty-add-claim'),
              onPressed: () => onAdd(WarrantyModels.claimKind),
              icon: const Icon(Icons.report_outlined),
              label: Text(strings(context, 'addClaim')),
            ),
            FilledButton.tonalIcon(
              key: const ValueKey('warranty-add-service'),
              onPressed: () => onAdd(WarrantyModels.serviceKind),
              icon: const Icon(Icons.build_outlined),
              label: Text(strings(context, 'addService')),
            ),
          ],
        ),
        const SizedBox(height: NexSpacing.sm),
        if (claims.isEmpty)
          Text(
            strings(context, 'noClaims'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          for (final claim in claims)
            WarrantyClaimRow(
              claim: claim,
              onDelete: () => onDeleteClaim(claim),
            ),
      ],
    );
  }
}
