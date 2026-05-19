import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Test için tüm bölümlerin kilidini aç.
/// İşin bittiğinde false yapman yeterli.
const bool kUnlockAllLevelsForTesting = false;

class GameState extends ChangeNotifier {
  static const int maxLives = 5;
  static const int regenMinutes = 30;
  static const int maxPlayableLevel = 500;

  int _lives = maxLives;
  int _coins = 100;
  int _stars = 0;
  int _currentLevel = 1;
  DateTime? _lastRegenTime;
  Map<int, int> _levelStars = {}; // Map level -> best star count achieved
  
  // Settings
  bool _isSoundEnabled = true;
  bool _isMusicEnabled = true;
  bool _isVibrationEnabled = true;
  String _languageCode = 'en';

  // Boosts
  int _timeFreezeBoosts = 2;
  int _memoryBoosts = 2;
  int _autoMatchBoosts = 1;

  final Set<String> _selectedBoosts = {}; // Selection before game starts

  int get lives => _lives;
  int get coins => _coins;
  int get stars => _stars;
  int get currentLevel => _currentLevel;
  int get extraTimeBoosts => _timeFreezeBoosts; // Keep getter name or update? User might find name confusing. I'll update.
  int get timeFreezeBoosts => _timeFreezeBoosts;
  int get memoryBoosts => _memoryBoosts;
  int get autoMatchBoosts => _autoMatchBoosts;
  Set<String> get selectedBoosts => _selectedBoosts;
  
  bool get isSoundEnabled => _isSoundEnabled;
  bool get isMusicEnabled => _isMusicEnabled;
  bool get isVibrationEnabled => _isVibrationEnabled;
  String get languageCode => _languageCode;

  Duration get timeLeftToRegen {
    if (_lives >= maxLives || _lastRegenTime == null) return Duration.zero;
    final nextRegen = _lastRegenTime!.add(const Duration(minutes: regenMinutes));
    final remaining = nextRegen.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  GameState() {
    _loadState();
    _startRegenTimer();
  }

  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    _lives = prefs.getInt('lives') ?? maxLives;
    _coins = prefs.getInt('coins') ?? 100;
    _stars = prefs.getInt('stars') ?? 0;
    _currentLevel = prefs.getInt('currentLevel') ?? 1;
    if (kUnlockAllLevelsForTesting) {
      _currentLevel = maxPlayableLevel;
    } else if (_currentLevel == maxPlayableLevel) {
      // Testte zorla 500'e çekildiyse normal akışa dönerken tekrar kilitle.
      _currentLevel = 1;
    }
    _isSoundEnabled = prefs.getBool('isSoundEnabled') ?? true;
    _isMusicEnabled = prefs.getBool('isMusicEnabled') ?? true;
    _isVibrationEnabled = prefs.getBool('isVibrationEnabled') ?? true;
    _languageCode = prefs.getString('languageCode') ?? 'en';
    
    // Load Boosts
    _timeFreezeBoosts = prefs.getInt('timeFreezeBoosts') ?? 2;
    _memoryBoosts = prefs.getInt('memoryBoosts') ?? 2;
    _autoMatchBoosts = prefs.getInt('autoMatchBoosts') ?? 1;
    
    final lastRegenStr = prefs.getString('lastRegenTime');
    if (lastRegenStr != null) {
      _lastRegenTime = DateTime.parse(lastRegenStr);
    }
    
    // Load Level Stars
    final starsString = prefs.getString('levelStars_map');
    if (starsString != null && starsString.isNotEmpty) {
      _levelStars = Map.fromEntries(
        starsString.split(',').map((s) {
          final parts = s.split(':');
          return MapEntry(int.parse(parts[0]), int.parse(parts[1]));
        }),
      );
    }

    notifyListeners();
  }

  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lives', _lives);
    await prefs.setInt('coins', _coins);
    await prefs.setInt('stars', _stars);
    final int persistedLevel = _currentLevel.clamp(1, maxPlayableLevel);
    await prefs.setInt('currentLevel', persistedLevel);
    await prefs.setBool('isSoundEnabled', _isSoundEnabled);
    await prefs.setBool('isMusicEnabled', _isMusicEnabled);
    await prefs.setBool('isVibrationEnabled', _isVibrationEnabled);
    await prefs.setString('languageCode', _languageCode);
    
    // Save Boosts
    await prefs.setInt('timeFreezeBoosts', _timeFreezeBoosts);
    await prefs.setInt('memoryBoosts', _memoryBoosts);
    await prefs.setInt('autoMatchBoosts', _autoMatchBoosts);

    // Save Level Stars
    final starsString = _levelStars.entries.map((e) => '${e.key}:${e.value}').join(',');
    await prefs.setString('levelStars_map', starsString);
    
    if (_lastRegenTime != null) {
      await prefs.setString('lastRegenTime', _lastRegenTime!.toIso8601String());
    }
  }

  // Multi-language Map
  static const Map<String, Map<String, String>> _translations = {
    'en': {
      'play': 'PLAY',
      'settings': 'SETTINGS',
      'sound': 'Sound',
      'music': 'Music',
      'vibration': 'Vibration',
      'language': 'Language',
      'version': 'Version',
      'level': 'Level',
      'close': 'CLOSE',
      'continue': 'CONTINUE',
      'next_level': 'NEXT',
      'map': 'MAP',
      'try_again': 'TRY AGAIN',
      'game_over': 'GAME OVER',
      'level_clear': 'LEVEL CLEAR!',
      'store': 'STORE',
      'my_boosts': 'MY BOOSTS',
      'get_free': 'Get Free +1',
      'watching_ad': 'Watching Ad...',
      'reward_received': 'Boost Received!',
      'time_freeze': 'Time Freeze',
      'memory_hint': 'Memory Hint',
      'auto_match': 'Auto Match',
      'lives_full': 'Lives are full!',
      'next_life': 'Next Life in',
      'earn_life_ad': 'Watch Ad for +1 Life',
      'watch_ad': 'WATCH AD',
      'watch_ad_to_earn': 'Watch a short ad to unlock this boost for free.',
      'ad_not_available': 'Ad is not available right now. Please try again later.',
      'start_playing': 'START PLAYING',
      'select_boosts': 'SELECT BOOSTS',
      'use': 'USE',
      'selected': 'READY',
      'levels_title': 'Levels',
      'start_button': 'START',
      'back_button_label': 'Back',
      'cat_animal': 'Animals',
      'cat_flag': 'Flags',
      'cat_food': 'Foods',
      'cat_space': 'Galaxy',
      'cat_vehicle': 'Vehicles',
      'cat_fruit': 'Fruits',
      'cat_sport': 'Sports',
      'cat_music': 'Music',
      'cat_tool': 'Tools',
      'cat_weather': 'Weather',
      'paused': 'PAUSED',
      'restart': 'RESTART',
      'main_menu': 'MAIN MENU',
      'resume': 'RESUME',
      'lose_life_warning': 'If you leave, you will lose 1 life!',
      'confirm_action': 'ARE YOU SURE?',
      'yes': 'YES',
      'no': 'NO',
      'life_lost': '1 LIFE LOST',
      'purchase_success': 'PURCHASE SUCCESSFUL!',
      'purchase_failed': 'PURCHASE FAILED',
      'not_enough_stars': 'NOT ENOUGH STARS!',
      'got_boost': 'You received a new boost!',
      'stars_wallet_gained': '+{n} stars added',
    },
    'tr': {
      'play': 'OYNA',
      'settings': 'AYARLAR',
      'sound': 'Ses',
      'music': 'Müzik',
      'vibration': 'Titreşim',
      'language': 'Dil',
      'version': 'Sürüm',
      'level': 'Bölüm',
      'close': 'KAPAT',
      'continue': 'DEVAM ET',
      'next_level': 'SIRADAKİ',
      'map': 'HARİTA',
      'try_again': 'TEKRAR DENE',
      'game_over': 'OYUN BİTTİ',
      'level_clear': 'BÖLÜM GEÇİLDİ!',
      'store': 'MAĞAZA',
      'my_boosts': 'GÜÇLENDİRME',
      'get_free': 'Ücretsiz +1 Al',
      'watching_ad': 'Reklam İzleniyor...',
      'reward_received': 'Ödül Alındı!',
      'time_freeze': 'Zamanı Durdur',
      'memory_hint': 'İpucu',
      'auto_match': 'Oto-Eşleşme',
      'lives_full': 'Canlar Dolu!',
      'next_life': 'Yeni Can:',
      'earn_life_ad': 'Reklam İzle (+1 Can)',
      'watch_ad': 'REKLAM İZLE',
      'watch_ad_to_earn': 'Kısa bir reklam izleyerek bu güçlendiriciyi ücretsiz kazanabilirsin.',
      'ad_not_available': 'Reklam şu anda hazır değil. Lütfen sonra tekrar dene.',
      'start_playing': 'OYNA',
      'select_boosts': 'GÜÇLENDİRİCİ SEÇ',
      'use': 'KULLAN',
      'selected': 'HAZIR',
      'levels_title': 'Bölümler',
      'start_button': 'BAŞLAT',
      'back_button_label': 'Geri',
      'cat_animal': 'Hayvanlar',
      'cat_flag': 'Bayraklar',
      'cat_food': 'Yiyecekler',
      'cat_space': 'Uzay',
      'cat_vehicle': 'Araçlar',
      'cat_fruit': 'Meyveler',
      'cat_sport': 'Sporlar',
      'cat_music': 'Müzik Aletleri',
      'cat_tool': 'Aletler',
      'cat_weather': 'Hava Durumu',
      'paused': 'DURAKLATILDI',
      'restart': 'TEKRAR DENE',
      'main_menu': 'ANA MENÜ',
      'resume': 'DEVAM ET',
      'lose_life_warning': 'Eğer çıkarsan 1 canın azalacak!',
      'confirm_action': 'EMİN MİSİN?',
      'yes': 'EVET',
      'no': 'HAYIR',
      'life_lost': '1 CAN GİTTİ',
      'purchase_success': 'SATIN ALMA BAŞARILI!',
      'purchase_failed': 'SATIN ALMA BAŞARISIZ',
      'not_enough_stars': 'YETERLİ YILDIZIN YOK!',
      'got_boost': 'Güçlendirme kazanıldı!',
      'stars_wallet_gained': '+{n} yıldız eklendi',
    }
  };

  String translate(String key) {
    return _translations[_languageCode]?[key] ?? key;
  }

  void toggleSound() {
    _isSoundEnabled = !_isSoundEnabled;
    _saveState();
    notifyListeners();
  }

  void toggleMusic() {
    _isMusicEnabled = !_isMusicEnabled;
    _saveState();
    notifyListeners();
  }

  void toggleVibration() {
    _isVibrationEnabled = !_isVibrationEnabled;
    _saveState();
    notifyListeners();
  }

  void setLanguage(String code) {
    _languageCode = code;
    _saveState();
    notifyListeners();
  }

  void addBoost(String type) {
    if (type == 'time_freeze') _timeFreezeBoosts++;
    if (type == 'memory_hint') _memoryBoosts++;
    if (type == 'auto_match') _autoMatchBoosts++;
    _saveState();
    notifyListeners();
  }

  void toggleBoostSelection(String type) {
    if (_selectedBoosts.contains(type)) {
      _selectedBoosts.remove(type);
    } else {
      bool hasBoost = false;
      if (type == 'time_freeze' && _timeFreezeBoosts > 0) hasBoost = true;
      if (type == 'memory_hint' && _memoryBoosts > 0) hasBoost = true;
      if (type == 'auto_match' && _autoMatchBoosts > 0) hasBoost = true;
      
      if (hasBoost) {
        _selectedBoosts.add(type);
      }
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedBoosts.clear();
    notifyListeners();
  }

  void consumeBoost(String type) {
    if (type == 'time_freeze' && _timeFreezeBoosts > 0) _timeFreezeBoosts--;
    if (type == 'memory_hint' && _memoryBoosts > 0) _memoryBoosts--;
    if (type == 'auto_match' && _autoMatchBoosts > 0) _autoMatchBoosts--;
    
    // Auto-unselect if out of stock
    if (type == 'time_freeze' && _timeFreezeBoosts == 0) _selectedBoosts.remove('time_freeze');
    if (type == 'memory_hint' && _memoryBoosts == 0) _selectedBoosts.remove('memory_hint');
    if (type == 'auto_match' && _autoMatchBoosts == 0) _selectedBoosts.remove('auto_match');
    
    _saveState();
    notifyListeners();
  }

  void consumeSelectedBoosts() {
    // This is now deprecated or used for special cases
    for (var type in _selectedBoosts) {
      if (type == 'time_freeze') _timeFreezeBoosts--;
      if (type == 'memory_hint') _memoryBoosts--;
      if (type == 'auto_match') _autoMatchBoosts--;
    }
    // Note: We don't clear selectedBoosts here anymore to allow persistence
    _saveState();
    notifyListeners();
  }

  void addLife() {
    if (_lives < maxLives) {
      _lives++;
      if (_lives == maxLives) {
        _lastRegenTime = null;
      }
      _saveState();
      notifyListeners();
    }
  }

  void _startRegenTimer() {
    Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_lives < maxLives) {
        if (_lastRegenTime == null) {
          _lastRegenTime = DateTime.now();
          _saveState();
        }
        
        final duration = DateTime.now().difference(_lastRegenTime!);
        if (duration.inMinutes >= regenMinutes) {
          _lives++;
          _lastRegenTime = _lives < maxLives ? DateTime.now() : null;
          _saveState();
          notifyListeners();
        }
      }
    });
  }

  void useLife() {
    if (_lives > 0) {
      _lives--;
      if (_lastRegenTime == null) {
        _lastRegenTime = DateTime.now();
      }
      _saveState();
      notifyListeners();
    }
  }

  void addStars(int amount) {
    _stars += amount;
    _saveState();
    notifyListeners();
  }

  void addCoins(int amount) {
    _coins += amount;
    _saveState();
    notifyListeners();
  }

  int getLevelStars(int level) => _levelStars[level] ?? 0;

  /// Performans yıldızı (1–3) → bölüm sonunda cüzdana eklenecek yıldız miktarı.
  /// [completeLevel] ile aynı tablo olmalı.
  static int walletStarsRewardForPerformance(int performanceStars) {
    if (performanceStars >= 3) return 12;
    if (performanceStars == 2) return 7;
    return 4;
  }

  void completeLevel(int level, int starsWon) {
    if (level == _currentLevel && _currentLevel < maxPlayableLevel) {
      _currentLevel++;
    }
    
    // Store best stars for this level
    int currentBest = _levelStars[level] ?? 0;
    if (starsWon > currentBest) {
      _levelStars[level] = starsWon;
    }
    
    final reward = walletStarsRewardForPerformance(starsWon);
    addStars(reward);
    _saveState();
    notifyListeners();
  }

  bool spendStars(int amount) {
    if (_stars >= amount) {
      _stars -= amount;
      _saveState();
      notifyListeners();
      return true;
    }
    return false;
  }
}
