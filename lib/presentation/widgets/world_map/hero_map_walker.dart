import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Full-body pixel-art normalized Chibi protagonist rendered directly on the
/// hex world map (Option 3 + Direction A: crisp `48x64` pixel sprites matching
/// the world tileset's density via `FilterQuality.none`).
///
/// Uses [Timer.periodic] (never `AnimationController.repeat()`) so widget tests
/// calling `pumpAndSettle()` complete immediately.
class HeroMapWalker extends StatefulWidget {
  const HeroMapWalker({
    super.key,
    this.gender = HeroGender.male,
    this.weaponItemId,
    this.armorItemId,
    this.isWalking = false,
    this.facingLeft = false,
    this.hopOffset = 0.0,
    this.animate = true,
  });

  final HeroGender gender;

  final String? weaponItemId;
  final String? armorItemId;
  final bool isWalking;
  final bool facingLeft;
  final double hopOffset;
  final bool animate;

  static const double widgetWidth = 52.0;
  static const double widgetHeight = 68.0;

  @override
  State<HeroMapWalker> createState() => _HeroMapWalkerState();
}

class _HeroMapWalkerState extends State<HeroMapWalker> {
  static const Color _goldHighlight = Color(0xFFE9C46A);
  static const Duration _idleDuration = Duration(milliseconds: 650);
  static const Duration _walkDuration = Duration(milliseconds: 125);

  int _frameIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant HeroMapWalker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isWalking != widget.isWalking ||
        oldWidget.animate != widget.animate) {
      if (oldWidget.isWalking != widget.isWalking) {
        _frameIndex = 0;
      }
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.animate) {
      return;
    }
    final duration = widget.isWalking ? _walkDuration : _idleDuration;
    final frameCount = widget.isWalking
        ? HeroAppearance.chibiWalkFrameCount
        : HeroAppearance.chibiIdleFrameCount;
    _timer = Timer.periodic(duration, (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _frameIndex = (_frameIndex + 1) % frameCount;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hopFactor = (widget.hopOffset.abs() / 6.0).clamp(0.0, 1.0);
    final shadowScale = 1.0 - hopFactor * 0.22;
    final spriteAsset = widget.isWalking
        ? HeroAppearance.chibiWalkAssetForFrame(
            _frameIndex,
            gender: widget.gender,
          )
        : HeroAppearance.chibiIdleAssetForFrame(
            _frameIndex,
            gender: widget.gender,
          );

    Widget sprite = Image.asset(
      spriteAsset,
      key: const Key('hero_walker_sprite'),
      width: 48,
      height: 64,
      filterQuality: FilterQuality.none,
      gaplessPlayback: true,
      fit: BoxFit.contain,
    );
    if (widget.facingLeft) {
      sprite = Transform.flip(flipX: true, child: sprite);
    }

    return SizedBox(
      width: HeroMapWalker.widgetWidth,
      height: HeroMapWalker.widgetHeight,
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
                  color: (widget.isWalking ? _goldHighlight : AppColors.jadeAccent)
                      .withValues(alpha: widget.isWalking ? 0.8 : 0.5),
                  width: widget.isWalking ? 1.6 : 1.2,
                ),
                boxShadow: widget.isWalking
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
          // Pixel-art normalized Chibi walker sprite
          Positioned(
            bottom: 2,
            child: Transform.translate(
              offset: Offset(0, widget.hopOffset),
              child: sprite,
            ),
          ),
        ],
      ),
    );
  }
}
