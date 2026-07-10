import 'package:flutter/material.dart';

/// Wraps a fixed-height horizontal list with a subtle right-edge fade overlay
/// so users have a visual affordance that more content exists off-screen.
///
/// The fade blends into the parent surface color, so the background behind
/// this widget must match `colorScheme.surface` (or override [fadeColor]).
class FadingHorizontalList extends StatelessWidget {
  final double height;
  final Widget child;
  final double fadeWidth;
  final Color? fadeColor;

  const FadingHorizontalList({
    super.key,
    required this.height,
    required this.child,
    this.fadeWidth = 28,
    this.fadeColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = fadeColor ?? Theme.of(context).colorScheme.surface;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: fadeWidth,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [color, color.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
