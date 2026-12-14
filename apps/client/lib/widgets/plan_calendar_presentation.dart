part of 'recurring_calendar.dart';

/// The heading stays anchored while its date and grid move at different speeds.
class _PlanPeriodHeading extends StatelessWidget {
  const _PlanPeriodHeading({required this.title, required this.today});

  final Widget title;
  final Widget today;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ornament =
        !context.nexVisualStyle.minimal && !MediaQuery.highContrastOf(context);
    return ColoredBox(
      color: Color.alphaBlend(
        scheme.primaryContainer.withValues(alpha: 0.55),
        scheme.surfaceContainerLow,
      ),
      child: Stack(
        children: [
          if (ornament)
            Positioned.fill(
              child: CustomPaint(
                painter: _PlanDial(scheme.primary, Directionality.of(context)),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(child: title),
                today,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Engraved rings and ticks suggest a time dial behind the period controls.
class _PlanDial extends CustomPainter {
  const _PlanDial(this.color, this.direction);

  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = direction == TextDirection.rtl;
    final center = Offset(rtl ? 0 : size.width, 0);
    final ink = Paint()
      ..color = color.withValues(alpha: 0.17)
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final radius in const [56.0, 72.0, 96.0, 120.0, 144.0]) {
      canvas.drawCircle(center, radius, ink);
    }
    ink.color = color.withValues(alpha: 0.34);
    canvas.drawLine(
      Offset(center.dx + (rtl ? 113 : -113), 40),
      Offset(center.dx + (rtl ? 136 : -136), 48),
      ink,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanDial oldDelegate) =>
      color != oldDelegate.color || direction != oldDelegate.direction;
}

/// An incoming page uses a short paint-only move. Keeping only the current
/// content leaves buttons and semantics usable even during rapid navigation.
class _PlanArrival extends StatelessWidget {
  const _PlanArrival({
    super.key,
    required this.direction,
    required this.distance,
    required this.duration,
    required this.child,
  });

  final int direction;
  final double distance;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final time = NexMotion.of(context, duration);
    if (time == Duration.zero || direction == 0) return child;
    final sign = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: time,
        curve: NexMotion.curve,
        child: child,
        builder: (context, remaining, child) => Transform.translate(
          offset: Offset(sign * direction * distance * remaining, 0),
          child: Opacity(opacity: 1 - 0.45 * remaining, child: child),
        ),
      ),
    );
  }
}

extension _PlanAgendaHeading on _RecurringCalendarState {
  Widget _agendaHeader(
    BuildContext context,
    List<PlanAgendaEntry> entries, {
    required DateTime periodStart,
    required PlanEntryKind? activeFilter,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final relative = _relativeDayTag(context, _selected);
    final concreteCount = planDayMarkerCount(entries, filter: activeFilter);
    final hasOnlyOptional = concreteCount == 0 && entries.isNotEmpty;
    final countLabel = hasOnlyOptional
        ? l10n.planOptional
        : concreteCount == 0
        ? null
        : l10n.planAgendaCount(concreteCount);
    final locale = Localizations.localeOf(context).languageCode;
    final weekday = DateFormat.EEEE(locale).format(_selected);
    final month = _title(_selected);
    final crossesMonth = month != _title(periodStart);
    final date = nexReadableDate(
      _selected,
      solar: widget.solar,
      persian: _persianDigits,
    );
    return Semantics(
      header: true,
      liveRegion: true,
      label: '$weekday, $date',
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minWidth: nexMinTapTarget),
              padding: const EdgeInsets.all(NexSpacing.sm),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(NexRadius.md),
              ),
              child: Text(
                _digits(_dayNumber(_selected)),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: NexSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Text(weekday, style: theme.textTheme.titleLarge),
                ),
                if (crossesMonth)
                  ExcludeSemantics(
                    child: Text(month, style: theme.textTheme.labelMedium),
                  ),
                if (relative != null || countLabel != null)
                  Wrap(
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.xs,
                    children: [
                      if (relative != null)
                        Text(
                          relative,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (countLabel != null)
                        Text(
                          _digits(countLabel),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _relativeDayTag(BuildContext context, DateTime day) {
    final diff = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(_today.year, _today.month, _today.day)).inDays;
    final l10n = AppLocalizations.of(context);
    if (diff == 0) return l10n.remindDayToday;
    if (diff == 1) return l10n.remindDayTomorrow;
    if (diff == -1) return l10n.timelineGroupYesterday;
    return null;
  }
}

/// Own horizontal drags only within the calendar card, whose bounds shrink
/// in week view. The surrounding route can still handle back swipes.
class _PlanPeriodSwipe extends StatefulWidget {
  const _PlanPeriodSwipe({required this.onStep, required this.child});

  final ValueChanged<int> onStep;
  final Widget child;

  @override
  State<_PlanPeriodSwipe> createState() => _PlanPeriodSwipeState();
}

class _PlanPeriodSwipeState extends State<_PlanPeriodSwipe> {
  double _distance = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('plan-calendar-card'),
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true, // Previous/next are already accessible buttons.
    onHorizontalDragStart: (_) => _distance = 0,
    onHorizontalDragUpdate: (details) => _distance += details.primaryDelta ?? 0,
    onHorizontalDragEnd: (details) {
      final velocity = details.primaryVelocity ?? 0;
      final travel = velocity.abs() >= 500 ? velocity : _distance;
      if (velocity.abs() < 500 && _distance.abs() < 32) return;
      final forward = Directionality.of(context) == TextDirection.rtl
          ? travel > 0
          : travel < 0;
      widget.onStep(forward ? 1 : -1);
    },
    child: widget.child,
  );
}
