import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/widgets/hero_showcase_illustration.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/carved_bronze_frame.dart';
import 'package:miles_to_immortality/presentation/widgets/world_map/hero_map_walker.dart';

/// Onboarding Character Creation screen allowing players to pick Male/Female
/// swordsman identity and enter a custom name (`2–16` chars) with curated
/// Wuxia name suggestions.
class CharacterCreationScreen extends ConsumerStatefulWidget {
  const CharacterCreationScreen({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  @override
  ConsumerState<CharacterCreationScreen> createState() =>
      _CharacterCreationScreenState();
}

class _CharacterCreationScreenState
    extends ConsumerState<CharacterCreationScreen> {
  static const Color _goldHighlight = Color(0xFFE9C46A);

  final TextEditingController _nameController = TextEditingController();
  HeroGender _selectedGender = HeroGender.male;
  int _suggestionCursor = 0;
  bool _initializedFromSession = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _seedInitialValuesIfNeeded(PlayerState player) {
    if (_initializedFromSession) {
      return;
    }
    _initializedFromSession = true;
    _selectedGender = player.gender;
    if (player.characterName.trim().isNotEmpty) {
      _nameController.text = player.characterName.trim();
    }
  }

  void _selectGender(HeroGender gender) {
    if (_selectedGender == gender) {
      return;
    }
    setState(() {
      _selectedGender = gender;
      _errorText = null;
    });
  }

  void _applySuggestedName() {
    final pool = _selectedGender == HeroGender.female
        ? GameMessages.femaleSuggestedNames
        : GameMessages.maleSuggestedNames;
    final nextName = pool[_suggestionCursor % pool.length];
    _suggestionCursor++;
    setState(() {
      _nameController.text = nextName;
      _nameController.selection = TextSelection.collapsed(
        offset: nextName.length,
      );
      _errorText = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    final normalized =
        _nameController.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.length < 2 || normalized.length > 16) {
      setState(() {
        _errorText = GameMessages.characterCreationNameInvalidError;
      });
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });
    final ok = await ref
        .read(gameSessionControllerProvider.notifier)
        .completeCharacterCreation(
          characterName: normalized,
          gender: _selectedGender,
        );
    if (!mounted) {
      return;
    }
    if (!ok) {
      setState(() {
        _isSubmitting = false;
        _errorText = GameMessages.characterCreationNameInvalidError;
      });
      return;
    }
    if (widget.onCompleted != null) {
      widget.onCompleted!();
      return;
    }
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const MainNavigationShell(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(gameSessionControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: sessionAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: InkCard(
                title: GameMessages.sessionLoadError,
                borderColor: AppColors.cinnabarAccent,
                child: Text(error.toString(), style: theme.textTheme.bodySmall),
              ),
            ),
          ),
          data: (GameSessionState session) {
            _seedInitialValuesIfNeeded(session.player);
            final isFemale = _selectedGender == HeroGender.female;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            width: 8,
                            height: 8,
                            transform: Matrix4.rotationZ(0.785398),
                            color: _goldHighlight,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              GameMessages.characterCreationTitle,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: AppColors.parchmentText,
                                fontWeight: FontWeight.w800,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 8,
                            height: 8,
                            transform: Matrix4.rotationZ(0.785398),
                            color: _goldHighlight,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        GameMessages.characterCreationSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.bronzeBorder,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),

                      // Moonlit Pavilion Preview Stage (HD Showcase + Chibi Map Walker)
                      CarvedBronzeFrame(
                        borderRadius: 14,
                        borderWidth: 1.5,
                        cornerLength: 8.5,
                        backgroundAlpha: 1.0,
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12.5),
                          child: SizedBox(
                            height: 244,
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                Image.asset(
                                  HeroAppearance.stageBackdropAsset,
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                ),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: <Color>[
                                        AppColors.inkBackground
                                            .withValues(alpha: 0.24),
                                        AppColors.inkBackground
                                            .withValues(alpha: 0.04),
                                        AppColors.inkBackground
                                            .withValues(alpha: 0.48),
                                      ],
                                    ),
                                  ),
                                ),
                                // Carved ground ring
                                Align(
                                  alignment: const Alignment(0, 0.84),
                                  child: Container(
                                    width: 112,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      borderRadius: const BorderRadius.all(
                                        Radius.elliptical(56, 11),
                                      ),
                                      border: Border.all(
                                        color: _goldHighlight.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                      gradient: RadialGradient(
                                        colors: <Color>[
                                          _goldHighlight.withValues(alpha: 0.22),
                                          AppColors.jadeAccent
                                              .withValues(alpha: 0.08),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Center HD standing showcase
                                Align(
                                  alignment: const Alignment(-0.08, 0.8),
                                  child: HeroShowcaseIllustration(
                                    key: const Key('creation_hero_showcase'),
                                    gender: _selectedGender,
                                    width: 144,
                                    height: 212,
                                  ),
                                ),
                                // Floating Chibi map preview card (bottom-right)
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: CarvedBronzeFrame(
                                    borderRadius: 10,
                                    cornerLength: 5,
                                    backgroundAlpha: 0.86,
                                    padding: const EdgeInsets.fromLTRB(
                                      8,
                                      6,
                                      8,
                                      6,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        HeroMapWalker(
                                          key: const Key('creation_hero_walker'),
                                          gender: _selectedGender,
                                          isWalking: true,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          GameMessages
                                              .characterCreationMapPreviewLabel,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: AppColors.bronzeBorder,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (isFemale)
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    right: 8,
                                    child: Align(
                                      alignment: Alignment.topLeft,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.inkBackground
                                              .withValues(alpha: 0.82),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: AppColors.bronzeBorder
                                                .withValues(alpha: 0.7),
                                          ),
                                        ),
                                        child: Text(
                                          GameMessages
                                              .characterCreationFemalePreviewNote,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: AppColors.parchmentText,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Gender selection cards
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _GenderChoiceCard(
                              cardKey: const Key('select_gender_male'),
                              label: GameMessages.genderMaleLabel,
                              subtitle: GameMessages.genderMaleSubtitle,
                              icon: Icons.shield_outlined,
                              selected: _selectedGender == HeroGender.male,
                              onTap: () => _selectGender(HeroGender.male),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _GenderChoiceCard(
                              cardKey: const Key('select_gender_female'),
                              label: GameMessages.genderFemaleLabel,
                              subtitle: GameMessages.genderFemaleSubtitle,
                              icon: Icons.auto_awesome_outlined,
                              selected: _selectedGender == HeroGender.female,
                              onTap: () => _selectGender(HeroGender.female),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Name input card
                      CarvedBronzeFrame(
                        borderRadius: 12,
                        cornerLength: 6.5,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              GameMessages.characterCreationNameLabel,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.parchmentText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              key: const Key('character_name_input'),
                              controller: _nameController,
                              maxLength: 16,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => unawaited(_submit()),
                              onChanged: (_) {
                                if (_errorText != null) {
                                  setState(() {
                                    _errorText = null;
                                  });
                                }
                              },
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.parchmentText,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    GameMessages.characterCreationNameHint,
                                hintStyle: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.bronzeBorder
                                      .withValues(alpha: 0.75),
                                ),
                                filled: true,
                                fillColor: AppColors.inkBackground,
                                counterStyle: theme.textTheme.labelSmall
                                    ?.copyWith(color: AppColors.bronzeBorder),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: AppColors.bronzeBorder
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: AppColors.bronzeBorder
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                    color: AppColors.jadeAccent,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                            if (_errorText != null) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                _errorText!,
                                key: const Key('character_name_error'),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.cinnabarAccent,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                key: const Key('character_random_name_button'),
                                onPressed: _applySuggestedName,
                                icon: const Icon(Icons.casino_outlined, size: 17),
                                label: const Text(
                                  GameMessages
                                      .characterCreationRandomNameButton,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      ElevatedButton(
                        key: const Key('character_creation_confirm_button'),
                        onPressed: _isSubmitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.jadeAccent,
                          foregroundColor: AppColors.inkBackground,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          GameMessages.characterCreationConfirmButton,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.inkBackground,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GenderChoiceCard extends StatelessWidget {
  const _GenderChoiceCard({
    required this.cardKey,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final Key cardKey;
  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = selected ? AppColors.jadeAccent : AppColors.bronzeBorder;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: cardKey,
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.jadeAccent.withValues(alpha: 0.14)
                : AppColors.woodCard,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: accent.withValues(alpha: selected ? 0.95 : 0.6),
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(icon, size: 18, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.parchmentText,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (selected)
                    const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: AppColors.jadeAccent,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.bronzeBorder,
                  fontSize: 11,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
