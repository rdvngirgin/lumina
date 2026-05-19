import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/game_state.dart';
import 'game_button.dart';

class PurchaseResultDialog extends StatelessWidget {
  final bool success;
  final String message;

  const PurchaseResultDialog({
    super.key,
    required this.success,
    required this.message,
  });

  static void show(BuildContext context, bool success, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PurchaseResultDialog(
        success: success,
        message: message,
      ),
    );
  }

  static const double _iconBox = 88;
  static const double _titleMinHeight = 84;

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final mq = MediaQuery.sizeOf(context);
    final dialogW = min(mq.width - 36, 360.0);

    final Color accent = success ? Colors.greenAccent : Colors.redAccent;
    final Color glow = success ? Colors.green : Colors.red;
    final iconAsset = success ? 'assets/images/accept.webp' : 'assets/images/cancel.webp';
    final titleKey = success ? 'purchase_success' : 'purchase_failed';

    return AlertDialog(
      backgroundColor: Colors.transparent,
      contentPadding: EdgeInsets.zero,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      content: Container(
        width: dialogW,
        constraints: BoxConstraints(maxHeight: mq.height * 0.72),
        padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/pausebg.webp'),
            fit: BoxFit.fill,
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Başlık: başarı / hata aynı kutu — metin uzunluğu yerleşimi bozmasın
              SizedBox(
                height: _titleMinHeight,
                child: Center(
                  child: Text(
                    gameState.translate(titleKey),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 26,
                      fontFamily: 'SuperAdorable',
                      fontWeight: FontWeight.bold,
                      color: accent,
                      height: 1.15,
                      shadows: const [
                        Shadow(color: Colors.black45, offset: Offset(2, 2), blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ).animate().fadeIn().scale(duration: 400.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: _iconBox,
                  height: _iconBox,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: glow.withValues(alpha: 0.3),
                        blurRadius: 16,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Image.asset(iconAsset, fit: BoxFit.contain),
                  ),
                ),
              ).animate().scale(duration: 600.ms, curve: Curves.elasticOut).shimmer(
                    delay: 500.ms,
                    duration: 1200.ms,
                  ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1.3,
                  shadows: [
                    Shadow(color: Colors.black38, offset: Offset(1, 1), blurRadius: 2),
                  ],
                ),
              ).animate().fadeIn(delay: 300.ms),
              const SizedBox(height: 22),
              Center(
                child: GameButton(
                  onPressed: () => Navigator.pop(context),
                  imagePath: 'assets/images/restart.webp',
                  width: min(dialogW - 48, 200),
                  height: 56,
                  child: Text(
                    gameState.translate('close'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ),
              ).animate().slideY(begin: 0.2, end: 0, delay: 400.ms).fadeIn(),
            ],
          ),
        ),
      ),
    );
  }
}
