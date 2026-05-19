import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import '../core/ad_service.dart';
import 'game_button.dart';

class BoostDialog extends StatefulWidget {
  const BoostDialog({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const BoostDialog(),
    );
  }

  @override
  State<BoostDialog> createState() => _BoostDialogState();
}

class _BoostDialogState extends State<BoostDialog> {
  static const double _boostRowFontSize = 20;
  static const double _adButtonWidth = 230;
  static const double _adButtonHeight = 50;

  bool _isWatchingAd = false;

  void _watchAd(String type) async {
    setState(() => _isWatchingAd = true);

    await AdService.instance.showRewardedAd(
      onReward: (reward) {
        if (mounted) {
           if (type == 'life') {
             context.read<GameState>().addLife();
           } else {
             context.read<GameState>().addBoost(type);
           }
           
           ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.read<GameState>().translate('reward_received')),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      onAdClosed: () {
        if (mounted) setState(() => _isWatchingAd = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();

    return AlertDialog(
      backgroundColor: Colors.transparent,
      contentPadding: EdgeInsets.zero,
      insetPadding: const EdgeInsets.symmetric(horizontal: 10),
      content: Container(
        width: 420,
        height: gameState.lives < GameState.maxLives ? 685 : 600,
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/pausebg.webp'),
            fit: BoxFit.fill,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                children: [
                  Text(
                    gameState.translate('my_boosts').toUpperCase(),
                    style: const TextStyle(
                      fontSize: 40,
                      fontFamily: 'SuperAdorable',
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black45, offset: Offset(2, 2), blurRadius: 4)],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        if (gameState.lives < GameState.maxLives)
                          _buildBoostRow(
                            context,
                            'LIFE (WATCH AD)',
                            'assets/images/item_heart.webp',
                            '${gameState.lives}/${GameState.maxLives}',
                            'life',
                            gameState.translate('watch_ad'),
                          ),
                        _buildBoostRow(
                          context,
                          gameState.translate('time_freeze'),
                          'assets/images/time-freeze.png',
                          gameState.timeFreezeBoosts.toString(),
                          'time_freeze',
                          gameState.translate('watch_ad'),
                        ),
                        _buildBoostRow(
                          context,
                          gameState.translate('memory_hint'),
                          'assets/images/memory-hint.png',
                          gameState.memoryBoosts.toString(),
                          'memory_hint',
                          gameState.translate('watch_ad'),
                        ),
                        _buildBoostRow(
                          context,
                          gameState.translate('auto_match'),
                          'assets/images/auto-match.png',
                          gameState.autoMatchBoosts.toString(),
                          'auto_match',
                          gameState.translate('watch_ad'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  GameButton(
                    onPressed: () => Navigator.pop(context),
                    imagePath: 'assets/images/restart.webp',
                    width: 148,
                    height: 70,
                    child: Text(
                      gameState.translate('close'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 32),
                    ),
                  ),
                ],
              ),
            ),
            if (_isWatchingAd)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 20),
                      Text(
                        gameState.translate('watching_ad'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBoostRow(
    BuildContext context,
    String title,
    String iconPath,
    String count,
    String type,
    String watchAdLabel,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(
                iconPath,
                width: 48,
                height: 48,
                errorBuilder: (c, e, s) => const Icon(Icons.flash_on, color: Colors.amber, size: 48),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: _boostRowFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'x$count',
                      style: const TextStyle(
                        color: Colors.amberAccent,
                        fontSize: _boostRowFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: GameButton(
              onPressed: () => _watchAd(type),
              imagePath: 'assets/images/start.webp',
              width: _adButtonWidth,
              height: _adButtonHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(Icons.ondemand_video, color: Colors.white, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      watchAdLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'SuperAdorable',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
