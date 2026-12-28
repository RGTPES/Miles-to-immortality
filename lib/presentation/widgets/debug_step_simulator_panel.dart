import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';

/// QA / Emulator step simulator strictly gated behind [kDebugMode].
class DebugStepSimulatorPanel extends ConsumerWidget {
  const DebugStepSimulatorPanel({super.key});

  static const int _smallStepBatch = 1000;
  static const int _largeStepBatch = 5000;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    final controller = ref.read(gameSessionControllerProvider.notifier);
    final ignoreDailyApCap = ref.watch(
      gameSessionControllerProvider.select(
        (AsyncValue<GameSessionState> s) =>
            s.asData?.value.debugIgnoreDailyApCap ?? false,
      ),
    );

    return InkCard(
      title: GameMessages.debugSimulatorTitle,
      borderColor: AppColors.bronzeBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            GameMessages.debugSimulatorHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('debug_ignore_daily_ap_cap_switch'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: ignoreDailyApCap,
            onChanged: controller.setDebugIgnoreDailyApCap,
            title: Text(
              GameMessages.debugIgnoreDailyApCapTitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            subtitle: Text(
              GameMessages.debugIgnoreDailyApCapSubtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('debug_add_1000_steps'),
                  onPressed: () async {
                    await controller.simulateDebugSteps(_smallStepBatch);
                  },
                  icon: const Icon(Icons.directions_walk, size: 18),
                  label: Text(
                    GameMessages.debugAddStepsButton(_smallStepBatch),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('debug_add_5000_steps'),
                  onPressed: () async {
                    await controller.simulateDebugSteps(_largeStepBatch);
                  },
                  icon: const Icon(Icons.directions_run, size: 18),
                  label: Text(
                    GameMessages.debugAddStepsButton(_largeStepBatch),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
