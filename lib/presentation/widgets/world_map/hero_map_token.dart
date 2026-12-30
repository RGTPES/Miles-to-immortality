import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_pixel_avatar.dart';

/// Circular bronze-and-gold portrait medallion representing the protagonist
/// in the bottom-left floating HUD (uses `hero_portrait.png` with graceful
/// fallback to a cropped `HeroPixelAvatar`).
class HeroMapToken extends StatelessWidget {
  const HeroMapToken({
    super.key,
    this.gender = HeroGender.male,
    this.weaponItemId,
    this.armorItemId,
    this.diameter = 42.0,
    this.isWalking = false,
    this.showShadow = true,
    this.hopOffset = 0.0,
  });

  final HeroGender gender;

  final String? weaponItemId;
  final String? armorItemId;
  final double diameter;
  final bool isWalking;
  final bool showShadow;
  final double hopOffset;

  static const Color _goldHighlight = Color(0xFFE9C46A);

  @override
  Widget build(BuildContext context) {
    final ringColor = isWalking ? _goldHighlight : AppColors.bronzeBorder;
    final avatarW = diameter * 1.18;
    final avatarH = diameter * 1.77;

    final medallion = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.inkBackground,
        border: Border.all(
          color: AppColors.inkBackground,
          width: 2.0,
        ),
        boxShadow: showShadow
            ? <BoxShadow>[
                BoxShadow(
                  color: AppColors.inkBackground.withValues(alpha: 0.72),
                  blurRadius: isWalking ? 9 : 6,
                  offset: const Offset(0, 3),
                ),
                if (isWalking)
                  BoxShadow(
                    color: _goldHighlight.withValues(alpha: 0.45),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
              ]
            : null,
      ),
      child: Container(
        padding: const EdgeInsets.all(2.4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              _goldHighlight,
              ringColor,
              const Color(0xFF5D4B30),
            ],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(1.3),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.woodCard,
          ),
          child: ClipOval(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.25),
                  radius: 0.85,
                  colors: <Color>[
                    Color(0xFF3A3027),
                    Color(0xFF14161A),
                  ],
                ),
              ),
              child: Image.asset(
                HeroAppearance.portraitAssetFor(gender),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: avatarW,
                  maxWidth: avatarW,
                  minHeight: avatarH,
                  maxHeight: avatarH,
                  child: Transform.translate(
                    offset: Offset(0, -diameter * 0.17),
                    child: HeroPixelAvatar(
                      weaponItemId: weaponItemId,
                      armorItemId: armorItemId,
                      width: avatarW,
                      height: avatarH,
                      animate: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!showShadow) {
      return medallion;
    }

    final hopFactor = (hopOffset.abs() / 6.0).clamp(0.0, 1.0);
    final shadowScale = 1.0 - hopFactor * 0.22;

    return SizedBox(
      width: diameter,
      height: diameter + 6,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            bottom: 0,
            child: Container(
              width: diameter * 0.72 * shadowScale,
              height: 8 * (1.0 - hopFactor * 0.16),
              decoration: BoxDecoration(
                color: AppColors.inkBackground.withValues(
                  alpha: 0.56 - hopFactor * 0.16,
                ),
                borderRadius: BorderRadius.all(
                  Radius.elliptical(diameter * 0.36 * shadowScale, 4),
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(0, hopOffset),
            child: medallion,
          ),
        ],
      ),
    );
  }
}
