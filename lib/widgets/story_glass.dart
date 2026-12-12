import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Shared look for the story camera and editor.
const storyPurple = Color(0xFF6C5CE7);
const storyBlue = Color(0xFF74B9FF);
const storyGradient = LinearGradient(
  colors: [storyPurple, storyBlue],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Frosted round button used for story tools.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.active = false,
    this.size = 46,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String tooltip;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: ClipOval(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: active ? storyGradient : null,
                color: active ? null : Colors.black.withValues(alpha: 0.3),
                border: Border.all(
                  color: Colors.white.withValues(alpha: active ? 0.4 : 0.18),
                ),
              ),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted rounded label.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: child,
        ),
      ),
    );
  }
}
