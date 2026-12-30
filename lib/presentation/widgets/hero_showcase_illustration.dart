import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/domain/models/models.dart';

/// High-definition 2D Xianxia / Cổ Phong standing illustration of the protagonist
/// used on the Character Stage, Home Dashboard, and other showcase views.
///
/// Uses a gentle [Timer.periodic] micro-breath offset (never
/// `AnimationController.repeat()`) so `tester.pumpAndSettle()` finishes
/// immediately in widget tests.
class HeroShowcaseIllustration extends StatefulWidget {
  const HeroShowcaseIllustration({
    super.key,
    this.gender = HeroGender.male,
    this.width = 152,
    this.height = 224,
    this.animate = true,
    this.framed = false,
    this.breathDuration = const Duration(milliseconds: 900),
  });

  final HeroGender gender;

  final double width;
  final double height;
  final bool animate;
  final bool framed;
  final Duration breathDuration;

  @override
  State<HeroShowcaseIllustration> createState() =>
      _HeroShowcaseIllustrationState();
}

class _HeroShowcaseIllustrationState extends State<HeroShowcaseIllustration> {
  bool _inhale = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant HeroShowcaseIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.breathDuration != widget.breathDuration) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.animate) {
      return;
    }
    _timer = Timer.periodic(widget.breathDuration, (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _inhale = !_inhale;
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
    final illustration = SizedBox(
      width: widget.width,
      height: widget.height,
      child: Transform.translate(
        offset: Offset(0, _inhale ? -1.5 : 0.0),
        child: Image.asset(
          HeroAppearance.showcaseIllustrationAssetFor(widget.gender),
          key: const Key('hero_showcase_image'),
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          fit: BoxFit.contain,
        ),
      ),
    );

    if (!widget.framed) {
      return illustration;
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.inkBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.bronzeBorder.withValues(alpha: 0.85),
        ),
      ),
      child: illustration,
    );
  }
}
