import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/year_review.dart';
import 'tints.dart';
import 'year_review_card.dart';

/// Week, month or year, and which one.
class ReviewSpanPicker extends StatelessWidget {
  final ReviewSpan span;

  /// The first day of a week, as picked for Stats. 0 is Sunday.
  final int weekStart;
  final ValueChanged<ReviewSpan> onChanged;

  const ReviewSpanPicker({
    super.key,
    required this.span,
    required this.weekStart,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final spans = reviewSpansFor(span.period, now, weekStart);
    // Midnight can pass with the page open.
    final options = <ReviewSpan>[
      if (!spans.contains(span)) span,
      ...spans,
    ];
    String label(ReviewSpan s) => !s.rolling
        ? reviewSpanLabel(s, l.localeName)
        : switch (s.period) {
            ReviewPeriod.week => l.yirPastWeek,
            ReviewPeriod.month => l.yirPastMonth,
            ReviewPeriod.year => l.yirPastYear,
          };

    Widget spanRow(ReviewSpan s, {required bool selected}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_month_rounded,
              size: 18,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label(s),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelLarge?.copyWith(
                  color: cs.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        );

    // The closed capsule shows the whole label, shrinking the text a touch
    // when a long week range would not fit, instead of cutting it off.
    Widget closedRow(ReviewSpan s) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.calendar_month_rounded, size: 18, color: cs.primary),
            const SizedBox(width: 10),
            Text(
              label(s),
              maxLines: 1,
              style: tt.labelLarge?.copyWith(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        );

    final surface = BoxDecoration(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
    );

    // The highlight pill slides between the periods the way the library's
    // bottom bar does. The labels are one character each, so the segments
    // are equal thirds and the pill can ride on a plain alignment tween.
    final periodIndex = switch (span.period) {
      ReviewPeriod.week => 0,
      ReviewPeriod.month => 1,
      ReviewPeriod.year => 2,
    };
    final periods = [
      (ReviewPeriod.week, l.yirWeek),
      (ReviewPeriod.month, l.yirMonth),
      (ReviewPeriod.year, l.yirYear),
    ];

    // One row, so the span menu never drops to a second line: it hugs its
    // label and ellipsizes a long week range instead of wrapping.
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: surface,
          child: IntrinsicWidth(
            child: Stack(children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: switch (periodIndex) {
                    0 => Alignment.centerLeft,
                    1 => Alignment.center,
                    _ => Alignment.centerRight,
                  },
                  child: FractionallySizedBox(
                    widthFactor: 1 / 3,
                    child: Material(
                      color: cs.primary.withValues(alpha: Tints.soft),
                      borderRadius: BorderRadius.circular(20),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < periods.length; i++)
                  InkWell(
                    // The capsule's corners are rounded; without this the
                    // rectangular ink splash pokes past them on the edge
                    // segments (week on the left, year on the right).
                    borderRadius: BorderRadius.circular(20),
                    onTap: periods[i].$1 != span.period
                        ? () => onChanged(reviewSpansFor(periods[i].$1, now, weekStart).first)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Text(
                        periods[i].$2,
                        style: tt.labelLarge?.copyWith(
                          color: i == periodIndex ? cs.onSurface : cs.onSurfaceVariant,
                          fontWeight: i == periodIndex ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: _SpanDropdown(
                span: span,
                options: options,
                row: spanRow,
                closedRow: closedRow,
                onChanged: onChanged,
                surface: surface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The span menu: a capsule button that opens a rounded menu whose picked
/// entry sits on a pill, instead of the stock dropdown's rectangular
/// highlight.
class _SpanDropdown extends StatefulWidget {
  final ReviewSpan span;
  final List<ReviewSpan> options;
  final Widget Function(ReviewSpan s, {required bool selected}) row;
  final Widget Function(ReviewSpan s) closedRow;
  final ValueChanged<ReviewSpan> onChanged;
  final BoxDecoration surface;

  const _SpanDropdown({
    required this.span,
    required this.options,
    required this.row,
    required this.closedRow,
    required this.onChanged,
    required this.surface,
  });

  @override
  State<_SpanDropdown> createState() => _SpanDropdownState();
}

class _SpanDropdownState extends State<_SpanDropdown> {
  final LayerLink _link = LayerLink();
  final OverlayPortalController _portal = OverlayPortalController();
  double _menuWidth = 260;

  bool get _open => _portal.isShowing;

  void _toggle() {
    if (_open) {
      _portal.hide();
      return;
    }
    final box = context.findRenderObject() as RenderBox;
    // Never cross the screen's right edge: cap the menu to the room that is
    // actually left of the button, even when that is less than the button.
    final screen = MediaQuery.sizeOf(context).width;
    final roomRight = screen - box.localToGlobal(Offset.zero).dx - 8;
    _menuWidth = math.max(
        160, math.min(math.max(box.size.width, 260), roomRight));
    _portal.show();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _menu,
      child: CompositedTransformTarget(
        link: _link,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: widget.surface,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(23),
              onTap: _toggle,
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: widget.closedRow(widget.span),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, right: 12),
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 20,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Stack(children: [
      // Any tap outside the menu closes it.
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _portal.hide(),
          child: const SizedBox.expand(),
        ),
      ),
      CompositedTransformFollower(
        link: _link,
        targetAnchor: Alignment.bottomLeft,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(0, 4),
        child: Material(
          color: cs.surfaceContainerHigh,
          elevation: 2,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: SizedBox(
              width: _menuWidth,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                shrinkWrap: true,
                children: [
                  for (final s in widget.options)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Material(
                        color: s == widget.span
                            ? cs.primary.withValues(alpha: Tints.soft)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            _portal.hide();
                            if (s != widget.span) widget.onChanged(s);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: widget.row(s, selected: s == widget.span),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
