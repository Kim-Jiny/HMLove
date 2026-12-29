import 'package:flutter/material.dart';
import 'theme.dart';
import 'design_tokens.dart';

/// Shows a top snackbar notification below the status bar.
void showTopSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration duration = const Duration(seconds: 2),
}) {
  final overlay = Overlay.of(context);
  late OverlayEntry entry;

  final controller = AnimationController(
    vsync: overlay,
    duration: const Duration(milliseconds: 300),
  );

  final animation = CurvedAnimation(
    parent: controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  entry = OverlayEntry(
    builder: (context) {
      final topPadding = MediaQuery.of(context).padding.top;
      return AnimatedBuilder(
        animation: animation,
        builder: (context, child) => Positioned(
          top: topPadding + 8 + (animation.value - 1) * 60,
          left: 16,
          right: 16,
          child: Opacity(
            opacity: animation.value.clamp(0.0, 1.0),
            child: child,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.md,
            ),
            decoration: BoxDecoration(
              color: isError ? AppTheme.errorColor : AppTheme.cardColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isError ? AppTheme.onPrimary : AppTheme.mintSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isError ? Icons.priority_high_rounded : Icons.check_rounded,
                    color: isError
                        ? AppTheme.errorColor
                        : AppTheme.successColor,
                    size: 16,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      color: isError
                          ? AppTheme.onPrimary
                          : AppTheme.textPrimary,
                      fontSize: AppType.sub,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  overlay.insert(entry);
  controller.forward();

  Future.delayed(duration, () {
    controller.reverse().then((_) {
      entry.remove();
      controller.dispose();
    });
  });
}
