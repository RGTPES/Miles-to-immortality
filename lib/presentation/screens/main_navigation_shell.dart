import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/home_dashboard_screen.dart';
import 'package:miles_to_immortality/presentation/screens/region_map_screen.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';

/// Root 4-tab navigation shell listening to [GameSessionState.actionSequence] for SnackBars.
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

class _MainNavigationShellState extends ConsumerState<MainNavigationShell> {
  static const int _nodeActionTabIndex = 2;

  late int _currentIndex;
  late int _lastHandledActionSequence;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _lastHandledActionSequence =
        ref.read(gameSessionControllerProvider).asData?.value.actionSequence ??
            0;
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
      widget.nodeActionTab ??
          const _Batch4bPlaceholderTab(title: GameMessages.tabNodeAction),
      widget.characterTab ??
          const _Batch4bPlaceholderTab(title: GameMessages.tabCharacter),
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

class _Batch4bPlaceholderTab extends StatelessWidget {
  const _Batch4bPlaceholderTab({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: InkCard(
          title: title,
          borderColor: AppColors.bronzeBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                GameMessages.tabBatch4bPlaceholderTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Text(
                GameMessages.tabBatch4bPlaceholderBody,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
