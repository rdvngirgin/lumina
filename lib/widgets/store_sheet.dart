import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/ad_service.dart';
import '../core/game_state.dart';
import '../core/sound_service.dart';
import 'game_button.dart';
import 'purchase_result_dialog.dart';

class StoreSheet extends StatelessWidget {
  /// Oyun içinden açıldığında verilir: reklam izleyerek kazanılan boost,
  /// genel cüzdana değil sadece bu bölüme eklensin diye üst katmana bildirilir.
  /// Tanımlı değilse varsayılan davranış: `GameState.addBoost` ile cüzdana eklenir.
  final ValueChanged<String>? onAdReward;

  const StoreSheet({super.key, this.onAdReward});

  static const double _rowFontSize = 20;
  static const double _buyButtonWidth = 230;
  static const double _buyButtonHeight = 50;

  static void show(BuildContext context, {ValueChanged<String>? onAdReward}) {
    showDialog(
      context: context,
      builder: (context) => StoreSheet(onAdReward: onAdReward),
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
        height: 620,
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/pausebg.webp'),
            fit: BoxFit.fill,
          ),
        ),
        child: Column(
          children: [
            Text(
              gameState.translate('store').toUpperCase(),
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
                  _buildStoreItem(
                    context,
                    gameState.translate('time_freeze'),
                    '20',
                    'assets/images/time-freeze.png',
                    () => _attemptPurchase(context, 'time_freeze', 20),
                  ),
                  _buildStoreItem(
                    context,
                    gameState.translate('memory_hint'),
                    '25',
                    'assets/images/memory-hint.png',
                    () => _attemptPurchase(context, 'memory_hint', 25),
                  ),
                  _buildStoreItem(
                    context,
                    gameState.translate('auto_match'),
                    '30',
                    'assets/images/auto-match.png',
                    () => _attemptPurchase(context, 'auto_match', 30),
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
    );
  }

  /// Satın almaya çalış; yıldız yetmiyorsa kullanıcıya reklam izleyerek
  /// ücretsiz alma seçeneği sun.
  void _attemptPurchase(BuildContext context, String type, int price) {
    final gameState = context.read<GameState>();
    if (gameState.stars >= price) {
      final success = gameState.spendStars(price);
      if (success) gameState.addBoost(type);
      PurchaseResultDialog.show(
        context,
        success,
        success
            ? gameState.translate('got_boost')
            : gameState.translate('not_enough_stars'),
      );
      return;
    }
    _showWatchAdPrompt(context, type);
  }

  void _showWatchAdPrompt(BuildContext context, String type) {
    final gameState = context.read<GameState>();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final mq = MediaQuery.sizeOf(dialogContext);
        final double dialogW = min(mq.width - 36, 360.0).toDouble();
        return AlertDialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          contentPadding: EdgeInsets.zero,
          content: Container(
            width: dialogW,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/pausebg.webp'),
                fit: BoxFit.fill,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  gameState.translate('not_enough_stars'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.redAccent,
                    fontFamily: 'SuperAdorable',
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  gameState.translate('watch_ad_to_earn'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GameButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      imagePath: 'assets/images/bonus.webp',
                      width: 104,
                      height: 42,
                      child: Text(
                        gameState.translate('no'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    GameButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        _watchAdForBoost(context, type);
                      },
                      imagePath: 'assets/images/start.webp',
                      width: 124,
                      height: 42,
                      child: Text(
                        gameState.translate('watch_ad'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _watchAdForBoost(BuildContext context, String type) async {
    final gameState = context.read<GameState>();
    final sound = context.read<SoundService>();

    bool rewarded = false;
    // Reklam full-screen → sistem ses kanalını alır; BGM'i de duck'layalım.
    await sound.duckBgmHold();
    await AdService.instance.showRewardedAd(
      onReward: (_) => rewarded = true,
      onAdClosed: () {},
    );
    await sound.releaseBgmHold();

    if (!context.mounted) return;
    if (rewarded) {
      if (onAdReward != null) {
        onAdReward!(type);
      } else {
        gameState.addBoost(type);
      }
      PurchaseResultDialog.show(
        context,
        true,
        gameState.translate('got_boost'),
      );
    } else {
      PurchaseResultDialog.show(
        context,
        false,
        gameState.translate('ad_not_available'),
      );
    }
  }

  Widget _buildStoreItem(
    BuildContext context,
    String title,
    String price,
    String iconPath,
    VoidCallback onBuy,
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
                        fontSize: _rowFontSize,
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
              onPressed: onBuy,
              imagePath: 'assets/images/play.webp',
              width: _buyButtonWidth,
              height: _buyButtonHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Image.asset('assets/images/item_star.webp', width: 24, height: 24),
                    const SizedBox(width: 8),
                    Text(
                      price,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'SuperAdorable',
                        shadows: [Shadow(color: Colors.black45, blurRadius: 2, offset: Offset(1, 1))],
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
