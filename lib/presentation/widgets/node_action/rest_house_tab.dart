import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Rest House / Inn sheet allowing players standing directly on a `rest` POI
/// to pay Silver (`0 AP`) and restore full `maxHp`.
class RestHouseTab extends ConsumerStatefulWidget {
  const RestHouseTab({
    super.key,
    required this.zone,
  });

  final MapZone zone;

  @override
  ConsumerState<RestHouseTab> createState() => _RestHouseTabState();
}

class _RestHouseTabState extends ConsumerState<RestHouseTab> {
  String? _inlineFeedback;
  bool _feedbackSuccess = false;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final player = session.player;
    final derived = session.derivedStats;
    final restCost = widget.zone.restCost;
    final restName = widget.zone.restName.isNotEmpty
        ? widget.zone.restName
        : GameMessages.restHouseDefaultTitle;
    final isFullHp = player.currentHp >= derived.maxHp;
    final canAfford = player.silver >= restCost;
    final canRest = !isFullHp && canAfford;
    final hpRatio = derived.maxHp <= 0
        ? 0.0
        : (player.currentHp / derived.maxHp).clamp(0.0, 1.0);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        InkCard(
          title: restName,
          trailing: StatusPill(
            label: GameMessages.restHouseCostLabel(restCost),
            icon: Icons.monetization_on_outlined,
            color: canAfford ? AppColors.bronzeBorder : AppColors.cinnabarAccent,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.inkBackground,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.bronzeBorder.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Image.asset(
                      'assets/images/world/poi_rest_house.png',
                      width: 48,
                      height: 48,
                      filterQuality: FilterQuality.none,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.home_outlined,
                        size: 32,
                        color: AppColors.bronzeBorder,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          GameMessages.restHouseDescription,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          GameMessages.restHouseSilverOwnedLabel(player.silver),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: canAfford
                                ? AppColors.parchmentText
                                : AppColors.cinnabarAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      GameMessages.hpBarLabel(player.currentHp, derived.maxHp),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.parchmentText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const StatusPill(
                    label: GameMessages.restHouseZeroApBadge,
                    color: AppColors.jadeAccent,
                    filled: true,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: hpRatio,
                  minHeight: 10,
                  backgroundColor: AppColors.inkBackground,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    hpRatio > 0.45
                        ? AppColors.jadeAccent
                        : AppColors.cinnabarAccent,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                key: const Key('rest_house_confirm_button'),
                onPressed: canRest
                    ? () async {
                        final hpBefore = ref
                                .read(gameSessionControllerProvider)
                                .asData
                                ?.value
                                .player
                                .currentHp ??
                            0;
                        await ref
                            .read(gameSessionControllerProvider.notifier)
                            .restAtCurrentZone();
                        if (!mounted) {
                          return;
                        }
                        final latest = ref
                            .read(gameSessionControllerProvider)
                            .asData
                            ?.value;
                        setState(() {
                          _inlineFeedback = latest?.lastMessage;
                          _feedbackSuccess =
                              (latest?.player.currentHp ?? 0) > hpBefore;
                        });
                      }
                    : null,
                icon: const Icon(Icons.hotel_outlined, size: 18),
                label: Text(
                  GameMessages.restHouseConfirmButton(restCost),
                  textAlign: TextAlign.center,
                ),
              ),
              if (isFullHp || !canAfford) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  isFullHp
                      ? GameMessages.restHouseAlreadyFullHp
                      : GameMessages.restHouseNotEnoughSilver(restCost),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isFullHp
                        ? AppColors.jadeAccent
                        : AppColors.cinnabarAccent,
                  ),
                ),
              ],
              if (_inlineFeedback != null && _inlineFeedback!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  key: const Key('rest_house_feedback_banner'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.inkBackground,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _feedbackSuccess
                          ? AppColors.jadeAccent
                          : AppColors.cinnabarAccent,
                    ),
                  ),
                  child: Text(
                    _inlineFeedback!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _feedbackSuccess
                          ? AppColors.jadeAccent
                          : AppColors.cinnabarAccent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
