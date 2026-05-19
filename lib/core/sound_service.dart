import 'package:flutter/widgets.dart';
import 'package:audioplayers/audioplayers.dart';

class SoundService with WidgetsBindingObserver {
  // Separate players to prevent Android state collisions (Multi-Channel)
  final AudioPlayer _sfxPlayer = AudioPlayer();
  /// Sadece eşleşme sesi — tıklama ile paylaşılmaz; aksi halde art arda `play(match)`
  /// bazı platformlarda yalnızca ilk eşleşmede duyulur.
  final AudioPlayer _matchPlayer = AudioPlayer();
  final AudioPlayer _eventPlayer = AudioPlayer();
  /// Sadece yanlış eşleşme sesi — [playMatch] ile ayrı kanal; art arda güvenilir çalar.
  final AudioPlayer _unmatchPlayer = AudioPlayer();
  final AudioPlayer _musicPlayer = AudioPlayer();

  bool isEnabled = true; // tüm sesler (SFX + BGM) için genel kill switch
  bool _musicEnabled = true;

  /// Ayarlardan müzik açık/kapalı geldiğinde çağrılır. Kapatılırsa BGM
  /// tamamen durur; açılırsa (ve BGM zaten aktif olmalıysa) yeniden başlar.
  Future<void> setMusicEnabled(bool enabled) async {
    if (_musicEnabled == enabled) return;
    _musicEnabled = enabled;
    if (!enabled) {
      try {
        await _musicPlayer.stop();
      } catch (e) {
        debugPrint('Audio BGM mute stop: $e');
      }
    } else if (_bgmActive && _bgmDuckDepth == 0 && isEnabled) {
      try {
        await _musicPlayer.setReleaseMode(ReleaseMode.loop);
        await _musicPlayer.setVolume(0.42);
        await _musicPlayer.play(bgmSource);
      } catch (e) {
        debugPrint('Audio BGM unmute start: $e');
      }
    }
  }

  bool get isMusicEnabled => _musicEnabled;

  bool _bgmActive = false;
  int _bgmDuckDepth = 0;

  Future<void> _eventChain = Future.value();

  // Audio sources
  final AssetSource clickSound = AssetSource('sounds/click_sound.wav');
  final AssetSource matchSound = AssetSource('sounds/match_sound.wav');
  final AssetSource unmatchSound = AssetSource('sounds/unmatch_sound.wav');
  final AssetSource winSound = AssetSource('sounds/level_completed.wav');
  final AssetSource failSound = AssetSource('sounds/level_failed.wav');
  final AssetSource bubbleSound = AssetSource('sounds/magic_bubble.wav');
  final AssetSource bgmSource = AssetSource('sounds/music-sound.mp3');

  /// Uygulama background'a geçtiğinde BGM duraksamış mı — resume'da restore
  /// için saklıyoruz. Oyun içi duck stack'inden bağımsız bir flag.
  bool _pausedByLifecycle = false;
  DateTime? _audioRetryAfter;

  SoundService() {
    _sfxPlayer.setPlayerMode(PlayerMode.lowLatency);
    _matchPlayer.setPlayerMode(PlayerMode.lowLatency);
    _unmatchPlayer.setPlayerMode(PlayerMode.lowLatency);
    _eventPlayer.setPlayerMode(PlayerMode.mediaPlayer);
    _musicPlayer.setPlayerMode(PlayerMode.mediaPlayer);
    _configureAudioContext();
    WidgetsBinding.instance.addObserver(this);
  }

  /// iOS'ta silent/ring anahtarına ve medya ses seviyesine; Android'de medya
  /// akışının ses seviyesine uymasını sağlar. Böylece uyarı/SFX sesleri
  /// kullanıcının telefon ses ayarına göre ölçeklenir.
  Future<void> _configureAudioContext() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.ambient,
            options: const [AVAudioSessionOptions.mixWithOthers],
          ),
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Audio context config: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulama arka plana geçince BGM ve diğer sesler durmalı; ön plana
    // dönünce BGM tekrar başlamalı (standart mobil oyun davranışı).
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        if (_bgmActive && !_pausedByLifecycle) {
          _pausedByLifecycle = true;
          _musicPlayer.pause().catchError((e) {
            debugPrint('Audio BGM lifecycle pause: $e');
          });
        }
        break;
      case AppLifecycleState.resumed:
        // iOS interruption sonrası session tekrar hazır olsun.
        _configureAudioContext();
        if (_pausedByLifecycle) {
          _pausedByLifecycle = false;
          // Duck sayacı 0 ise müziği geri başlat; overlay/uyarı nedeniyle
          // halihazırda duck'layı BGM'i yanlışlıkla resume etmeyelim.
          if (_bgmActive && _bgmDuckDepth == 0 && isEnabled) {
            _musicPlayer.resume().then((_) async {
              await Future.delayed(const Duration(milliseconds: 80));
              if (_musicPlayer.state != PlayerState.playing) {
                await _musicPlayer.setReleaseMode(ReleaseMode.loop);
                await _musicPlayer.setVolume(0.42);
                await _musicPlayer.play(bgmSource);
              }
            }).catchError((e) async {
              debugPrint('Audio BGM lifecycle resume: $e');
              try {
                await _musicPlayer.setReleaseMode(ReleaseMode.loop);
                await _musicPlayer.setVolume(0.42);
                await _musicPlayer.play(bgmSource);
              } catch (_) {}
            });
          }
        }
        break;
      case AppLifecycleState.detached:
        break;
    }
  }

  /// Tüm uygulama boyunca döngü halinde çalar. [SplashScreen] ile başlatılır
  /// ve uygulama yaşam döngüsü boyunca aktif kalır. Uyarı/event sesleri ve
  /// overlay'ler otomatik olarak duck/hold uygular ([duckBgmHold]).
  Future<void> startBackgroundMusic() async {
    if (_bgmActive) return;
    _bgmActive = true;
    _bgmDuckDepth = 0;
    if (!isEnabled || !_musicEnabled) return;
    try {
      await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      await _musicPlayer.setVolume(0.42);
      await _musicPlayer.play(bgmSource);
    } catch (e) {
      debugPrint('Audio BGM Error: $e');
    }
  }

  /// Uygulama kapanırken veya ses ayarları kapatılınca çağrılır.
  Future<void> stopBackgroundMusic() async {
    _bgmActive = false;
    _bgmDuckDepth = 0;
    try {
      await _musicPlayer.stop();
    } catch (e) {
      debugPrint('Audio BGM stop: $e');
    }
  }

  // Legacy: eski çağrılar kırılmasın — bölüm ekranından çıkınca müziği
  // durdurmuyoruz, global BGM devam etsin.
  Future<void> startGameBackgroundMusic() => startBackgroundMusic();
  Future<void> stopGameBackgroundMusic() async {}

  /// Public hook so UI code (pause dialog, store overlay, etc.) can pause
  /// the background music while an overlay is open. Every [duckBgmHold] must
  /// be paired with [releaseBgmHold] — the underlying counter is shared with
  /// one-shot alert sounds so nested calls are safe.
  Future<void> duckBgmHold() => _pauseBgmDuck();

  /// Releases a hold started by [duckBgmHold]. Resumes BGM once all holds
  /// and in-flight alert sounds are released.
  Future<void> releaseBgmHold() => _resumeBgmDuck();

  Future<void> _pauseBgmDuck() async {
    if (!_bgmActive || !isEnabled || !_musicEnabled) return;
    _bgmDuckDepth++;
    if (_bgmDuckDepth == 1) {
      try {
        await _musicPlayer.pause();
      } catch (e) {
        debugPrint('Audio BGM pause: $e');
      }
    }
  }

  Future<void> _resumeBgmDuck() async {
    if (!_bgmActive) {
      if (_bgmDuckDepth > 0) _bgmDuckDepth--;
      return;
    }
    _bgmDuckDepth--;
    if (_bgmDuckDepth < 0) _bgmDuckDepth = 0;
    if (_bgmDuckDepth == 0 && isEnabled && _musicEnabled) {
      try {
        // `pause`→`resume` çifti bazı platformlarda (özellikle Android'de
        // sesin kesilmesinden sonra) sessiz düşebiliyor. Resume denedikten
        // sonra player state'ini kontrol edip gerekirse baştan oynatalım.
        await _musicPlayer.resume();
        // Kısa bir bekleme + state doğrulaması: çalmıyorsa tekrar play.
        await Future.delayed(const Duration(milliseconds: 80));
        if (_musicPlayer.state != PlayerState.playing) {
          await _musicPlayer.setReleaseMode(ReleaseMode.loop);
          await _musicPlayer.setVolume(0.42);
          await _musicPlayer.play(bgmSource);
        }
      } catch (e) {
        debugPrint('Audio BGM resume: $e');
        // Son çare — tamamen yeniden başlat.
        try {
          await _musicPlayer.setReleaseMode(ReleaseMode.loop);
          await _musicPlayer.setVolume(0.42);
          await _musicPlayer.play(bgmSource);
        } catch (err) {
          debugPrint('Audio BGM fallback restart: $err');
        }
      }
    }
  }

  Future<void> _playOneShotWithDuck(AudioPlayer player, AssetSource source) async {
    await _pauseBgmDuck();
    try {
      await player.play(source);
      // `onPlayerComplete` bazı durumlarda (örn. ekran kapanması, audio
      // focus kaybı, platform race) hiç fire olmayabilir. Duration bilinmese
      // bile en fazla 6 sn bekleriz; sonra resume garantilenir.
      await player.onPlayerComplete.first
          .timeout(const Duration(seconds: 6), onTimeout: () {});
    } catch (e) {
      debugPrint('Audio duck play error: $e');
    } finally {
      await _resumeBgmDuck();
    }
  }

  /// Uygulama ön planda değilse hiçbir ses çalmamalı (kullanıcı telefonda
  /// başka bir şey yaparken SFX/event sesi duymasın). Genel guard.
  bool get _canPlayAny {
    if (!isEnabled || _pausedByLifecycle) return false;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return false;
    }
    final retryAt = _audioRetryAfter;
    if (retryAt != null && DateTime.now().isBefore(retryAt)) {
      return false;
    }
    return true;
  }

  void _handleAudioException(String scope, Object error) {
    final msg = error.toString();
    // iOS tarafında bildirime/interrupt'a denk gelen "Session activation failed"
    // sırasında kısa süre ses denemelerini susturup log spam'i azalt.
    if (msg.contains('DarwinAudioError') || msg.contains('Session activation failed')) {
      _audioRetryAfter = DateTime.now().add(const Duration(milliseconds: 900));
      debugPrint('Audio $scope skipped: temporary iOS session interruption');
      return;
    }
    debugPrint('Audio $scope: $error');
  }

  /// Plays rapid interaction sounds (Flipping cards)
  Future<void> playClick() async {
    if (!_canPlayAny) return;
    try {
      await _sfxPlayer.play(clickSound);
    } catch (e) {
      _handleAudioException('SFX Error (Click)', e);
    }
  }

  /// Her başarılı eşleşmede çalar; önceki eşleşme sesi bitmemiş olsa bile yeniden tetiklenir.
  Future<void> playMatch() async {
    if (!_canPlayAny) return;
    try {
      await _matchPlayer.stop();
      await _matchPlayer.play(matchSound);
    } catch (e) {
      _handleAudioException('SFX Error (Match)', e);
    }
  }

  /// Her başarısız eşleşmede çalar; önceki unmatch sesi sürerken bile yeniden tetiklenir.
  Future<void> playUnmatch() async {
    if (!_canPlayAny) return;
    try {
      await _unmatchPlayer.stop();
      await _unmatchPlayer.play(unmatchSound);
    } catch (e) {
      _handleAudioException('SFX Error (Unmatch)', e);
    }
  }

  /// Plays Level Win sounds on a dedicated event channel
  Future<void> playWin() async {
    if (!_canPlayAny) return;
    _eventChain = _eventChain.then((_) => _playOneShotWithDuck(_eventPlayer, winSound));
    return _eventChain;
  }

  /// Plays Level Fail sounds
  Future<void> playFail() async {
    if (!_canPlayAny) return;
    _eventChain = _eventChain.then((_) => _playOneShotWithDuck(_eventPlayer, failSound));
    return _eventChain;
  }

  /// Plays magic bubble sound during transitions
  Future<void> playBubble() async {
    if (!_canPlayAny) return;
    try {
      await _sfxPlayer.play(bubbleSound);
    } catch (e) {
      _handleAudioException('SFX Error (Bubble)', e);
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sfxPlayer.dispose();
    _matchPlayer.dispose();
    _eventPlayer.dispose();
    _unmatchPlayer.dispose();
    _musicPlayer.dispose();
  }
}
