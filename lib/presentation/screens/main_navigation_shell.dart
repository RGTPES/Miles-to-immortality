import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/character_inventory_screen.dart';
import 'package:miles_to_immortality/presentation/screens/home_dashboard_screen.dart';
import 'package:miles_to_immortality/presentation/screens/node_action_screen.dart';
import 'package:miles_to_immortality/presentation/screens/region_map_screen.dart';

/// Root 4-tab navigation shell listening to [GameSessionState.actionSequence] for SnackBars
/// and refreshing daily step display automatically across day rollovers.
class MainNavigationShell extends ConsumerStatefulWidget {
  const MainNavigationShell({
    super.key,
    this.initialIndex = 0,
    this.nodeActionTab,
    this.characterTab,
  });

  final int initialIndex;
  final Widget? nodeActionTab;
  final Widget? characterTab;

  @override
  ConsumerState<MainNavigationShell> createState() =>
      _MainNavigationShellState();
}

class _MainNavigationShellState extends ConsumerState<MainNavigationShell>
    with WidgetsBindingObserver {
  static const int _homeTabIndex = 0;
  static const int _nodeActionTabIndex = 2;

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

  void _openNodeActionTab() {
    setState(() {
      _currentIndex = _nodeActionTabIndex;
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

    final pages = <Widget>[
      const HomeDashboardScreen(),
      RegionMapScreen(onEnterNode: _openNodeActionTab),
      widget.nodeActionTab ?? const NodeActionScreen(),
      widget.characterTab ?? const CharacterInventoryScreen(),
    ];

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
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: GameMessages.tabDongPhu,
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: GameMessages.tabRegionMap,
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: GameMessages.tabNodeAction,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: GameMessages.tabCharacter,
          ),
        ],
      ),
    );
  }
}
