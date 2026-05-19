import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../core/game_state.dart';
import '../core/ad_service.dart';
import 'game_button.dart';

class HeartModal extends StatefulWidget {
  const HeartModal({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const HeartModal(),
    );
  }

  @override
  State<HeartModal> createState() => _HeartModalState();
}

class _HeartModalState extends State<HeartModal> {
  Timer? _timer;
  bool _isWatchingAd = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _watchAd() async {
    setState(() => _isWatchingAd = true);

    await AdService.instance.showRewardedAd(
      onReward: (reward) {
        if (mounted) {
          context.read<GameState>().addLife();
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

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final isFull = gameState.lives >= GameState.maxLives;

    return AlertDialog(
      backgroundColor: Colors.transparent,
      contentPadding: EdgeInsets.zero,
      insetPadding: const EdgeInsets.symmetric(horizontal: 10),
      content: Container(
        width: 420,
        height: 600,
        padding: const EdgeInsets.all(50),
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
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Heart Icon
                  Image.asset('assets/images/item_heart.webp', width: 120),
                  const SizedBox(height: 20),
                  
                  // Lives Count
                  Text(
                    '${gameState.lives} / ${GameState.maxLives}',
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  if (isFull)
                    Text(
                      gameState.translate('lives_full'),
                      style: const TextStyle(fontSize: 24, color: Colors.greenAccent, fontWeight: FontWeight.bold),
                    )
                  else ...[
                    Text(
                      '${gameState.translate('next_life')}: ${_formatDuration(gameState.timeLeftToRegen)}',
                      style: const TextStyle(fontSize: 20, color: Colors.white70),
                    ),
                    const SizedBox(height: 30),
                    GameButton(
                      onPressed: _isWatchingAd ? () {} : _watchAd,
                      imagePath: 'assets/images/restart.webp',
                      width: 280,
                      height: 80,
                      child: Text(
                        _isWatchingAd ? gameState.translate('watching_ad') : gameState.translate('earn_life_ad'),
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 20),
                  
                  // Close button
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
              const Center(child: CircularProgressIndicator(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}
