import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/core/services/health_step_service.dart';
import 'package:miles_to_immortality/presentation/providers/providers.dart';
import 'package:miles_to_immortality/presentation/screens/character_creation_screen.dart';
import 'package:miles_to_immortality/presentation/screens/main_navigation_shell.dart';
import 'package:miles_to_immortality/presentation/widgets/debug_step_simulator_panel.dart';
import 'package:miles_to_immortality/presentation/widgets/ink_card.dart';
import 'package:miles_to_immortality/presentation/widgets/status_pill.dart';

/// Màn 1: Splash & Health Connect Permission Gate with graceful Offline fallback.
class SplashPermissionScreen extends ConsumerStatefulWidget {
  const SplashPermissionScreen({super.key, this.onEnterGame});

  final VoidCallback? onEnterGame;

  @override
  ConsumerState<SplashPermissionScreen> createState() =>
      _SplashPermissionScreenState();
}

class _SplashPermissionScreenState
    extends ConsumerState<SplashPermissionScreen> {
  bool _hasTriggeredInitialSync = false;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _triggerInitialSyncIfReady();
    });
  }

  void _triggerInitialSyncIfReady() {
    if (!mounted || _hasTriggeredInitialSync) {
      return;
    }
    final sessionAsync = ref.read(gameSessionControllerProvider);
    if (!sessionAsync.hasValue) {
      return;
    }
    _hasTriggeredInitialSync = true;
    // Perform a silent status check on startup so Android finishes the launch
    // transition cleanly before any OS permission dialog can appear.
    unawaited(_runSync(requestPermissionsIfNeeded: false));
  }

  Future<void> _runSync({required bool requestPermissionsIfNeeded}) async {
    if (!mounted) {
      return;
    }
    setState(() {
      _isSyncing = true;
    });
    try {
      await ref
          .read(gameSessionControllerProvider.notifier)
          .syncHealthSteps(
            requestPermissionsIfNeeded: requestPermissionsIfNeeded,
          );
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  void _enterGame() {
    if (widget.onEnterGame != null) {
      widget.onEnterGame!();
      return;
    }
    final hasCreatedCharacter = ref
            .read(gameSessionControllerProvider)
            .asData
            ?.value
            .player
            .hasCreatedCharacter ??
        false;
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => hasCreatedCharacter
              ? const MainNavigationShell()
              : const CharacterCreationScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<GameSessionState>>(
      gameSessionControllerProvider,
      (AsyncValue<GameSessionState>? previous, AsyncValue<GameSessionState> next) {
        if (next.hasValue && !_hasTriggeredInitialSync) {
          _triggerInitialSyncIfReady();
        }
      },
    );

    final sessionAsync = ref.watch(gameSessionControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: sessionAsync.when(
          loading: () => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    GameMessages.appTitle,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    GameMessages.appSubtitle,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    GameMessages.loadingSession,
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          error: (Object error, StackTrace stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: InkCard(
                title: GameMessages.sessionLoadError,
                borderColor: AppColors.cinnabarAccent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      error.toString(),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        _hasTriggeredInitialSync = false;
                        ref.invalidate(gameSessionControllerProvider);
                      },
                      child: const Text(GameMessages.retryButton),
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (GameSessionState session) {
            final syncStatus = session.lastSyncStatus;
            final isSynced = syncStatus == HealthSyncStatus.synced;
            final primaryLabel = isSynced
                ? GameMessages.enterDongPhuButton
                : GameMessages.continueOfflineButton;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Icon(
                        Icons.landscape_outlined,
                        size: 56,
                        color: AppColors.jadeAccent,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        GameMessages.appTitle,
                        style: theme.textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        GameMessages.appSubtitle,
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      InkCard(
                        title: GameMessages.syncStatusTitle,
                        trailing: _isSyncing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : StatusPill(
                                label: isSynced
                                    ? GameMessages.syncReadyTitle
                                    : GameMessages.syncOfflineTitle,
                                color: isSynced
                                    ? AppColors.jadeAccent
                                    : AppColors.bronzeBorder,
                                filled: true,
                              ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (_isSyncing) ...<Widget>[
                              const LinearProgressIndicator(),
                              const SizedBox(height: 10),
                              Text(
                                GameMessages.syncingSteps,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ] else ...<Widget>[
                              if (session.lastMessage != null &&
                                  session.lastMessage!.isNotEmpty) ...<Widget>[
                                Text(
                                  session.lastMessage!,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 8),
                              ],
                              if (!isSynced)
                                Text(
                                  GameMessages.offlineModeHint,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                            const SizedBox(height: 16),
                            ElevatedButton(
                              key: const Key('splash_enter_game_button'),
                              onPressed: _isSyncing ? null : _enterGame,
                              child: Text(primaryLabel),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              key: const Key('splash_retry_sync_button'),
                              onPressed: _isSyncing
                                  ? null
                                  : () => _runSync(
                                        requestPermissionsIfNeeded: true,
                                      ),
                              child: const Text(GameMessages.retrySyncButton),
                            ),
                          ],
                        ),
                      ),
                      if (kDebugMode) ...<Widget>[
                        const SizedBox(height: 16),
                        const DebugStepSimulatorPanel(),
                      ],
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
