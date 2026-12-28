import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import 'feedback.dart';

enum ButtonKind { primary, secondary, outline, danger }

/// The app's button. While [onPressed] is running it shows progress and
/// ignores further taps, and any failure is shown to the person, so no
/// screen needs its own loading flag.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = ButtonKind.primary,
    this.icon,
    this.height = 52,
  });

  final String label;
  final Future<void> Function()? onPressed;
  final ButtonKind kind;
  final IconData? icon;
  final double height;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } catch (e, s) {
      final error = toAppException(e, s); // anything unexpected is also logged
      if (mounted) showMessage(context, error.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final (gradient, foreground, border) = switch (widget.kind) {
      ButtonKind.primary => (AppColors.primaryGradient, Colors.white, null),
      ButtonKind.secondary => (AppColors.orangeGradient, Colors.white, null),
      ButtonKind.outline => (null, AppColors.electricBlueLight, AppColors.electricBlue),
      ButtonKind.danger => (null, AppColors.error, AppColors.error),
    };
    final color = enabled ? foreground : AppColors.textTertiary;
    final radius = BorderRadius.circular(16);

    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: enabled ? gradient : null,
            color: enabled || border != null ? null : AppColors.surfaceHighest,
            border: border == null
                ? null
                : Border.all(color: enabled ? border : AppColors.borderLight, width: 1.5),
          ),
          child: InkWell(
            onTap: enabled && !_busy ? _run : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.height),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: _busy
                    ? Center(
                        widthFactor: 1,
                        child: SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(widget.icon, size: 20, color: color),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              textAlign: TextAlign.center,
                              style: AppTypography.buttonLarge.copyWith(color: color, height: 1.3),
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
}
