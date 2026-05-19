import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/ad_service.dart';
import '../core/game_state.dart';
import '../core/level_service.dart';
import '../core/sound_service.dart';
import '../widgets/game_button.dart';
import '../widgets/heart_modal.dart';
import '../widgets/store_sheet.dart';

class GameScreen extends StatefulWidget {
  final int level;
  final Set<String> initialBoosts;

  const GameScreen({super.key, required this.level, this.initialBoosts = const {}});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

/// Dialog genişliği — kenar payı bırakıp ekranı verimli kullanır.
double _gameDialogWidth(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return min(w - 28, 560);
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late AnimationController _highlightController;
  late LevelModel _levelData;
  late List<String> _items;
  List<int> _flippedIndices = [];
  List<int> _matchedIndices = [];
  int _movesLeft = 0;
  int _timeLeft = 0;
  int _maxTime = 0;
  int _score = 0;
  Timer? _timer;
  bool _isChecking = false;
  bool _isGameOver = false;
  bool _isPaused = false;
  int _timeFreezeRemaining = 0;
  final Set<String> _usedBoosts = {};
  bool _freeHintAvailable = true;
  bool _isExiting = false;
  SoundService? _soundService;

  /// Bu bölüm için kullanılabilir boost sayıları (cüzdandan ayrı tutulur).
  /// Bölüm başlarken [widget.initialBoosts] ile doldurulur; oyun sırasında
  /// store'dan satın alınanlar bu sayıya eklenir.
  final Map<String, int> _levelBoosts = {
    'time_freeze': 0,
    'memory_hint': 0,
    'auto_match': 0,
  };

  /// [_levelBoosts] içinden reklam izlenerek kazanılan kısmı. Bu boost'lar
  /// cüzdana eklenmemiştir; kullanılırsa cüzdandan düşülmemeli, kullanılmazsa
  /// bölüm bitince kaybolur.
  final Map<String, int> _adLevelBoosts = {
    'time_freeze': 0,
    'memory_hint': 0,
    'auto_match': 0,
  };

  @override
  void initState() {
    super.initState();
    _highlightController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _levelData = LevelService.getLevel(widget.level);
    _setupGame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _soundService ??= context.read<SoundService>();
    // BGM artık Splash'te başlıyor ve tüm uygulama boyunca çalıyor. Burada
    // sadece ses ayarını senkronla.
    final gs = context.read<GameState>();
    _soundService!.isEnabled = gs.isSoundEnabled;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _highlightController.dispose();
    super.dispose();
  }

  void _setupGame({bool isRestart = false}) {
    if (isRestart) {
      _timer?.cancel();
      _flippedIndices.clear();
      _matchedIndices.clear();
      _isGameOver = false;
      _isPaused = false;
      _isChecking = false;
    }

    _movesLeft = _levelData.moveLimit ?? 999;
    _maxTime = _levelData.timeLimit ?? 999;
    
    // Reset Boosts for this attempt
    _timeFreezeRemaining = 0;
    _freeHintAvailable = true; // Always 1 free per level
    if (isRestart) _usedBoosts.clear();

    // Bölüm başındaki seçilen boost'ları level-sayacına yaz (her biri 1).
    _levelBoosts['time_freeze'] = widget.initialBoosts.contains('time_freeze') ? 1 : 0;
    _levelBoosts['memory_hint'] = widget.initialBoosts.contains('memory_hint') ? 1 : 0;
    _levelBoosts['auto_match'] = widget.initialBoosts.contains('auto_match') ? 1 : 0;
    _adLevelBoosts['time_freeze'] = 0;
    _adLevelBoosts['memory_hint'] = 0;
    _adLevelBoosts['auto_match'] = 0;
    
    _timeLeft = _maxTime;
    
    // Select assets
    List<String> pool = _getAssetPool();
    int pairsCount = (_levelData.rows * _levelData.cols) ~/ 2;
    List<String> gamePool = (pool..shuffle()).take(pairsCount).toList();
    _items = [...gamePool, ...gamePool]..shuffle();
 
    _startTimer();
 
    if (isRestart) setState(() {});
  }

  void _applyMemoryHint() {
    if (!mounted) return;
    setState(() => _isChecking = true);
    setState(() => _flippedIndices = List.generate(_items.length, (i) => i));

    // Dynamic duration based on level difficulty
    int durationMs = 3000;
    if (widget.level > 30) {
      durationMs = 1500;
    } else if (widget.level > 10) {
      durationMs = 2000;
    }

    Future.delayed(Duration(milliseconds: durationMs), () {
      if (mounted) {
        setState(() {
          _flippedIndices.clear();
          _isChecking = false;
        });
      }
    });
  }

  Future<void> _applyAutoMatch() async {
    if (_isChecking || _isGameOver || _isPaused) return;

    // Find the first available un-matched pair
    int? idx1;
    int? idx2;
    
    for (int i = 0; i < _items.length; i++) {
      if (!_matchedIndices.contains(i)) {
        String item = _items[i];
        int pairIdx = -1;
        for (int j = 0; j < _items.length; j++) {
          if (i != j && _items[j] == item && !_matchedIndices.contains(j)) {
            pairIdx = j;
            break;
          }
        }
        if (pairIdx != -1) {
          idx1 = i;
          idx2 = pairIdx;
          break;
        }
      }
    }

    if (idx1 != null && idx2 != null) {
      final soundService = context.read<SoundService>();
      setState(() => _isChecking = true);
      
      // Flip the first card sequentially
      setState(() => _flippedIndices.add(idx1!));
      soundService.playClick();
      await Future.delayed(const Duration(milliseconds: 600));

      // Flip its match
      setState(() => _flippedIndices.add(idx2!));
      soundService.playClick();
      await Future.delayed(const Duration(milliseconds: 800));

      // Consolidate the match and clear temp flip state
      setState(() {
        _matchedIndices.addAll([idx1!, idx2!]);
        _flippedIndices.clear();
        _isChecking = false;
      });
      soundService.playMatch();
      
      // Check for instant win after auto-match
      if (_matchedIndices.length == _items.length) {
        _gameOver(true);
      }
    }
  }

  List<String> _getAssetPool() {
    switch (_levelData.category) {
      case 'animal':
        return _generateAssets('animal', ['bumblebee', 'guanacoc', 'maine_coon', 'malabar_rose', 'maltese', 'monkey', 'muskellunge', 'red_fox', 'tarantula', 'wathog']);
      case 'flag':
        return _generateAssets('flag', ['brazil', 'france', 'germany', 'portugal', 'south_korea', 'spanish', 'swiss', 'turkey', 'united_kingdom', 'united_states']);
      case 'food':
        return _generateAssets('food', ['beef_wellington', 'burrito', 'cheeseburger', 'chicken_wing', 'eggplant_parmesan', 'hot_dog', 'pastrami_sandwich', 'pizza_slice', 'rendang', 'salted_caramel_ice_cream']);
      case 'space':
        return _generateAssets('space', ['allien_egg', 'earth', 'galatic_center', 'greenhouse', 'mars', 'meteorite', 'rocket', 'satelite', 'saturn', 'sun']);
      case 'vehicle':
        return _generateAssets('vehicle', ['aeroplane', 'catamaran', 'digger', 'f_16', 'fireboat', 'jeep', 'motorcycle', 'mountainbike', 'race_car', 'segway']);
      case 'fruit':
        return _generateAssets('fruit', ['apple', 'peach', 'plum', 'strawberry', 'kiwi', 'banana', 'pomegranate', 'orange', 'watermelon', 'cherries']);
      case 'sport':
        return _generateAssets('sport', ['rugby', 'soccer', 'basketball', 'volleyball', 'golf', 'dartboard', 'tennis', 'cycling', 'martial_arts', 'racing']);
      case 'music':
        return _generateAssets('music', ['guitar', 'drum_kit', 'violin', 'piano', 'saxophone', 'snare_drum', 'trumpet', 'xylophone', 'recorder', 'harmonica']);
      case 'tool':
        return _generateAssets('tool', ['hammer', 'ladder', 'shovel', 'brush', 'megaphone', 'scissors', 'paint_bucket', 'rope', 'rake', 'pliers']);
      case 'weather':
        return _generateAssets('weather', ['rainstorm', 'sun', 'rainbow', 'air', 'snow', 'tornado', 'typhoon', 'summer', 'umbrella', 'sunny']);
      default:
        return _generateAssets('animal', ['bumblebee', 'guanacoc', 'maine_coon', 'malabar_rose', 'maltese', 'monkey', 'muskellunge', 'red_fox', 'tarantula', 'wathog']);
    }
  }

  List<String> _generateAssets(String prefix, List<String> names) {
    // Tüm kart görselleri artık WebP (256×256, q85) — eski .png'ler silindi.
    return names.map((name) => 'assets/images/${prefix}_$name.webp').toList();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isPaused || _isGameOver) return;
      setState(() {
        if (_timeFreezeRemaining > 0) {
          _timeFreezeRemaining--;
        } else if (_timeLeft > 0) {
          _timeLeft--;
        } else {
          _gameOver(false);
        }
      });
    });
  }


  int _calculateStars() {
    double timeProgress = _timeLeft / _maxTime;
    
    if (_levelData.moveLimit != null && _levelData.moveLimit! > 0) {
      double movesProgress = _movesLeft / _levelData.moveLimit!;
      // Weighted average: 60% time, 40% moves for a more dynamic result
      double totalProgress = (timeProgress * 0.6) + (movesProgress * 0.4);
      if (totalProgress >= 0.8) return 3;
      if (totalProgress >= 0.5) return 2;
    } else {
      // Levels 1-100 (Time only, but stricter thresholds)
      if (timeProgress >= 0.85) return 3;
      if (timeProgress >= 0.55) return 2;
    }
    return 1;
  }

  void _onCardTap(int index) {
    if (_isPaused || _isGameOver || _isChecking || _matchedIndices.contains(index) || _flippedIndices.contains(index)) return;

    setState(() {
      _flippedIndices.add(index);
      if (_flippedIndices.length == 2) {
        if (_movesLeft != 999) {
          _movesLeft--;
          if (_movesLeft <= 0 && _matchedIndices.length < _items.length - 2) {
            _gameOver(false);
            return;
          }
        }
        _checkMatch();
      }
    });
  }

  void _checkMatch() {
    _isChecking = true;
    int idx1 = _flippedIndices[0];
    int idx2 = _flippedIndices[1];

    if (_items[_flippedIndices[0]] == _items[_flippedIndices[1]]) {
      _score += 100;
      _matchedIndices.addAll(_flippedIndices);
      _flippedIndices.clear();
      _isChecking = false;
      context.read<SoundService>().playMatch();
      if (_matchedIndices.length == _items.length) {
        _gameOver(true);
      }
    } else {
      context.read<SoundService>().playUnmatch();
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) {
          setState(() {
            _flippedIndices.clear();
            _isChecking = false;
          });
        }
      });
    }
  }

  void _gameOver(bool won) {
    if (_isGameOver) return;
    setState(() => _isGameOver = true);
    _timer?.cancel();
    
    int stars = 0;
    if (won) {
      stars = _calculateStars();
      context.read<SoundService>().playWin();
    } else {
      context.read<SoundService>().playFail();
      context.read<GameState>().useLife();
    }

    _showGameOverDialog(won, stars);
  }

  void _showGameOverDialog(bool won, int starsWon) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
        contentPadding: EdgeInsets.zero,
        content: Container(
          width: _gameDialogWidth(dialogContext),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.72,
          ),
          padding: EdgeInsets.fromLTRB(28, won ? 22 : 40, 28, 28),
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage('assets/images/pausebg.webp'), fit: BoxFit.fill),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              SizedBox(height: won ? 24 : 8),
              Text(
                won ? context.read<GameState>().translate('level_clear') : context.read<GameState>().translate('game_over'),
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'SuperAdorable'),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: won ? 6 : 14),
              if (won) ...[
                SizedBox(
                  width: double.infinity,
                  child: _buildAnimatedStars(context, starsWon),
                ),
              ] else ...[
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/item_heart_broken.webp',
                        width: 100,
                        height: 100,
                      ).animate().scale(duration: 500.ms, curve: Curves.bounceOut).shake(hz: 8),
                      const SizedBox(height: 10),
                      Text(
                        context.read<GameState>().translate('life_lost'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 22, fontFamily: 'SuperAdorable'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              GameButton(
                onPressed: () {
                  if (won) {
                    context.read<GameState>().completeLevel(widget.level, starsWon);
                    setState(() => _isExiting = true);
                    Navigator.pop(context); // Close dialog
                    Navigator.pop(context); // Back to map
                    // Her 5 bölümde bir interstitial reklam göster.
                    if (widget.level % 5 == 0) {
                      AdService.instance.showInterstitialAd();
                    }
                  } else {
                    if (context.read<GameState>().lives > 0) {
                      Navigator.pop(context); // Close dialog
                      _setupGame(isRestart: true);
                    } else {
                      HeartModal.show(context);
                    }
                  }
                },
                imagePath: won ? 'assets/images/start.webp' : 'assets/images/restart.webp',
                width: min(
                  _gameDialogWidth(dialogContext) - 56,
                  won ? 210.0 : 260.0,
                ).toDouble(),
                height: won ? 50 : 62,
                child: Text(
                  won ? context.read<GameState>().translate('continue') : context.read<GameState>().translate('try_again'),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: won ? 17 : 20,
                  ),
                ),
              ),
              if (!won) ...[
                const SizedBox(height: 12),
                GameButton(
                  onPressed: () {
                    setState(() => _isExiting = true);
                    Navigator.pop(dialogContext); // Close dialog
                    Navigator.pop(context); // Back to map
                  },
                  imagePath: 'assets/images/pause_mainmenu.webp',
                  width: min(
                    _gameDialogWidth(dialogContext) - 56,
                    220.0,
                  ).toDouble(),
                  height: 52,
                  child: Text(
                    context.read<GameState>().translate('levels_title').toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedStars(BuildContext context, int count) {
    final gs = context.read<GameState>();
    final walletStars = GameState.walletStarsRewardForPerformance(count);
    final walletLine =
        gs.translate('stars_wallet_gained').replaceAll('{n}', '$walletStars');

    List<Widget> earnedLine() => [
          const SizedBox(height: 12),
          _starsWalletLine(walletLine),
        ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 320.0;

        /// 2-yıldız durumunda iki yıldızın birbirine overlap miktarı (genişliğin oranı).
        const double twoStarOverlap = 0.22;

        if (count == 1) {
          final sz = min(190.0, maxW * 0.52);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: sz + 2,
                child: Center(
                  child: _buildVictoryStar(sz)
                      .animate()
                      .scale(duration: 500.ms, curve: Curves.bounceOut)
                      .fadeIn()
                      .shimmer(delay: 1.2.seconds),
                ),
              ),
              ...earnedLine(),
            ],
          );
        }

        if (count == 2) {
          final double sz = min(132.0, maxW / (2 - twoStarOverlap));
          final double totalW = sz * (2 - twoStarOverlap);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: sz + 2,
                width: totalW,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: 0,
                      child: _buildVictoryStar(sz)
                          .animate()
                          .scale(duration: 400.ms, curve: Curves.bounceOut)
                          .fadeIn(),
                    ),
                    Positioned(
                      right: 0,
                      child: _buildVictoryStar(sz)
                          .animate()
                          .scale(delay: 300.ms, duration: 400.ms, curve: Curves.bounceOut)
                          .fadeIn(),
                    ),
                  ],
                ),
              ),
              ...earnedLine(),
            ],
          );
        }

        // 3 yıldız: referans görseldeki gibi — ortanca yıldız belirgin büyük
        // ve yukarıda, yan yıldızlar küçük + alçak + ortancanın altına hafifçe
        // overlap ederek oturuyor (podyum hissi).
        const double sideRatio = 0.62;
        const double overlapRatio = 0.55; // yan yıldız genişliğinin overlap payı (çok sıkı podyum)
        const double raiseRatio = 0.14;   // ortanca yıldızın yan yıldızların arasına ne kadar ineceği (mid boyutuna göre)
        const double sideTilt = 0.18;      // ~10° dışa tilt

        // Ortanca + yan boyutlarını satıra sığacak şekilde hesapla.
        // Toplam span = midS + 2*(sideS - overlap) = midS + 2*sideS*(1 - overlapRatio)
        double midS = min(160.0, maxW / (1 + 2 * sideRatio * (1 - overlapRatio)));
        double sideS = (midS * sideRatio).clamp(60.0, 110.0).toDouble();
        double span = midS + 2 * sideS * (1 - overlapRatio);
        if (span > maxW && span > 0) {
          final s = maxW / span;
          midS *= s;
          sideS *= s;
        }

        final double totalW = midS + 2 * sideS * (1 - overlapRatio);
        final double raise = midS * raiseRatio;
        final double stackH = midS + raise;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: stackH + 6,
              width: totalW,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  // Sol yan yıldız (ortancanın arkasında, aşağıda)
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: Transform.rotate(
                      angle: -sideTilt,
                      child: _buildVictoryStar(sideS)
                          .animate()
                          .scale(duration: 400.ms, curve: Curves.bounceOut)
                          .fadeIn(),
                    ),
                  ),
                  // Sağ yan yıldız (ortancanın arkasında, aşağıda)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Transform.rotate(
                      angle: sideTilt,
                      child: _buildVictoryStar(sideS)
                          .animate()
                          .scale(delay: 400.ms, duration: 400.ms, curve: Curves.bounceOut)
                          .fadeIn(),
                    ),
                  ),
                  // Ortanca yıldız — en üstte, daha büyük ve yukarıda
                  Positioned(
                    bottom: raise,
                    child: _buildVictoryStar(midS)
                        .animate()
                        .scale(delay: 800.ms, duration: 500.ms, curve: Curves.bounceOut)
                        .fadeIn()
                        .shimmer(delay: 1.5.seconds),
                  ),
                ],
              ),
            ),
            ...earnedLine(),
          ],
        );
      },
    );
  }

  /// [GameState.walletStarsRewardForPerformance] ile aynı miktarda cüzdan yıldızı.
  Widget _starsWalletLine(String walletLine) {
    return Text(
      walletLine,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: Colors.amber.shade200,
        fontFamily: 'SuperAdorable',
        letterSpacing: 0.4,
        shadows: const [Shadow(color: Colors.black54, blurRadius: 3, offset: Offset(0, 1))],
      ),
    );
  }

  Widget _buildVictoryStar(double size) {
    return Image.asset(
      'assets/images/item_star.webp',
      width: size,
      height: size,
    );
  }

  void _togglePause() {
    if (_isGameOver) return;
    setState(() => _isPaused = !_isPaused);
    if (_isPaused) {
      _showPauseModal();
    }
  }

  void _showPauseModal() {
    final gameState = context.read<GameState>();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        // Diğer modallarla (purchase_result_dialog, confirmation) aynı
        // ölçüler ve kenar boşlukları: 360 max genişlik, 22/24 padding.
        final mq = MediaQuery.sizeOf(dialogContext);
        final double dialogW = min(mq.width - 36, 360.0).toDouble();
        final double btnW = min(dialogW - 48, 220.0).toDouble();
        return PopScope(
          canPop: false,
          child: AlertDialog(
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
                    gameState.translate('paused'),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFamily: 'SuperAdorable',
                    ),
                  ),
                  const SizedBox(height: 22),
                  _buildPauseButton(gameState.translate('restart'), 'assets/images/pause_restart.webp', btnW, () {
                    _showConfirmationDialog(
                      title: gameState.translate('restart'),
                      message: gameState.translate('lose_life_warning'),
                      onConfirm: () {
                        if (context.read<GameState>().lives > 0) {
                          context.read<GameState>().useLife();
                          Navigator.pop(context); // Close confirm
                          Navigator.pop(context); // Close pause
                          _setupGame(isRestart: true);
                        } else {
                          HeartModal.show(context);
                        }
                      },
                    );
                  }),
                  const SizedBox(height: 10),
                  _buildPauseButton(gameState.translate('main_menu'), 'assets/images/pause_mainmenu.webp', btnW, () {
                    _showConfirmationDialog(
                      title: gameState.translate('main_menu'),
                      message: gameState.translate('lose_life_warning'),
                      onConfirm: () {
                        context.read<GameState>().useLife();
                        Navigator.pop(context); // Close confirm
                        Navigator.pop(context); // Close pause
                        Navigator.pop(context); // Back to map
                      },
                    );
                  }),
                  const SizedBox(height: 10),
                  _buildPauseButton(gameState.translate('resume'), 'assets/images/pause_exit.webp', btnW, () {
                    Navigator.pop(context);
                    _togglePause();
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showConfirmationDialog({required String title, required String message, required VoidCallback onConfirm}) {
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
              image: DecorationImage(image: AssetImage('assets/images/pausebg.webp'), fit: BoxFit.fill),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'SuperAdorable'),
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, height: 1.35, color: Colors.white, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GameButton(
                      onPressed: () => Navigator.pop(context),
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
                      onPressed: onConfirm,
                      imagePath: 'assets/images/start.webp',
                      width: 104,
                      height: 42,
                      child: Text(
                        gameState.translate('yes'),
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

  Widget _buildPauseButton(String label, String image, double width, VoidCallback onTap) {
    return GameButton(
      onPressed: onTap,
      imagePath: image,
      width: width,
      height: 48,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
          height: 1.15,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        if (!_isGameOver) {
           _togglePause();
        } else {
           Navigator.pop(context);
        }
      },
      child: _isExiting
        ? Scaffold(body: Container(decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/images/ingame-bg.png'), fit: BoxFit.cover))))
        : Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage('assets/images/ingame-bg.png'), fit: BoxFit.cover),
          ),
          // HUD'ların dekoratif ahşap görseli ekran kenarlarına (dinamik ada /
          // home indicator dahil) kadar uzansın; içindeki etkileşimli içerik
          // ise güvenli alanda kalsın. SafeArea burada sarılmıyor — safeTop/
          // safeBottom değerleri HUD widget'ları içinde işleniyor.
          child: Stack(
            children: [
              // Main Game Column
              Column(
                children: [
                  // 1. Top HUD (Wood Roof & Action Buttons integrated)
                  _buildTopHUD(context),

                  // 3. Grid — fills the remaining vertical space so the
                  // column never overflows on small screens.
                  Expanded(
                    child: Center(child: _buildGameGrid()),
                  ),

                  // 4. Bottom HUD (Wood Platform)
                  _buildBottomHUD(context),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pauses the in-game timer and opens the store dialog. Timer resumes
  /// when the store is dismissed. BGM keeps playing normally. Any boosts
  /// purchased while the store was open are added to this level's usable
  /// counts (shown in the bottom HUD).
  Future<void> _openStore() async {
    if (_isGameOver) return;
    final bool wasPausedBefore = _isPaused;
    if (!wasPausedBefore) {
      setState(() => _isPaused = true);
    }

    // Snapshot wallet counts so we can diff after the store closes.
    final gs = context.read<GameState>();
    final int walletTfBefore = gs.timeFreezeBoosts;
    final int walletMhBefore = gs.memoryBoosts;
    final int walletAmBefore = gs.autoMatchBoosts;

    await showDialog(
      context: context,
      builder: (_) => StoreSheet(
        onAdReward: (type) {
          // Reklamla kazanılan boost cüzdana eklenmez; sadece bu bölüm için geçerli.
          if (!mounted) return;
          setState(() {
            _levelBoosts[type] = (_levelBoosts[type] ?? 0) + 1;
            _adLevelBoosts[type] = (_adLevelBoosts[type] ?? 0) + 1;
          });
        },
      ),
    );
    if (!mounted) return;

    // Mid-level purchases: wallet count increased → add the delta to level.
    final int tfBought = gs.timeFreezeBoosts - walletTfBefore;
    final int mhBought = gs.memoryBoosts - walletMhBefore;
    final int amBought = gs.autoMatchBoosts - walletAmBefore;
    if (tfBought > 0) _levelBoosts['time_freeze'] = (_levelBoosts['time_freeze'] ?? 0) + tfBought;
    if (mhBought > 0) _levelBoosts['memory_hint'] = (_levelBoosts['memory_hint'] ?? 0) + mhBought;
    if (amBought > 0) _levelBoosts['auto_match'] = (_levelBoosts['auto_match'] ?? 0) + amBought;

    if (!wasPausedBefore && _isPaused && !_isGameOver) {
      setState(() => _isPaused = false);
    } else if (tfBought + mhBought + amBought > 0) {
      setState(() {}); // reflect new level boost counts in the HUD
    }
  }

  /// Wallet-stars pill — matches the timer's size and pill design
  /// (`ingame-timebg.png` bar with in-row icon + number). Tapping opens
  /// the store (which pauses the timer).
  Widget _buildStarsPill({
    required double hudWidth,
    required double hudHeight,
    required int stars,
  }) {
    final double pillW = hudWidth * 0.28;
    final double pillH = hudHeight * 0.3;
    final double iconSize = pillH * 1.35; // slight overshoot; handled by FittedBox alignment

    return GestureDetector(
      onTap: _openStore,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pill bar (same asset as the timer).
          Container(
            width: pillW,
            height: pillH,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/ingame-timebg.png'),
                fit: BoxFit.fill,
              ),
            ),
            child: Row(
              children: [
                FittedBox(
                  fit: BoxFit.contain,
                  child: Image.asset(
                    'assets/images/item_star.webp',
                    width: iconSize,
                    height: iconSize,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$stars',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: pillH * 0.85,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'SuperAdorable',
                        shadows: const [
                          Shadow(color: Colors.black54, blurRadius: 3, offset: Offset(0, 1)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHUD(BuildContext context) {
    final gameState = context.watch<GameState>();
    final String categoryName =
        gameState.translate('cat_${_levelData.category}');
    // iPhone dinamik ada / çentik yüksekliği. Dekoratif ahşap görsel bu kadar
    // yukarı uzatılır; etkileşimli içerik ise bu kadar aşağıdan başlar.
    final double safeTop = MediaQuery.of(context).padding.top;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Asset is 1080x284 but we render it taller so there's more room
        // for the level/category strip above the score+timer row.
        final double hudWidth = constraints.maxWidth;
        final double hudHeight = hudWidth * (360 / 1080);
        final double totalHeight = hudHeight + safeTop;

        return SizedBox(
          width: hudWidth,
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
            // 1. Wood HUD Background — dekoratif görsel ekran üst kenarına kadar
            // uzanacak şekilde safeTop miktarınca yukarı esnetilir.
            Image.asset(
              'assets/images/ingame-top-hud.png',
              width: hudWidth,
              height: totalHeight,
              fit: BoxFit.fill,
            ),

            // Level + Category strip (top of the wood roof)
            Positioned(
              top: safeTop + hudHeight * 0.04,
              left: 0,
              right: 0,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${gameState.translate('level')} ${widget.level}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: hudHeight * 0.16,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'SuperAdorable',
                        letterSpacing: 1,
                        shadows: const [
                          Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 1)),
                        ],
                      ),
                    ),
                    SizedBox(width: hudHeight * 0.08),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: hudHeight * 0.07,
                        vertical: hudHeight * 0.015,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        categoryName.toUpperCase(),
                        style: TextStyle(
                          color: Colors.amber,
                          fontSize: hudHeight * 0.11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // 2. HUD Overlay Content (Positioned relative to height)
            Positioned(
              top: safeTop + hudHeight * 0.3, // User-adjusted vertical position
              left: 50,
              right: 50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                   // 1. Wallet stars pill — custom built (no score asset).
                   _buildStarsPill(
                     hudWidth: hudWidth,
                     hudHeight: hudHeight,
                     stars: gameState.stars,
                   ),
                  
                  // 2. Timer Component (Progress Bar + External Text)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Progress Bar with its own background
                      Container(
                        width: hudWidth * 0.28,
                        height: hudHeight * 0.3, // Preserving user's height adjustment
                        decoration: const BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage('assets/images/ingame-timebg.png'),
                            fit: BoxFit.fill,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final double maxWidth = constraints.maxWidth;
                            final double maxHeight = 22.5;
                            final double progressFactor = _maxTime > 0 ? (_timeLeft / _maxTime).clamp(0.0, 1.0) : 0.0;
                            final bool isUrgent = _timeLeft < 10;

                            return TweenAnimationBuilder<double>(
                              duration: const Duration(seconds: 1),
                              curve: Curves.linear,
                              tween: Tween<double>(begin: progressFactor, end: progressFactor),
                              builder: (context, factor, child) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(50),
                                  child: Stack(
                                    children: [
                                      // 1. The Masking Layer (Prevents Squishing)
                                      ClipRect(
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          widthFactor: factor,
                                          child: SizedBox(
                                            width: maxWidth,
                                            height: maxHeight,
                                            child: Stack(
                                              children: [
                                                // A. Base Candy Gradient Fill
                                                Container(
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      colors: isUrgent 
                                                        ? [Colors.redAccent, Colors.red.shade900] 
                                                        : [const Color(0xFFFF4081), const Color(0xFFF44336)],
                                                      begin: Alignment.topCenter,
                                                      end: Alignment.bottomCenter,
                                                    ),
                                                  ),
                                                ),
                                                
                                                // B. Diagonal Candy Stripes Layer (Static relative to bar)
                                                Positioned.fill(
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                        begin: const Alignment(-1.0, -1.0),
                                                        end: const Alignment(-0.8, -0.8), // Adjust angle
                                                        tileMode: TileMode.repeated,
                                                        colors: [
                                                          Colors.white.withOpacity(0.12),
                                                          Colors.white.withOpacity(0.12),
                                                          Colors.transparent,
                                                          Colors.transparent,
                                                        ],
                                                        stops: const [0.0, 0.5, 0.5, 1.0],
                                                      ),
                                                    ),
                                                  ),
                                                ),

                                                // C. Dynamic Sweeping Shine Effect
                                                AnimatedBuilder(
                                                  animation: _highlightController,
                                                  builder: (context, _) {
                                                    return Container(
                                                      decoration: BoxDecoration(
                                                        gradient: LinearGradient(
                                                          begin: Alignment(-2.0 + (_highlightController.value * 4.0), -1.0),
                                                          end: Alignment(-1.0 + (_highlightController.value * 4.0), 1.0),
                                                          colors: [
                                                            Colors.white.withOpacity(0.0),
                                                            Colors.white.withOpacity(0.35),
                                                            Colors.white.withOpacity(0.0),
                                                          ],
                                                          stops: const [0.4, 0.5, 0.6],
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                                
                                                // D. Top Gloss Sheen Overlay (Fixed)
                                                Positioned(
                                                  top: 2,
                                                  left: 2,
                                                  right: 2,
                                                  height: maxHeight * 0.4,
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      borderRadius: BorderRadius.circular(50),
                                                      gradient: LinearGradient(
                                                        colors: [
                                                          Colors.white.withOpacity(0.4),
                                                          Colors.white.withOpacity(0.0),
                                                        ],
                                                        begin: Alignment.topCenter,
                                                        end: Alignment.bottomCenter,
                                                      ),
                                                    ),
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
                              },
                            );
                          },
                        ),
                      ),

                      // Timer Text (Stable Fixed Width to prevent jitter)
                      SizedBox(
                        width: hudWidth * 0.14,
                        child: Center(
                          child: Text(
                            '${(_timeLeft ~/ 60)}:${(_timeLeft % 60).toString().padLeft(2, "0")}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: hudHeight * 0.16,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'SuperAdorable',
                              shadows: const [Shadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 1))],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 3. Action Row (Pause) — centered, as originally placed.
            Positioned(
              top: safeTop + hudHeight * 0.72,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(width: 15),
                  GestureDetector(
                    onTap: _togglePause,
                    child: Image.asset(
                      'assets/images/pause.webp',
                      width: hudHeight * 0.5,
                      height: hudHeight * 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
          ),
        );
      },
    );
  }

  /// Bölüm içi boost kullanımı. Reklamla kazanılan kontenjan varsa önce
  /// onu düşer (cüzdana dokunmaz); yoksa cüzdandan da 1 düşer.
  void _consumeLevelBoost(String type) {
    if ((_adLevelBoosts[type] ?? 0) > 0) {
      _adLevelBoosts[type] = (_adLevelBoosts[type] ?? 1) - 1;
    } else {
      context.read<GameState>().consumeBoost(type);
    }
    _levelBoosts[type] = (_levelBoosts[type] ?? 1) - 1;
  }

  // Helper method for the Hint (?) button
  void _triggerMemoryHint() {
    if (_freeHintAvailable) {
      setState(() {
        _freeHintAvailable = false;
        _usedBoosts.add('memory_hint_free');
        _applyMemoryHint();
      });
    } else if ((_levelBoosts['memory_hint'] ?? 0) > 0) {
      setState(() {
        _consumeLevelBoost('memory_hint');
        _usedBoosts.add('memory_hint_paid');
        _applyMemoryHint();
      });
    }
  }

  Widget _buildActionButton(String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGameGrid() {
    // Grid alanını orta bölgede kalan gerçek ölçüye göre elle hesaplayıp
    // yerleştiriyoruz. Böylece farklı cihaz oranlarında son satırın HUD altında
    // kalması gibi sliver/yuvarlama kaynaklı taşmalar tamamen engellenir.
    return Padding(
      // Üst HUD'daki pause butonuyla çakışmayı engellemek için grid'i biraz
      // aşağıdan başlatıyoruz; alt tarafta da HUD'a yaklaşmadan nefes payı var.
      padding: const EdgeInsets.fromLTRB(14, 34, 14, 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final int cols = _levelData.cols;
          final int rows = _levelData.rows;
          final double gap = constraints.maxWidth < 360 ? 4.0 : 6.0;
          final double maxW = constraints.maxWidth;
          final double maxH = constraints.maxHeight;
          final double tileByWidth = (maxW - gap * (cols - 1)) / cols;
          final double tileByHeight = (maxH - gap * (rows - 1)) / rows;
          final double tile = min(tileByWidth, tileByHeight).clamp(1.0, 9999.0);
          final double gridW = tile * cols + gap * (cols - 1);
          final double gridH = tile * rows + gap * (rows - 1);

          return Center(
            child: SizedBox(
              width: gridW,
              height: gridH,
              child: Column(
                children: List.generate(rows, (r) {
                  return Padding(
                    padding: EdgeInsets.only(bottom: r == rows - 1 ? 0 : gap),
                    child: Row(
                      children: List.generate(cols, (c) {
                        final int index = r * cols + c;
                        if (index >= _items.length) {
                          return SizedBox(width: tile, height: tile);
                        }
                        return Padding(
                          padding: EdgeInsets.only(right: c == cols - 1 ? 0 : gap),
                          child: SizedBox(
                            width: tile,
                            height: tile,
                            child: _buildCardTile(index),
                          ),
                        );
                      }),
                    ),
                  );
                }),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardTile(int index) {
    final bool isFlipped = _flippedIndices.contains(index) || _matchedIndices.contains(index);
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutQuart,
      tween: Tween<double>(begin: 0, end: isFlipped ? pi : 0),
      builder: (context, rotation, child) {
        final isBackSide = rotation < pi / 2;
        return GestureDetector(
          onTap: () => _onCardTap(index),
          child: Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(rotation),
            alignment: Alignment.center,
            child: isBackSide
                ? _buildCardBack(key: ValueKey('back_$index'))
                : Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(pi),
                    child: _buildCardFront(index, key: ValueKey('front_$index')),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildCardFront(int index, {required Key key}) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Image.asset(_items[index]),
      ),
    );
  }

  Widget _buildCardBack({required Key key}) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3F1B7A), Color(0xFF673AB7)], // Slightly deeper, more premium purple
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 1.5),
      ),
      child: Stack(
        children: [
          // Geometric Pattern - Even subtler
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Opacity(
                opacity: 0.06,
                child: Image.asset(
                  'assets/images/bg_saga_pattern.png',
                  repeat: ImageRepeat.repeat,
                  scale: 0.3,
                ),
              ),
            ),
          ),
          
          // Center Gem Emblem (Premium 'Gamey' Replacement)
          Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Ambient Glow
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.15),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                // The Jewel (Octagram shape using rotated squares)
                ...List.generate(2, (index) {
                  return Transform.rotate(
                    angle: (index * 45) * pi / 180,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white,
                            Colors.white.withOpacity(0.8),
                            const Color(0xFFE1BEE7), // Soft Lavender
                          ],
                        ),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 4,
                            offset: const Offset(1, 1),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                // Internal Sparkle
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Colors.white, blurRadius: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Glossy Edge Shine
          Positioned(
            top: 3,
            left: 3,
            right: 3,
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white.withOpacity(0.15), Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomHUD(BuildContext context) {
    // Home indicator yüksekliği: dekoratif ahşap görsel ekran alt kenarına
    // kadar uzansın; etkileşimli boost butonları home indicator'ın üstünde
    // kalsın diye padding'e ekliyoruz.
    final double safeBottom = MediaQuery.of(context).padding.bottom;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        // Wood Platform Background
        Image.asset(
          'assets/images/ingame-bottom-hud.png',
          width: double.infinity,
          fit: BoxFit.fitWidth,
        ),

        // Boost Tray Content
        Padding(
          // Butonlar alt HUD'ın biraz daha içine insin.
          padding: EdgeInsets.only(bottom: 16 + safeBottom),
          child: _buildActionDeck(),
        ),
      ],
    );
  }

  void _showHint() {
    // Current hint logic or use boost
  }

  Widget _buildStarMeter() {
    double progress = _maxTime > 0 ? (_timeLeft / _maxTime).clamp(0.0, 1.0) : 0.0;
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double height = constraints.maxHeight;

        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            // Reward Icons (Stars) positioned across the candy bar based on time thresholds
            ...[0.33, 0.66, 1.0].asMap().entries.map((entry) {
              double threshold = entry.value;
              double targetPos = threshold * width;
              bool isReached = progress >= threshold;
              
              return Positioned(
                left: (targetPos * 0.9) - 15, // Adjusted for the candy bar internals
                top: (height / 2) - 15,
                child: Image.asset(
                  'assets/images/item_star.webp',
                  width: 30,
                  height: 30,
                  color: isReached ? null : Colors.black.withOpacity(0.4),
                  colorBlendMode: isReached ? null : BlendMode.srcATop,
                ),
              );
            }).toList(),
          ],
        );
      },
    );
  }

  Widget _buildActionDeck() {
    // Sadece bu bölüm için kullanılabilir boost'lar gösterilir:
    //   - memory_hint: bedava hak varsa VEYA level stoğu > 0
    //   - diğer boost'lar: level stoğu > 0
    final bool hasFreeHint = _freeHintAvailable;
    final List<Widget> buttons = [];
    if (hasFreeHint || (_levelBoosts['memory_hint'] ?? 0) > 0) {
      buttons.add(_buildBoostActionButton('memory_hint'));
    }
    if ((_levelBoosts['time_freeze'] ?? 0) > 0) {
      buttons.add(_buildBoostActionButton('time_freeze'));
    }
    if ((_levelBoosts['auto_match'] ?? 0) > 0) {
      buttons.add(_buildBoostActionButton('auto_match'));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: buttons,
      ),
    );
  }

  Widget _buildBoostActionButton(String type) {
    int count = 0;
    if (type == 'memory_hint') {
      count = (_freeHintAvailable ? 1 : 0) + (_levelBoosts['memory_hint'] ?? 0);
    } else {
      count = _levelBoosts[type] ?? 0;
    }

    String iconPath;
    VoidCallback? onTap;

    switch (type) {
      case 'time_freeze':
        iconPath = 'assets/images/time-freeze.png';
        onTap = () {
          if ((_levelBoosts['time_freeze'] ?? 0) <= 0) return;
          setState(() {
            _consumeLevelBoost('time_freeze');
            _timeFreezeRemaining = 10;
            _usedBoosts.add(type);
          });
        };
        break;
      case 'memory_hint':
        iconPath = 'assets/images/memory-hint.png';
        onTap = _triggerMemoryHint;
        break;
      case 'auto_match':
        iconPath = 'assets/images/auto-match.png';
        onTap = () {
          if ((_levelBoosts['auto_match'] ?? 0) <= 0) return;
          setState(() {
            _consumeLevelBoost('auto_match');
            _usedBoosts.add('auto_match');
            _applyAutoMatch();
          });
        };
        break;
      default:
        return const SizedBox();
    }

    // Granular UI configuration for each boost type (Top-Right Burst logic)
    // You can fine-tune scale, rotation, and offset here
    final Map<String, Map<String, dynamic>> boostConfigs = {
      'memory_hint': {
        'scale': 1.0,
        'rotation': 80.0, // degrees
        'offset': const Offset(0, 0), // Push to top-right
        'overflow': 100.0,
      },
      'time_freeze': {
        'scale': 1.0,
        'rotation': 0.0,
        'offset': const Offset(3, -5),
        'overflow': 100.0,
      },
      'auto_match': {
        'scale': 1.0,
        'rotation': 0.0,
        'offset': const Offset(10, 0),
        'overflow': 100.0,
      },
    };

    final Map<String, dynamic> config = boostConfigs[type] ?? {
      'scale': 1.2,
      'rotation': 0.0,
      'offset': Offset.zero,
      'overflow': 90.0,
    };

    final double currentScale = config['scale'];
    final double currentRotation = config['rotation'];
    final Offset currentOffset = config['offset'];
    final double currentOverflow = config['overflow'];

    bool isClickable = count > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Opacity(
        opacity: isClickable ? 1.0 : 0.5,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 1. Boost Card (Blue Box)
            GestureDetector(
              onTap: isClickable ? onTap : null,
              child: Container(
                width: 75,
                height: 75,
                clipBehavior: Clip.none,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF81D4FA), Color(0xFF29B6F6)],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2)),
                  ],
                ),
                child: Center(
                  child: OverflowBox(
                    maxWidth: currentOverflow,
                    maxHeight: currentOverflow,
                    child: Transform.translate(
                      offset: currentOffset,
                      child: Transform.rotate(
                        angle: currentRotation * 3.14159 / 180, // degrees to radians
                        child: Transform.scale(
                          scale: currentScale, 
                          child: Image.asset(iconPath, fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            
            // 2. Yellow Badge (Bottom Left)
            if (isClickable)
              Positioned(
                bottom: -8,
                left: -8,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD54F),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 2, offset: const Offset(0, 1)),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      count.toString(),
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text, {Color color = Colors.white}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _timeFreezeRemaining > 0 ? Colors.cyan : Colors.amberAccent, size: 22),
          const SizedBox(width: 10),
          Text(text, 
            style: TextStyle(
              color: color, 
              fontWeight: FontWeight.bold, 
              fontSize: 18, 
              fontFamily: 'SuperAdorable'
            )
          ),
        ],
      ),
    );
  }
}

class GameColors {
  static const Color bgPurple = Color(0xFF6A11CB);
  static const Color bgBlue = Color(0xFF2575FC);
  
  static const LinearGradient candyPinkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF758C), Color(0xFFFF7EB3)],
  );

  static const LinearGradient candyPurpleGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB190DF), Color(0xFF8E60D4)],
  );
}
