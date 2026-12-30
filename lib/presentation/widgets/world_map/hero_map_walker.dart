import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_pixel_avatar.dart';

/// Full-body animated walking protagonist model rendered directly on the hex map.
///
/// Anchors the hero's boots cleanly onto the tile center with a decoupled ground
/// shadow and a subtle bronze-gold & jade ground locator ring (replacing the circular
/// portrait medallion on the map).
class HeroMapWalker extends StatelessWidget {
  const HeroMapWalker({
    super.key,
    this.weaponItemId,
    this.armorItemId,
    this.isWalking = false,
    this.facingLeft = false,
    this.hopOffset = 0.0,
  });

  final String? weaponItemId;
  final String? armorItemId;
  final bool isWalking;
  final bool facingLeft;
  final double hopOffset;

  static const double widgetWidth = 48.0;
  static const double widgetHeight = 68.0;
  static const Color _goldHighlight = Color(0xFFE9C46A);

  @override
  Widget build(BuildContext context) {
    final hopFactor = (hopOffset.abs() / 6.0).clamp(0.0, 1.0);
    final shadowScale = 1.0 - hopFactor * 0.22;

    return SizedBox(
      width: widgetWidth,
      height: widgetHeight,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: <Widget>[
          // Subtle bronze-gold/jade locator ring anchored firmly on the hex ground plane
          Positioned(
            bottom: 1,
            child: Container(
              width: 34,
              height: 12,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.elliptical(17, 6)),
                border: Border.all(
                  color: (isWalking ? _goldHighlight : AppColors.jadeAccent)
                      .withValues(alpha: isWalking ? 0.78 : 0.48),
                  width: isWalking ? 1.6 : 1.2,
                ),
                boxShadow: isWalking
                    ? <BoxShadow>[
                        BoxShadow(
                          color: _goldHighlight.withValues(alpha: 0.32),
                          blurRadius: 7,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
          // Decoupled soft ground shadow beneath boots
          Positioned(
            bottom: 3,
            child: Container(
              width: 24 * shadowScale,
              height: 7 * (1.0 - hopFactor * 0.14),
              decoration: BoxDecoration(
                color: AppColors.inkBackground.withValues(
                  alpha: 0.56 - hopFactor * 0.16,
                ),
                borderRadius: BorderRadius.all(
                  Radius.elliptical(12 * shadowScale, 3.5),
                ),
              ),
            ),
          ),
          // Live layered 2D pixel protagonist with 4-frame idle/walk animation & direction flip
          Positioned(
            bottom: 2,
            child: Transform.translate(
              offset: Offset(0, hopOffset),
              child: HeroPixelAvatar(
                weaponItemId: weaponItemId,
                armorItemId: armorItemId,
                width: 44,
                height: 66,
                isWalking: isWalking,
                flipHorizontal: facingLeft,
                frameDuration: isWalking
                    ? const Duration(milliseconds: 135)
                    : const Duration(milliseconds: 420),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
