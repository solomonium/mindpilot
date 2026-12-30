import 'dart:async';

import 'package:mindpilot/export.dart';

class AdService {
  static final AdService instance = AdService._internal();
  AdService._internal();

  RewardedAd? _rewardedAd;
  bool _isRewardedAdLoading = false;
  int _loadAttempts = 0;
  Completer<bool>? _loadCompleter;
  bool _rewardEarnedInCurrentAd = false;
  VoidCallback? _onCurrentAdDismissedWithoutReward;

  // Automatically toggles between Google Test Ad Units (development) and your Production Ad Units (release)
  String get rewardedAdUnitId {
    if (kDebugMode) {
      // Google's Official Test Ad Unit IDs (Safe for Emulator, Simulator, and Local debug testing)
      if (defaultTargetPlatform == TargetPlatform.android) {
        return 'ca-app-pub-3940256099942544/5224354917';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        return 'ca-app-pub-3940256099942544/1712485313';
      }
    } else {
      // Production Ad Unit IDs (Active when compiled for App Store / Play Store release)
      if (defaultTargetPlatform == TargetPlatform.android) {
        return 'ca-app-pub-3958979158113241/3815633259';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        return 'ca-app-pub-3958979158113241/5612234572';
      }
    }
    throw UnsupportedError("Unsupported platform for AdMob");
  }

  /// Banner Ad Unit ID (Google test IDs in debug; reads production IDs from `.env` in release).
  String? get bannerAdUnitId {
    if (kDebugMode) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return 'ca-app-pub-3940256099942544/6300978111';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        return 'ca-app-pub-3940256099942544/2934735716';
      }
      return null;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final id = (dotenv.env['ADMOB_BANNER_ANDROID'] ?? '').trim();
      return id.isNotEmpty ? id : null;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final id = (dotenv.env['ADMOB_BANNER_IOS'] ?? '').trim();
      return id.isNotEmpty ? id : null;
    }
    return null;
  }

  Future<void> initialize() async {
    try {
      // Configure test device IDs before initializing MobileAds
      final RequestConfiguration configuration = RequestConfiguration(
        testDeviceIds: [
          "CF555EA552E95B2EE4ADF55493C74ED4", // Android Test Device ID
          "d6ed4fee-ed4a-42d7-951e-10ca1ad1abe1", // iOS Test Device ID
        ],
      );
      await MobileAds.instance.updateRequestConfiguration(configuration);
      await MobileAds.instance.initialize();

      // Preload the first rewarded ad so it is ready when the user taps Watch Ad
      loadRewardedAd();
    } catch (e) {
      safePrint('AdService: Failed to initialize MobileAds: $e');
    }
  }

  Future<bool> loadRewardedAd() async {
    if (_rewardedAd != null) return true;
    if (_isRewardedAdLoading && _loadCompleter != null) {
      return _loadCompleter!.future;
    }

    _isRewardedAdLoading = true;
    _loadCompleter = Completer<bool>();
    safePrint(
      'AdService: Starting to load RewardedAd (Attempt #${_loadAttempts + 1})...',
    );

    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          safePrint('AdService: RewardedAd loaded successfully');
          _rewardedAd = ad;
          _isRewardedAdLoading = false;
          _loadAttempts = 0;
          _setupAdCallbacks(ad);
          if (_loadCompleter != null && !_loadCompleter!.isCompleted) {
            _loadCompleter!.complete(true);
          }
        },
        onAdFailedToLoad: (error) {
          safePrint('AdService: RewardedAd failed to load: $error');
          _rewardedAd = null;
          _isRewardedAdLoading = false;
          _loadAttempts++;
          if (_loadCompleter != null && !_loadCompleter!.isCompleted) {
            _loadCompleter!.complete(false);
          }

          if (_loadAttempts < 6) {
            final delaySeconds = _loadAttempts * 5;
            safePrint('AdService: Retrying ad load in $delaySeconds seconds...');
            Future.delayed(Duration(seconds: delaySeconds), () {
              loadRewardedAd();
            });
          }
        },
      ),
    );

    return _loadCompleter!.future;
  }

  void _setupAdCallbacks(RewardedAd ad) {
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        safePrint('AdService: Ad dismissed by user');
        ad.dispose();
        _rewardedAd = null;
        if (!_rewardEarnedInCurrentAd) {
          _onCurrentAdDismissedWithoutReward?.call();
        }
        _onCurrentAdDismissedWithoutReward = null;
        _rewardEarnedInCurrentAd = false;
        loadRewardedAd(); // Preload next ad
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        safePrint('AdService: Ad failed to show: $error');
        ad.dispose();
        _rewardedAd = null;
        _onCurrentAdDismissedWithoutReward?.call();
        _onCurrentAdDismissedWithoutReward = null;
        _rewardEarnedInCurrentAd = false;
        loadRewardedAd(); // Preload next ad
      },
    );
  }

  Future<void> showRewardedAd({
    required OnUserEarnedRewardCallback onUserEarnedReward,
    required VoidCallback onAdFailedToShow,
    VoidCallback? onAdDismissedWithoutReward,
  }) async {
    // If not preloaded yet, try loading on-demand with a timeout
    if (_rewardedAd == null) {
      safePrint('AdService: Rewarded ad not ready, loading on-demand...');
      final loaded = await loadRewardedAd().timeout(
        const Duration(seconds: 10),
        onTimeout: () => false,
      );
      if (!loaded || _rewardedAd == null) {
        safePrint('AdService: On-demand ad load failed or timed out.');
        onAdFailedToShow();
        return;
      }
    }

    try {
      _rewardEarnedInCurrentAd = false;
      _onCurrentAdDismissedWithoutReward = onAdDismissedWithoutReward;
      final adToShow = _rewardedAd!;
      _rewardedAd = null;

      await adToShow.show(
        onUserEarnedReward: (ad, reward) {
          _rewardEarnedInCurrentAd = true;
          onUserEarnedReward(ad, reward);
        },
      );
    } catch (e) {
      safePrint('AdService: Error during showing: $e');
      _onCurrentAdDismissedWithoutReward = null;
      _rewardEarnedInCurrentAd = false;
      onAdFailedToShow();
      loadRewardedAd();
    }
  }
}
