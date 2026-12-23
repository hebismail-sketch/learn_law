import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app_theme.dart';

abstract final class AdMobService {
  static const appOpenAdUnitId = kDebugMode
      ? 'ca-app-pub-3940256099942544/9257395921'
      : 'ca-app-pub-7934748138064768/1702963749';
  static const bannerAdUnitId = kDebugMode
      ? 'ca-app-pub-3940256099942544/6300978111'
      : 'ca-app-pub-7934748138064768/3957416987';
  static const interstitialAdUnitId = kDebugMode
      ? 'ca-app-pub-3940256099942544/1033173712'
      : 'ca-app-pub-7934748138064768/1239929314';
  static const _startupAdTimeout = Duration(seconds: 5);
  static const _minimumLogicalNavigationsPerInterstitial = 8;
  static const _maxInterstitialsPerSession = 3;
  static const _interstitialCooldown = Duration(minutes: 3);
  static const _appOpenCooldown = Duration(minutes: 2);
  static const _interstitialRetryDelay = Duration(seconds: 20);

  /// Postpone the engine bridge by this much so the first frame can be drawn
  /// first.
  static const _engineWarmUp = Duration(seconds: 2);

  static Future<void>? _initialization;
  static bool _isInitialized = false;
  static InterstitialAd? _interstitialAd;
  static AppOpenAd? _appOpenAd;
  static Future<AppOpenAd?>? _appOpenLoad;
  static Timer? _interstitialRetryTimer;
  static bool _isLoadingInterstitial = false;
  static bool _isShowingInterstitial = false;
  static bool _isShowingAppOpenAd = false;
  static int _logicalNavigationsSinceInterstitial = 0;
  static int _interstitialsShownThisSession = 0;
  static DateTime? _lastInterstitialShownAt;
  static DateTime? _lastAppOpenShownAt;

  /// A full-screen ad is on screen, so another one must not be requested.
  ///
  /// Opening the app and tapping a category can both want the screen within a
  /// second of each other; two simultaneous full-screen ads are dropped by the
  /// SDK (and read as a broken ad flow in AdMob).
  static bool _isFullScreenAdVisible = false;

  /// The caller does not wait more than this for a full-screen ad. A slow
  /// network must never postpone a tap the user already made.
  static const _showAdTimeout = Duration(seconds: 3);

  static bool get _isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String get _adIdMode => kDebugMode ? 'Test' : 'Release';

  static void _debugAdLog(String message) {
    if (kDebugMode) debugPrint('[AdMob][$_adIdMode] $message');
  }

  static void _logAdLoaded(String format, String adUnitId) {
    _debugAdLog('$format onAdLoaded; unitId=$adUnitId');
  }

  static void _logAdFailedToLoad(String format, LoadAdError error) {
    _debugAdLog(
      '$format onAdFailedToLoad; code=${error.code}; '
      'message=${error.message}; domain=${error.domain}',
    );
  }

  static Future<void> initialize() {
    if (!_isSupportedPlatform) {
      _debugAdLog('Initialization skipped: unsupported platform.');
      return Future<void>.value();
    }
    _debugAdLog('MobileAds initialization requested.');
    return _initialization ??= _initialize();
  }

  static Future<bool> get isReady async {
    final initialization = _initialization;
    if (initialization == null) return false;
    await initialization;
    return _isInitialized;
  }

  static Future<void> _initialize() async {
    try {
      // The first frame belongs to the reader's home screen, not to the ads
      // SDK. `MobileAds.initialize()` starts a Play services binding and
      // background requests; yielding first is what keeps a cold start below
      // the "app does not respond" threshold the pre-launch report flags.
      await Future<void>.delayed(_engineWarmUp);
      final status = await MobileAds.instance.initialize();
      _isInitialized = true;
      final adapterSummary = status.adapterStatuses.entries
          .map(
            (entry) =>
                '${entry.key}: ${entry.value.state} '
                '(${entry.value.description})',
          )
          .join('; ');
      _debugAdLog(
        'MobileAds initialized; initialized=$_isInitialized; '
        'adapters=[$adapterSummary]',
      );
      unawaited(_loadInterstitialAd());
      unawaited(_loadAppOpenAd());
    } on PlatformException catch (error, stackTrace) {
      _debugAdLog(
        'MobileAds initialization failed; code=${error.code}; '
        'message=${error.message}',
      );
      debugPrint(
        'Google Mobile Ads initialization failed: $error\n$stackTrace',
      );
    } on MissingPluginException catch (error, stackTrace) {
      _debugAdLog('MobileAds plugin unavailable; message=${error.message}');
      debugPrint(
        'Google Mobile Ads plugin is unavailable: $error\n$stackTrace',
      );
    }
  }

  static Future<T?> pushWithInterstitial<T>(
    BuildContext context,
    Route<T> route,
  ) async {
    // The route is pushed immediately; the ad, when due, is shown over it.
    // Waiting here put an interstitial between the tap and the page it opens,
    // which stalls navigation while the ad loads and can delay the first
    // screen after the startup ad.
    final navigator = Navigator.of(context);
    final pushed = navigator.push<T>(route);

    recordLogicalNavigationTransition();

    return pushed.whenComplete(recordLogicalNavigationTransition);
  }

  static void recordLogicalNavigationTransition() {
    if (_interstitialsShownThisSession >= _maxInterstitialsPerSession) {
      _debugAdLog('Interstitial skipped: session limit reached.');
      return;
    }

    _logicalNavigationsSinceInterstitial++;
    _debugAdLog(
      'Logical navigation count=$_logicalNavigationsSinceInterstitial/'
      '$_minimumLogicalNavigationsPerInterstitial; '
      'session ads=$_interstitialsShownThisSession/'
      '$_maxInterstitialsPerSession.',
    );
    if (_logicalNavigationsSinceInterstitial <
        _minimumLogicalNavigationsPerInterstitial) {
      return;
    }

    unawaited(_showInterstitialAd());
  }

  static Future<void> _loadInterstitialAd() async {
    if (!_isSupportedPlatform ||
        !_isInitialized ||
        _isLoadingInterstitial ||
        (_interstitialRetryTimer?.isActive ?? false) ||
        _interstitialAd != null) {
      return;
    }

    _interstitialRetryTimer?.cancel();
    _isLoadingInterstitial = true;
    try {
      _debugAdLog('Interstitial load requested; unitId=$interstitialAdUnitId.');
      InterstitialAd.load(
        adUnitId: interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _isLoadingInterstitial = false;
            _interstitialAd = ad;
            _logAdLoaded('Interstitial', interstitialAdUnitId);
          },
          onAdFailedToLoad: (error) {
            _isLoadingInterstitial = false;
            _logAdFailedToLoad('Interstitial', error);
            debugPrint('Interstitial ad failed to load: $error');
            _scheduleInterstitialRetry();
          },
        ),
      );
    } on PlatformException catch (error, stackTrace) {
      _isLoadingInterstitial = false;
      debugPrint('Interstitial ad request failed: $error\n$stackTrace');
      _scheduleInterstitialRetry();
    } on MissingPluginException catch (error, stackTrace) {
      _isLoadingInterstitial = false;
      debugPrint('Interstitial ad plugin is unavailable: $error\n$stackTrace');
      _scheduleInterstitialRetry();
    }
  }

  static void _scheduleInterstitialRetry() {
    if (_interstitialRetryTimer?.isActive ?? false) return;
    _debugAdLog(
      'Interstitial retry scheduled in '
      '${_interstitialRetryDelay.inSeconds}s.',
    );
    _interstitialRetryTimer = Timer(_interstitialRetryDelay, () {
      unawaited(_loadInterstitialAd());
    });
  }

  static Future<void> _showInterstitialAd() async {
    if (_interstitialsShownThisSession >= _maxInterstitialsPerSession) {
      _debugAdLog('Interstitial not shown: session limit reached.');
      return;
    }
    if (_logicalNavigationsSinceInterstitial <
        _minimumLogicalNavigationsPerInterstitial) {
      return;
    }

    final lastShownAt = _lastInterstitialShownAt;
    if (lastShownAt != null &&
        DateTime.now().difference(lastShownAt) < _interstitialCooldown) {
      _debugAdLog('Interstitial not shown: 3-minute cooldown is active.');
      return;
    }

    final ad = _interstitialAd;
    if (ad == null || _isShowingInterstitial || _isFullScreenAdVisible) {
      _debugAdLog(
        'Interstitial not shown: ready=${ad != null}, '
        'showing=$_isShowingInterstitial, '
        'fullScreenVisible=$_isFullScreenAdVisible.',
      );
      unawaited(_loadInterstitialAd());
      return;
    }

    _interstitialAd = null;
    _isShowingInterstitial = true;
    _isFullScreenAdVisible = true;
    _lastInterstitialShownAt = DateTime.now();
    _interstitialsShownThisSession++;
    _logicalNavigationsSinceInterstitial = 0;
    _debugAdLog('Interstitial show requested.');
    final completer = Completer<void>();
    var completed = false;

    void finish() {
      if (completed) return;
      completed = true;
      _isShowingInterstitial = false;
      _isFullScreenAdVisible = false;
      ad.dispose();
      unawaited(_loadInterstitialAd());
      completer.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, error) {
        _debugAdLog(
          'Interstitial onAdFailedToShow; code=${error.code}; '
          'message=${error.message}',
        );
        debugPrint('Interstitial ad failed to show: $error');
        finish();
      },
    );

    unawaited(
      ad.show().catchError((Object error, StackTrace stackTrace) {
        debugPrint('Interstitial ad show failed: $error\n$stackTrace');
        finish();
      }),
    );
    await completer.future.timeout(
      _showAdTimeout,
      onTimeout: () {
        // The SDK never called back. Release the state so the next ad can be
        // shown instead of the app looking like it lost its ads for good.
        finish();
      },
    );
  }

  static Future<AppOpenAd?> _loadAppOpenAd() {
    if (!_isSupportedPlatform || !_isInitialized) {
      _debugAdLog(
        'AppOpen load skipped: supported=$_isSupportedPlatform, '
        'initialized=$_isInitialized.',
      );
      return Future<AppOpenAd?>.value();
    }

    final loadedAd = _appOpenAd;
    if (loadedAd != null) return Future<AppOpenAd?>.value(loadedAd);

    final pendingLoad = _appOpenLoad;
    if (pendingLoad != null) return _waitForAppOpenLoad(pendingLoad);

    final completer = Completer<AppOpenAd?>();
    final load = completer.future;
    _appOpenLoad = load;
    void complete(AppOpenAd? ad) {
      if (identical(_appOpenLoad, load)) _appOpenLoad = null;
      if (completer.isCompleted) {
        ad?.dispose();
      } else {
        completer.complete(ad);
      }
    }

    _debugAdLog('AppOpen load requested early; unitId=$appOpenAdUnitId.');
    try {
      AppOpenAd.load(
        adUnitId: appOpenAdUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _logAdLoaded('AppOpen', appOpenAdUnitId);
            _appOpenAd = ad;
            complete(ad);
          },
          onAdFailedToLoad: (error) {
            _logAdFailedToLoad('AppOpen', error);
            debugPrint('App open ad failed to load: $error');
            complete(null);
          },
        ),
      );
    } on PlatformException catch (error, stackTrace) {
      _debugAdLog(
        'AppOpen request failed; code=${error.code}; '
        'message=${error.message}',
      );
      debugPrint('App open ad request failed: $error\n$stackTrace');
      complete(null);
    } on MissingPluginException catch (error, stackTrace) {
      _debugAdLog('AppOpen plugin unavailable; message=${error.message}');
      debugPrint('App open ad plugin is unavailable: $error\n$stackTrace');
      complete(null);
    }

    return _waitForAppOpenLoad(load);
  }

  static Future<AppOpenAd?> _waitForAppOpenLoad(Future<AppOpenAd?> load) {
    return load.timeout(
      _startupAdTimeout,
      onTimeout: () {
        _debugAdLog('AppOpen load wait timed out.');
        return null;
      },
    );
  }

  static Future<void> showStartupAppOpenAd() async {
    if (!_isSupportedPlatform) {
      _debugAdLog('AppOpen skipped: unsupported platform.');
      return;
    }
    final lastShownAt = _lastAppOpenShownAt;
    if (lastShownAt != null &&
        DateTime.now().difference(lastShownAt) < _appOpenCooldown) {
      _debugAdLog('AppOpen skipped: cooldown is active.');
      return;
    }
    final initialization = _initialization;
    if (initialization == null) {
      _debugAdLog('AppOpen skipped: MobileAds initialization was not started.');
      return;
    }
    // Never open on top of an ad that is already filling the screen.
    if (_isFullScreenAdVisible || _isShowingAppOpenAd) {
      _debugAdLog('AppOpen skipped: another full-screen ad is visible.');
      return;
    }

    _isShowingAppOpenAd = true;
    final completer = Completer<void>();
    var completed = false;
    Timer? timeout;

    void finish() {
      if (completed) return;
      completed = true;
      _isShowingAppOpenAd = false;
      timeout?.cancel();
      completer.complete();
    }

    timeout = Timer(_startupAdTimeout, () {
      _debugAdLog('AppOpen initialization wait timed out.');
      finish();
    });
    final initialized = await isReady.timeout(
      _startupAdTimeout,
      onTimeout: () => false,
    );
    if (!initialized || completed) {
      if (!initialized) {
        _debugAdLog('AppOpen not requested: MobileAds is not initialized.');
      }
      finish();
      return completer.future;
    }

    timeout.cancel();
    timeout = Timer(_startupAdTimeout, () {
      _debugAdLog('AppOpen show wait timed out.');
      finish();
    });
    final ad = await _loadAppOpenAd();
    if (completed || ad == null || !_isInitialized) {
      if (ad == null) {
        _debugAdLog('AppOpen unavailable; opening app without ad.');
      }
      if (identical(_appOpenAd, ad)) _appOpenAd = null;
      ad?.dispose();
      finish();
      return completer.future;
    }

    if (identical(_appOpenAd, ad)) _appOpenAd = null;
    timeout.cancel();
    _debugAdLog('AppOpen ready; requesting display.');
    _isFullScreenAdVisible = true;
    _lastAppOpenShownAt = DateTime.now();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        _isFullScreenAdVisible = false;
        ad.dispose();
        finish();
        unawaited(_loadAppOpenAd());
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _debugAdLog(
          'AppOpen onAdFailedToShow; code=${error.code}; '
          'message=${error.message}',
        );
        debugPrint('App open ad failed to show: $error');
        _isFullScreenAdVisible = false;
        ad.dispose();
        finish();
        unawaited(_loadAppOpenAd());
      },
    );
    unawaited(
      ad.show().catchError((Object error, StackTrace stackTrace) {
        debugPrint('App open ad show failed: $error\n$stackTrace');
        _isFullScreenAdVisible = false;
        ad.dispose();
        finish();
        unawaited(_loadAppOpenAd());
      }),
    );
    await completer.future;
  }
}

class AppOpenAdStartupGate extends StatefulWidget {
  final Widget child;
  final Future<void> Function()? startupAdLoader;

  const AppOpenAdStartupGate({
    super.key,
    required this.child,
    this.startupAdLoader,
  });

  @override
  State<AppOpenAdStartupGate> createState() => _AppOpenAdStartupGateState();
}

class _AppOpenAdStartupGateState extends State<AppOpenAdStartupGate> {
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(_showStartupAd());
  }

  Future<void> _showStartupAd() async {
    try {
      await (widget.startupAdLoader?.call() ??
              AdMobService.showStartupAppOpenAd())
          .timeout(
            AdMobService._startupAdTimeout,
            onTimeout: () {
              debugPrint('Startup ad timed out; continuing without blocking.');
            },
          );
    } catch (error, stackTrace) {
      debugPrint(
        'Startup ad failed; continuing without blocking: $error\n$stackTrace',
      );
    } finally {
      if (mounted) setState(() => _isReady = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isReady) return widget.child;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              'جارٍ فتح التطبيق...',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class AdMobBanner extends StatefulWidget {
  const AdMobBanner({super.key});

  @override
  State<AdMobBanner> createState() => _AdMobBannerState();
}

class _AdMobBannerState extends State<AdMobBanner> {
  static const _bannerRetryDelay = Duration(seconds: 8);
  static const _maxBannerRetries = 3;

  BannerAd? _bannerAd;
  BannerAd? _pendingAd;
  AdSize? _adSize;
  int? _requestedWidth;
  Timer? _retryTimer;
  int _retryCount = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      AdMobService._debugAdLog('Banner skipped: unsupported platform.');
      return;
    }

    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0) {
      AdMobService._debugAdLog('Banner skipped: available width=$width.');
      return;
    }
    if (width == _requestedWidth) return;
    _requestedWidth = width;
    AdMobService._debugAdLog(
      'Banner request scheduled; availableWidth=$width.',
    );

    final currentAd = _bannerAd;
    final pendingAd = _pendingAd;
    _bannerAd = null;
    _pendingAd = null;
    _adSize = null;
    _retryCount = 0;
    _retryTimer?.cancel();
    currentAd?.dispose();
    if (!identical(currentAd, pendingAd)) pendingAd?.dispose();

    unawaited(_loadBanner(width));
  }

  Future<void> _loadBanner(int width) async {
    final ready = await AdMobService.isReady;
    if (!ready || !mounted || width != _requestedWidth) {
      AdMobService._debugAdLog(
        'Banner not requested: initialized=$ready, mounted=$mounted, '
        'requestedWidthMatches=${width == _requestedWidth}.',
      );
      return;
    }

    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
      width,
    );
    if (size == null || !mounted || width != _requestedWidth) {
      if (size == null) {
        AdMobService._debugAdLog(
          'Banner size unavailable for width=$width; no request sent.',
        );
        debugPrint('No adaptive banner size is available.');
      }
      return;
    }

    late final BannerAd banner;
    banner = BannerAd(
      adUnitId: AdMobService.bannerAdUnitId,
      request: const AdRequest(),
      size: size,
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (!mounted || width != _requestedWidth) {
            AdMobService._debugAdLog(
              'Banner loaded but widget/width changed; disposing ad.',
            );
            banner.dispose();
            return;
          }
          AdMobService._logAdLoaded('Banner', AdMobService.bannerAdUnitId);
          AdMobService._debugAdLog(
            'Banner displayed in ${size.width}x${size.height} logical pixels.',
          );
          _pendingAd = null;
          setState(() {
            _bannerAd = banner;
            _adSize = size;
          });
        },
        onAdFailedToLoad: (_, error) {
          AdMobService._logAdFailedToLoad('Banner', error);
          debugPrint('Banner ad failed to load: $error');
          if (identical(_pendingAd, banner)) _pendingAd = null;
          banner.dispose();
          _scheduleRetry(width);
        },
      ),
    );
    _pendingAd = banner;
    AdMobService._debugAdLog(
      'Banner load requested; unitId=${AdMobService.bannerAdUnitId}; '
      'size=${size.width}x${size.height}.',
    );
    unawaited(banner.load());
  }

  /// A banner that failed to load is retried while this screen is open.
  ///
  /// Banners are requested as soon as the page opens, which on a cold start is
  /// often the moment the ads SDK is still initializing — the first request
  /// fails and the slot stayed empty until the page was opened again.
  void _scheduleRetry(int width) {
    _retryTimer?.cancel();
    _retryCount++;
    if (_retryCount > _maxBannerRetries) {
      AdMobService._debugAdLog(
        'Banner retry limit reached ($_maxBannerRetries).',
      );
      return;
    }
    AdMobService._debugAdLog(
      'Banner retry $_retryCount/$_maxBannerRetries '
      'in ${_bannerRetryDelay.inSeconds}s.',
    );
    _retryTimer = Timer(_bannerRetryDelay, () {
      if (!mounted || width != _requestedWidth) return;
      unawaited(_loadBanner(width));
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _bannerAd?.dispose();
    if (!identical(_bannerAd, _pendingAd)) _pendingAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _bannerAd;
    final size = _adSize;
    if (ad == null || size == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: AppColors.background,
      alignment: Alignment.center,
      child: SizedBox(
        width: size.width.toDouble(),
        height: size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
