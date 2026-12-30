import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';

/// Tactile antique-wood container framed by carved bronze/gold corner L-brackets
/// (Hybrid B+C aesthetic for `WorldMapScreen` floating HUD & `TileInspectCard`).
class CarvedBronzeFrame extends StatelessWidget {
  const CarvedBronzeFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius = 10.0,
    this.borderColor = AppColors.bronzeBorder,
    this.cornerColor = const Color(0xFFE9C46A),
    this.backgroundAlpha = 0.94,
    this.borderWidth = 1.2,
    this.cornerLength = 6.5,
    this.showShadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color borderColor;
  final Color cornerColor;
  final double backgroundAlpha;
  final double borderWidth;
  final double cornerLength;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.woodCard.withValues(alpha: backgroundAlpha),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: showShadow
            ? <BoxShadow>[
                BoxShadow(
                  color: AppColors.inkBackground.withValues(alpha: 0.65),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        foregroundPainter: _CornerBracketsPainter(
          color: cornerColor,
          radius: borderRadius,
          armLength: cornerLength,
        ),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter({
    required this.color,
    required this.radius,
    required this.armLength,
  });

  final Color color;
  final double radius;
  final double armLength;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 20 || size.height < 16) {
      return;
    }
    const inset = 2.0;
    final maxArm = armLength.clamp(4.0, (size.shortestSide - inset * 2) * 0.35);
    final paint = Paint()
      ..color = color.withValues(alpha: 0.82)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    final left = inset;
    final top = inset;
    final right = size.width - inset;
    final bottom = size.height - inset;
    final r = (radius * 0.35).clamp(0.0, 3.0);

    final path = Path()
      // Top-left
      ..moveTo(left, top + maxArm)
      ..lineTo(left, top + r)
      ..lineTo(left + r, top)
      ..lineTo(left + maxArm, top)
      // Top-right
      ..moveTo(right - maxArm, top)
      ..lineTo(right - r, top)
      ..lineTo(right, top + r)
      ..lineTo(right, top + maxArm)
      // Bottom-left
      ..moveTo(left, bottom - maxArm)
      ..lineTo(left, bottom - r)
      ..lineTo(left + r, bottom)
      ..lineTo(left + maxArm, bottom)
      // Bottom-right
      ..moveTo(right - maxArm, bottom)
      ..lineTo(right - r, bottom)
      ..lineTo(right, bottom - r)
      ..lineTo(right, bottom - maxArm);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.armLength != armLength;
  }
}
