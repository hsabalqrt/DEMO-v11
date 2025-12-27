import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class SpeedDialFAB extends StatefulWidget {
  final List<SpeedDialChild> children;
  final String? heroTag;
  final String? label;
  final Color? closedBackgroundColor;
  final Color? openBackgroundColor;
  final Gradient? closedGradient;
  final Gradient? openGradient;
  final IconData? closedIcon;
  final IconData? openIcon;

  const SpeedDialFAB({
    super.key,
    required this.children,
    this.heroTag,
    this.label,
    this.closedBackgroundColor,
    this.openBackgroundColor,
    this.closedGradient,
    this.openGradient,
    this.closedIcon,
    this.openIcon,
  });

  @override
  State<SpeedDialFAB> createState() => _SpeedDialFABState();
}

class _SpeedDialFABState extends State<SpeedDialFAB>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isOpen = !_isOpen;
      if (_isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Smart Defaults:
    // 1. If closedColor is null, default to Red (or whatever app default).
    // 2. If openColor is null, default to closedColor (so it doesn't flash Red).
    final effectiveClosedColor =
        widget.closedBackgroundColor ?? AppColors.jabaliRed;
    final effectiveOpenColor =
        widget.openBackgroundColor ?? effectiveClosedColor;

    final effectiveClosedGradient = widget.closedGradient;
    final effectiveOpenGradient =
        widget.openGradient ?? effectiveClosedGradient;

    return Stack(
      alignment: Alignment.bottomLeft,
      clipBehavior: Clip.none,
      children: [
        // Backdrop Blur Overlay
        if (_isOpen)
          Positioned.fill(
            child: GestureDetector(
              onTap: _toggle,
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 200),
                tween: Tween(begin: 0.0, end: 1.0),
                builder: (context, value, child) {
                  return BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: 5 * value,
                      sigmaY: 5 * value,
                    ),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.3 * value),
                    ),
                  );
                },
              ),
            ),
          ),

        // Speed Dial Children
        ...List.generate(widget.children.length, (index) {
          final child = widget.children[index];
          // Calculate delay for staggered animation
          final intervalStart = index * 0.1;
          final intervalEnd = intervalStart + 0.5;
          final childAnimation = CurvedAnimation(
            parent: _controller,
            curve: Interval(
              intervalStart.clamp(0.0, 1.0),
              intervalEnd.clamp(0.0, 1.0),
              curve: Curves.easeOutBack,
            ),
          );

          final offset = (widget.children.length - index) * 70.0;

          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Positioned(
                bottom: 16 + (offset * childAnimation.value),
                left: 16,
                child: Transform.scale(
                  scale: childAnimation.value,
                  alignment: Alignment.bottomCenter,
                  child: Opacity(
                    opacity: childAnimation.value.clamp(0.0, 1.0),
                    child: _buildSpeedDialChild(child),
                  ),
                ),
              );
            },
          );
        }),

        // Main FAB
        Positioned(
          bottom: 16,
          left: 16,
          child: GestureDetector(
            onTap: _toggle,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 56,
              // Fix: Remove explicit width to avoid interpolation errors.
              // Use padding to control the shape (Circle vs Pill).
              // When open (or no label), we want a circle (56x56). Icon is 28.
              // So padding = (56 - 28) / 2 = 14.
              // When closed with label, we want more padding (e.g. 24).
              padding: EdgeInsets.symmetric(
                horizontal: widget.label != null && !_isOpen ? 24 : 14,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: _isOpen
                    ? effectiveOpenGradient
                    : effectiveClosedGradient,
                color: _isOpen ? effectiveOpenColor : effectiveClosedColor,
                boxShadow: [
                  BoxShadow(
                    color: (_isOpen ? effectiveOpenColor : effectiveClosedColor)
                        .withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedRotation(
                    turns: _isOpen ? 0.125 : 0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOutBack,
                    child: Icon(
                      _isOpen
                          ? (widget.openIcon ?? Icons.close)
                          : (widget.closedIcon ?? Icons.add),
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  if (widget.label != null) ...[
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      child: SizedBox(width: _isOpen ? 0 : 12),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      child: _isOpen
                          ? const SizedBox.shrink()
                          : Text(
                              widget.label!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSpeedDialChild(SpeedDialChild child) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Label
        GestureDetector(
          onTap: () {
            _toggle();
            child.onTap();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              child.label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Mini FAB
        GestureDetector(
          onTap: () {
            _toggle();
            child.onTap();
          },
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: child.backgroundColor,
              boxShadow: [
                BoxShadow(
                  color: child.backgroundColor.withValues(alpha: 0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(child.icon, color: Colors.white, size: 22),
          ),
        ),
      ],
    );
  }
}

class SpeedDialChild {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final VoidCallback onTap;

  const SpeedDialChild({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.onTap,
  });
}
