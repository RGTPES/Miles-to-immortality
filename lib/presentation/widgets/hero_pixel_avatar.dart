import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Layered 2D pixel-art protagonist widget with gentle 4-frame idle breathing
/// and optional 4-frame walking cycle (`isWalking: true`).
///
/// Uses [Timer.periodic] (never `AnimationController.repeat()`) so widget tests
/// calling `pumpAndSettle()` complete immediately while `pump(frameDuration)`
/// deterministically advances frames.
class HeroPixelAvatar extends StatefulWidget {
  const HeroPixelAvatar({
    super.key,
    this.weaponItemId,
    this.armorItemId,
    this.width = 128,
    this.height = 192,
    this.animate = true,
    this.framed = false,
    this.isWalking = false,
    this.flipHorizontal = false,
    this.frameDuration = const Duration(milliseconds: 420),
  });

  final String? weaponItemId;
  final String? armorItemId;
  final double width;
  final double height;
  final bool animate;
  final bool framed;
  final bool isWalking;
  final bool flipHorizontal;
  final Duration frameDuration;

  @override
  State<HeroPixelAvatar> createState() => _HeroPixelAvatarState();
}

class _HeroPixelAvatarState extends State<HeroPixelAvatar> {
  int _frameIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant HeroPixelAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.isWalking != widget.isWalking ||
        oldWidget.frameDuration != widget.frameDuration) {
      if (oldWidget.isWalking != widget.isWalking) {
        _frameIndex = 0;
      }
      _syncTimer();
    }
  }

  Duration get _effectiveDuration => widget.isWalking &&
          widget.frameDuration == const Duration(milliseconds: 420)
      ? const Duration(milliseconds: 135)
      : widget.frameDuration;

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.animate) {
      return;
    }
    final frameCount = widget.isWalking
        ? HeroAppearance.walkFrameCount
        : HeroAppearance.idleFrameCount;
    _timer = Timer.periodic(_effectiveDuration, (_) {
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
    final appearance = HeroAppearance.fromEquipment(
      weaponItemId: widget.weaponItemId,
      armorItemId: widget.armorItemId,
    );
    final bodyAsset = widget.isWalking
        ? appearance.bodyWalkAssetForFrame(_frameIndex)
        : appearance.bodyAssetForFrame(_frameIndex);
    final armorAsset = appearance.armorAssetForFrame(
      _frameIndex,
      walking: widget.isWalking,
    );
    final weaponAsset = appearance.weaponAssetForFrame(
      _frameIndex,
      walking: widget.isWalking,
    );

    Widget layers = SizedBox(
      width: widget.width,
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bodyAsset,
            key: const Key('hero_layer_body'),
            filterQuality: FilterQuality.none,
            gaplessPlayback: true,
            fit: BoxFit.contain,
          ),
          if (armorAsset != null)
            Image.asset(
              armorAsset,
              key: const Key('hero_layer_armor'),
              filterQuality: FilterQuality.none,
              gaplessPlayback: true,
              fit: BoxFit.contain,
            ),
          if (weaponAsset != null)
            Image.asset(
              weaponAsset,
              key: const Key('hero_layer_weapon'),
              filterQuality: FilterQuality.none,
              gaplessPlayback: true,
              fit: BoxFit.contain,
            ),
        ],
      ),
    );

    if (widget.flipHorizontal) {
      layers = Transform.flip(flipX: true, child: layers);
    }

    if (!widget.framed) {
      return layers;
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.inkBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.bronzeBorder.withValues(alpha: 0.85),
        ),
      ),
      child: layers,
    );
  }
}
