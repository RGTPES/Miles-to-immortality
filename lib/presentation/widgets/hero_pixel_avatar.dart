import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// Layered 2D pixel-art protagonist widget with gentle 4-frame idle breathing.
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
    this.frameDuration = const Duration(milliseconds: 420),
  });

  final String? weaponItemId;
  final String? armorItemId;
  final double width;
  final double height;
  final bool animate;
  final bool framed;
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
        oldWidget.frameDuration != widget.frameDuration) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.animate) {
      return;
    }
    _timer = Timer.periodic(widget.frameDuration, (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _frameIndex = (_frameIndex + 1) % HeroAppearance.idleFrameCount;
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
    final bodyAsset = appearance.bodyAssetForFrame(_frameIndex);
    final armorAsset = appearance.armorAssetForFrame(_frameIndex);
    final weaponAsset = appearance.weaponAssetForFrame(_frameIndex);

    final layers = SizedBox(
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
