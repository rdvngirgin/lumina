import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import '../core/sound_service.dart';
import 'game_button.dart';

class SettingsModal extends StatelessWidget {
  const SettingsModal({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const SettingsModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final mq = MediaQuery.sizeOf(context);
    final maxW = min(mq.width - 28, 400.0);
    final maxH = mq.height * 0.88;
    // Yatay: içerik kenarlara yapışmasın (Switch / dil satırı için nefes payı).
    final padH = mq.height < 640 ? 30.0 : 38.0;
    final padV = mq.height < 640 ? 22.0 : 36.0;

    return AlertDialog(
      backgroundColor: Colors.transparent,
      contentPadding: EdgeInsets.zero,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
        child: Container(
          width: maxW,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            image: const DecorationImage(
              image: AssetImage('assets/images/pausebg.webp'),
              fit: BoxFit.fill,
            ),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padH, padV, padH, padV),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              Text(
                gameState.translate('settings'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
                ),
              ),
              SizedBox(height: mq.height < 640 ? 14 : 20),
              
              // Sound Toggle
              _buildSettingRow(
                context,
                gameState.translate('sound'),
                gameState.isSoundEnabled ? Icons.volume_up : Icons.volume_off,
                gameState.isSoundEnabled,
                () {
                  gameState.toggleSound();
                  context.read<SoundService>().isEnabled =
                      gameState.isSoundEnabled;
                },
              ),

              // Music Toggle
              _buildSettingRow(
                context,
                gameState.translate('music'),
                gameState.isMusicEnabled
                    ? Icons.music_note
                    : Icons.music_off,
                gameState.isMusicEnabled,
                () {
                  gameState.toggleMusic();
                  context
                      .read<SoundService>()
                      .setMusicEnabled(gameState.isMusicEnabled);
                },
              ),

              // Vibration Toggle
              _buildSettingRow(
                context,
                gameState.translate('vibration'),
                Icons.vibration,
                gameState.isVibrationEnabled,
                () => gameState.toggleVibration(),
              ),
              
              // Language Picker
              SizedBox(height: mq.height < 640 ? 6 : 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    gameState.translate('language'),
                    style: const TextStyle(color: Colors.white, fontSize: 18),
                  ),
                  Row(
                    children: [
                      _buildLanguageButton(context, 'EN', gameState.languageCode == 'en', () => gameState.setLanguage('en')),
                      const SizedBox(width: 10),
                      _buildLanguageButton(context, 'TR', gameState.languageCode == 'tr', () => gameState.setLanguage('tr')),
                    ],
                  ),
                ],
              ),
              
              Divider(color: Colors.white24, height: mq.height < 640 ? 22 : 28),
              
              // Version Info
              Text(
                '${gameState.translate('version')}: 1.0.0 (Build 1)',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 14),
              ),
              
              SizedBox(height: mq.height < 640 ? 14 : 20),
              
              Center(
                child: GameButton(
                  onPressed: () => Navigator.pop(context),
                  imagePath: 'assets/images/restart.webp',
                  width: min(maxW - padH * 2, 160.0),
                  height: mq.height < 640 ? 58 : 64,
                  child: Text(
                    gameState.translate('close'),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: mq.height < 640 ? 26 : 30,
                    ),
                  ),
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingRow(BuildContext context, String title, IconData icon, bool value, VoidCallback onToggle) {
    final tight = MediaQuery.sizeOf(context).height < 640;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: tight ? 4.0 : 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 24),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 18)),
            ],
          ),
          Switch(
            value: value,
            onChanged: (v) => onToggle(),
            activeColor: Colors.greenAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageButton(BuildContext context, String label, bool isActive, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.white10,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white54),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.blue : Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
