import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/domain/models/models.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/home_dashboard_screen.dart';
import 'package:miles_to_immortality/presentation/screens/quests_screen.dart';
import 'package:miles_to_immortality/presentation/screens/world_map_screen.dart';

/// Root 4-tab navigation shell (`Nhiệm Vụ | Bản Đồ | Động Phủ | Nhân Vật`).
///
/// Listens to [GameSessionState.actionSequence] for SnackBars and refreshes daily
/// step display automatically across calendar day rollovers.
class MainNavigationShell extends ConsumerStatefulWidget {
  const MainNavigationShell({
    super.key,
    this.initialIndex = 1,
    this.questsTab,
    this.worldMapTab,
    this.characterTab,
  });

  final int initialIndex;
  final Widget? questsTab;
  final Widget? worldMapTab;
  final Widget? characterTab;

  @override
  ConsumerState<MainNavigationShell> createState() =>
      _MainNavigationShellState();
}

class _MainNavigationShellState extends ConsumerState<MainNavigationShell>
    with WidgetsBindingObserver {
  static const int _worldMapTabIndex = 1;
  static const int _homeTabIndex = 2;

  late int _currentIndex;
  late int _lastHandledActionSequence;
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex;
    _lastHandledActionSequence =
        ref.read(gameSessionControllerProvider).asData?.value.actionSequence ??
            0;
    _scheduleMidnightTimer();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _midnightTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(gameSessionControllerProvider.notifier).refreshForCurrentDay(),
      );
      _scheduleMidnightTimer();
    }
  }

  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final now = ref.read(clockProvider)();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    final rawDelay = nextMidnight.difference(now);
    final delay = rawDelay <= Duration.zero
        ? const Duration(seconds: 1)
        : rawDelay;
    _midnightTimer = Timer(delay, _handleMidnightTick);
  }

  void _handleMidnightTick() {
    if (!mounted) {
      return;
    }
    unawaited(
      ref.read(gameSessionControllerProvider.notifier).refreshForCurrentDay(),
    );
    _scheduleMidnightTimer();
  }

  void _openWorldMapTab() {
    setState(() {
      _currentIndex = _worldMapTabIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<GameSessionState>>(
      gameSessionControllerProvider,
      (AsyncValue<GameSessionState>? previous, AsyncValue<GameSessionState> next) {
        final nextData = next.asData?.value;
        if (nextData == null) {
          return;
        }
        if (nextData.actionSequence <= _lastHandledActionSequence) {
          return;
        }
        _lastHandledActionSequence = nextData.actionSequence;
        if (!nextData.shouldShowSnackbar) {
          return;
        }
        final message = nextData.lastMessage;
        if (message == null || message.isEmpty || !mounted) {
          return;
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      },
    );

    final session = ref.watch(gameSessionControllerProvider).asData?.value;
    final questEngine = ref.read(questEngineProvider);
    final hasQuestAlert = session != null &&
        session.catalog.quests.any(
          (QuestDefinition q) =>
              questEngine.canCompleteQuest(state: session.player, quest: q) ||
              (q.type == QuestType.main &&
                  questEngine.canAcceptQuest(state: session.player, quest: q)),
        );

    final pages = <Widget>[
      widget.questsTab ?? QuestsScreen(onLocateOnMap: _openWorldMapTab),
      widget.worldMapTab ?? const WorldMapScreen(),
      const HomeDashboardScreen(),
      widget.characterTab ?? const CharacterInventoryScreen(),
    ];

    Widget questIcon({required bool selected}) {
      final base = Icon(
        selected ? Icons.assignment : Icons.assignment_outlined,
      );
      if (!hasQuestAlert) {
        return base;
      }
      return Badge(
        key: const Key('quests_nav_badge'),
        backgroundColor: AppColors.cinnabarAccent,
        label: const Text(
          '!',
          style: TextStyle(
            color: AppColors.parchmentText,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: base,
      );
    }

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _currentIndex = index;
          });
          if (index == _homeTabIndex) {
            unawaited(
              ref
                  .read(gameSessionControllerProvider.notifier)
                  .refreshForCurrentDay(),
            );
          }
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: questIcon(selected: false),
            selectedIcon: questIcon(selected: true),
            label: GameMessages.tabQuests,
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: GameMessages.tabRegionMap,
          ),
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: GameMessages.tabDongPhu,
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: GameMessages.tabCharacter,
          ),
        ],
      ),
    );
  }
}
