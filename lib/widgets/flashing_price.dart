import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/market/quote.dart';

/// Renders an LTP and briefly flashes its background green (up) or red
/// (down) whenever a newer quote for the *same* symbol arrives.
///
/// If the widget is re-bound to a different symbol (e.g. a recycled row) it
/// resets instead of flashing, so a stale direction is never shown.
class FlashingPrice extends StatefulWidget {
  const FlashingPrice({super.key, required this.quote, this.style});

  final Quote quote;
  final TextStyle? style;

  @override
  State<FlashingPrice> createState() => _FlashingPriceState();
}

class _FlashingPriceState extends State<FlashingPrice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    value: 1, // start "faded out"
  );
  Color _color = AppColors.flat;

  @override
  void didUpdateWidget(FlashingPrice oldWidget) {
    super.didUpdateWidget(oldWidget);
    final q = widget.quote;
    final old = oldWidget.quote;
    if (q.symbol != old.symbol) {
      _controller.value = 1;
      return;
    }
    if (q.sequence != old.sequence && q.direction != TickDirection.flat) {
      _color = AppColors.forDirection(q.direction);
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(
      Fmt.price(widget.quote.ltp),
      style: (widget.style ?? const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))
          .copyWith(fontFeatures: AppText.tabular),
    );
    return AnimatedBuilder(
      animation: _controller,
      child: text,
      builder: (context, child) {
        final alpha = ((1 - _controller.value) * 0.45 * 255).round();
        return DecoratedBox(
          decoration: BoxDecoration(
            color: _color.withAlpha(alpha),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: child,
          ),
        );
      },
    );
  }
}
