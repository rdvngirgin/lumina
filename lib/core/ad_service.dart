import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// `true` iken Google dokümantasyonundaki örnek test birimleri kullanılır (policy için güvenli).
/// Canlı yayında gerçek birimlere geçerken `false` yapın ve [_prodRewardedAndroid] / [_prodRewardedIos] değerlerini doldurun.
const bool kUseGoogleSampleTestAdUnits = true;

/// Google örnek rewarded — Android
/// https://developers.google.com/admob/android/test-ads#sample_ad_units
const String _sampleRewardedAndroid = 'ca-app-pub-3940256099942544/5224354917';

/// Google örnek rewarded — iOS
/// https://developers.google.com/admob/ios/test-ads#sample_ad_units
const String _sampleRewardedIos = 'ca-app-pub-3940256099942544/1712485313';

/// Google örnek interstitial — Android
const String _sampleInterstitialAndroid = 'ca-app-pub-3940256099942544/1033173712';
/// Google örnek interstitial — iOS
const String _sampleInterstitialIos = 'ca-app-pub-3940256099942544/4411468910';

// AdMob konsolunda oluşturduğunuz gerçek birimler (yayın için)
const String _prodRewardedAndroid = 'ca-app-pub-xxxxxxxxxxxxxxxx/xxxxxxxxxx';
const String _prodRewardedIos = 'ca-app-pub-xxxxxxxxxxxxxxxx/xxxxxxxxxx';
const String _prodInterstitialAndroid = 'ca-app-pub-xxxxxxxxxxxxxxxx/xxxxxxxxxx';
const String _prodInterstitialIos = 'ca-app-pub-xxxxxxxxxxxxxxxx/xxxxxxxxxx';

class AdService {
  static final AdService instance = AdService._();
  AdService._();

  RewardedAd? _rewardedAd;
  bool _isAdLoading = false;

  InterstitialAd? _interstitialAd;
  bool _isInterstitialLoading = false;

  /// BGM pause/resume gibi yan etkiler için opsiyonel callback'ler.
  VoidCallback? onFullScreenAdStart;
  VoidCallback? onFullScreenAdEnd;

  String get _rewardedAdUnitId {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    if (kUseGoogleSampleTestAdUnits) {
      return isIos ? _sampleRewardedIos : _sampleRewardedAndroid;
    }
    return isIos ? _prodRewardedIos : _prodRewardedAndroid;
  }

  String get _interstitialAdUnitId {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    if (kUseGoogleSampleTestAdUnits) {
      return isIos ? _sampleInterstitialIos : _sampleInterstitialAndroid;
    }
    return isIos ? _prodInterstitialIos : _prodInterstitialAndroid;
  }

  Future<void> initialize() async {
    await MobileAds.instance.initialize();

    if (kDebugMode) {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          // İsteğe bağlı: Logcat’te "RequestConfiguration" / test cihazı karması çıktısını buraya ekleyebilirsiniz.
          // testDeviceIds: ['YOUR_HASHED_DEVICE_ID'],
          tagForChildDirectedTreatment: TagForChildDirectedTreatment.unspecified,
        ),
      );
      debugPrint(
        'AdMob: rewarded test unit (${defaultTargetPlatform == TargetPlatform.iOS ? "iOS" : "Android"}) = $_rewardedAdUnitId',
      );
    }

    _loadRewardedAd();
    _loadInterstitialAd();
  }

  void _loadInterstitialAd() {
    if (_isInterstitialLoading) return;
    _isInterstitialLoading = true;
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialLoading = false;
          debugPrint('AdMob: Interstitial Ad Loaded');
        },
        onAdFailedToLoad: (error) {
          _interstitialAd = null;
          _isInterstitialLoading = false;
          debugPrint('AdMob: Interstitial Ad Failed: $error');
          Future.delayed(const Duration(seconds: 10), _loadInterstitialAd);
        },
      ),
    );
  }

  /// 5 bölümde bir çağırmak için. Reklam hazır değilse sessizce skip eder.
  Future<void> showInterstitialAd() async {
    final ad = _interstitialAd;
    if (ad == null) {
      _loadInterstitialAd();
      return;
    }
    _interstitialAd = null;
    onFullScreenAdStart?.call();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        onFullScreenAdEnd?.call();
        _loadInterstitialAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        onFullScreenAdEnd?.call();
        _loadInterstitialAd();
      },
    );
    await ad.show();
  }

  void _loadRewardedAd() {
    if (_isAdLoading) return;
    _isAdLoading = true;

    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isAdLoading = false;
          debugPrint('AdMob: Rewarded Ad Loaded');
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          _isAdLoading = false;
          debugPrint('AdMob: Rewarded Ad Failed to Load: $error');
          Future.delayed(const Duration(seconds: 10), _loadRewardedAd);
        },
      ),
    );
  }

  Future<void> showRewardedAd({required Function(RewardItem) onReward, VoidCallback? onAdClosed}) async {
    if (_rewardedAd == null) {
      debugPrint('AdMob: Ad was not ready yet.');
      _loadRewardedAd();
      onAdClosed?.call();
      return;
    }

    final ad = _rewardedAd!;
    _rewardedAd = null;

    final completer = Completer<void>();
    void finish() {
      if (!completer.isCompleted) completer.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewardedAd();
        onAdClosed?.call();
        finish();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadRewardedAd();
        onAdClosed?.call();
        finish();
      },
    );

    await ad.show(onUserEarnedReward: (ad, reward) {
      onReward(reward);
    });
    await completer.future;
  }
}
