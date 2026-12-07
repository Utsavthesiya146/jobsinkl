import 'dart:async';
import 'dart:collection';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../services/session_persistence_service.dart';
import '../widgets/offline_view.dart';

/// Main WebView shell that keeps the app live-synced with https://jobsinkl.com/.
class JobsWebScreen extends StatefulWidget {
  const JobsWebScreen({super.key});

  @override
  State<JobsWebScreen> createState() => _JobsWebScreenState();
}

class _JobsWebScreenState extends State<JobsWebScreen>
    with WidgetsBindingObserver {
  final GlobalKey _webViewKey = GlobalKey();
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0);
  final ValueNotifier<bool> _initialLoadDoneNotifier = ValueNotifier<bool>(false);

  InAppWebViewController? _webViewController;
  PullToRefreshController? _pullToRefreshController;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _splashSafetyTimer;

  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool _sessionReady = false;
  bool _hasError = false;
  bool _isOffline = false;
  bool _autoLoginAttemptedThisLaunch = false;
  bool _authCheckedThisLaunch = false;
  DateTime? _lastBackPressedAt;

  final InAppWebViewSettings _webSettings = InAppWebViewSettings(
    javaScriptEnabled: true,
    domStorageEnabled: true,
    databaseEnabled: true,
    cacheEnabled: true,
    cacheMode: CacheMode.LOAD_DEFAULT,
    incognito: false,
    hardwareAcceleration: true,
    offscreenPreRaster: true,
    rendererPriorityPolicy: RendererPriorityPolicy(
      rendererRequestedPriority: RendererPriority.RENDERER_PRIORITY_IMPORTANT,
      waivedWhenNotVisible: false,
    ),
    useShouldOverrideUrlLoading: true,
    useOnDownloadStart: true,
    allowFileAccess: true,
    allowContentAccess: true,
    mediaPlaybackRequiresUserGesture: false,
    allowsInlineMediaPlayback: true,
    supportMultipleWindows: true,
    javaScriptCanOpenWindowsAutomatically: true,
    allowsBackForwardNavigationGestures: true,
    sharedCookiesEnabled: true,
    thirdPartyCookiesEnabled: true,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
    supportZoom: false,
    builtInZoomControls: false,
    displayZoomControls: false,
    useHybridComposition: true,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initPullToRefresh();
    _initConnectivity();
    _prepareSession();
    _splashSafetyTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && !_initialLoadDoneNotifier.value) {
        _initialLoadDoneNotifier.value = true;
      }
    });
  }

  Future<void> _prepareSession() async {
    await SessionPersistenceService.restoreCookiesBeforeLoad();
    if (mounted) {
      setState(() => _sessionReady = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      SessionPersistenceService.persistCurrentCookies(force: true);
    }
  }

  void _initPullToRefresh() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    _pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(
        color: AppConfig.brandNavy,
        backgroundColor: Colors.white,
      ),
      onRefresh: () async {
        await _reloadCurrentPage();
      },
    );
  }

  Future<void> _initConnectivity() async {
    final initial = await Connectivity().checkConnectivity();
    _updateConnectivityState(initial);
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final wasOfflineOrErrored = _isOffline || _hasError;
      _updateConnectivityState(results);
      if (wasOfflineOrErrored && !_isOffline) {
        _reloadCurrentPage();
      }
    });
  }

  void _updateConnectivityState(List<ConnectivityResult> results) {
    final offline =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (mounted && offline != _isOffline) {
      setState(() {
        _isOffline = offline;
      });
      if (offline && !_initialLoadDoneNotifier.value) {
        _initialLoadDoneNotifier.value = true;
      }
    }
  }

  Future<void> _reloadCurrentPage() async {
    if (!mounted) return;
    if (_hasError) {
      setState(() {
        _hasError = false;
      });
    }
    if (_webViewController == null) return;
    final currentUrl = await _webViewController!.getUrl();
    if (currentUrl == null || currentUrl.toString() == 'about:blank') {
      await _webViewController!.loadUrl(
        urlRequest: URLRequest(url: WebUri(AppConfig.baseUrl)),
      );
    } else {
      await _webViewController!.reload();
    }
  }

  bool _shouldRunAuthCheck(Uri uri) {
    if (!_authCheckedThisLaunch) return true;
    if (SessionPersistenceService.hasPendingLoginHint) return true;
    final path = uri.path.toLowerCase();
    return path.contains('login') ||
        path.contains('logout') ||
        path.startsWith('/user') ||
        path.startsWith('/company') ||
        path.startsWith('/employer') ||
        path.startsWith('/partner') ||
        path.startsWith('/employee');
  }

  Future<void> _handlePostLoadSession(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    final rawUrl = url?.toString() ?? '';
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !AppConfig.isInAppHost(uri.host)) return;

    if (uri.path.toLowerCase().contains('/logout')) {
      await SessionPersistenceService.clearSession();
      return;
    }

    unawaited(SessionPersistenceService.persistCurrentCookies());

    if (!_shouldRunAuthCheck(uri)) return;
    _authCheckedThisLaunch = true;

    final rawStatus = await controller.evaluateJavascript(
      source: AppConfig.authStatusCheckJs,
    );
    if (rawStatus is! Map) return;
    if (rawStatus['ignore'] == true) return;

    if (rawStatus['isLogoutPage'] == true) {
      await SessionPersistenceService.clearSession();
      return;
    }

    if (rawStatus['isLoggedIn'] == true) {
      await SessionPersistenceService.promotePendingLogin();
      return;
    }

    if (rawStatus['isRegisterOrReset'] == true) return;

    if (!_autoLoginAttemptedThisLaunch) {
      final savedLogin = await SessionPersistenceService.getSavedLogin();
      if (savedLogin != null) {
        _autoLoginAttemptedThisLaunch = true;
        await _performSilentAutoLogin(controller, savedLogin);
      }
    }
  }

  Future<void> _performSilentAutoLogin(
    InAppWebViewController controller,
    Map<String, dynamic> savedLogin,
  ) async {
    final actionUrl = savedLogin['actionUrl'] as String?;
    final fields = savedLogin['fields'];
    if (actionUrl == null || fields is! Map) return;

    try {
      final result = await controller.callAsyncJavaScript(
        functionBody: '''
          var body = new URLSearchParams();
          for (var k in fields) {
            if (Object.prototype.hasOwnProperty.call(fields, k)) {
              body.append(k, fields[k]);
            }
          }
          var resp = await fetch(actionUrl, {
            method: 'POST',
            headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
            body: body.toString(),
            credentials: 'include',
            redirect: 'follow'
          });
          return { ok: resp.ok, url: resp.url || '' };
        ''',
        arguments: <String, dynamic>{
          'actionUrl': actionUrl,
          'fields': fields,
        },
      );

      await SessionPersistenceService.persistCurrentCookies(force: true);

      final resultMap = result?.value;
      if (resultMap is Map) {
        final redirectedUrl = resultMap['url']?.toString() ?? '';
        final redirectedUri = Uri.tryParse(redirectedUrl);
        if (redirectedUri != null &&
            AppConfig.isInAppHost(redirectedUri.host) &&
            !redirectedUri.path.toLowerCase().contains('login')) {
          await controller.loadUrl(
            urlRequest: URLRequest(url: WebUri(redirectedUrl)),
          );
          return;
        }
      }
      await controller.reload();
    } catch (_) {
      // Ignore silent auto-login errors so user can still interact normally.
    }
  }

  Future<bool> _openExternalUri(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  NavigationActionPolicy _decideNavigationPolicy(
    WebUri? webUri, {
    required bool isMainFrame,
  }) {
    if (webUri == null) return NavigationActionPolicy.ALLOW;
    final uri = Uri.tryParse(webUri.toString());
    if (uri == null) return NavigationActionPolicy.ALLOW;

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      if (scheme == 'about' || scheme == 'blob' || scheme == 'data') {
        return NavigationActionPolicy.ALLOW;
      }
      _openExternalUri(uri);
      return NavigationActionPolicy.CANCEL;
    }

    if (!isMainFrame) {
      return NavigationActionPolicy.ALLOW;
    }

    if (_isIos &&
        isMainFrame &&
        ((AppConfig.isInAppHost(uri.host) &&
                AppConfig.isIosRestrictedPath(uri)) ||
            AppConfig.isPaymentHost(uri.host))) {
      return NavigationActionPolicy.CANCEL;
    }

    if (AppConfig.isInAppHost(uri.host) || AppConfig.isPaymentHost(uri.host)) {
      if (uri.scheme.toLowerCase() == 'http' &&
          AppConfig.isInAppHost(uri.host)) {
        final upgraded = uri.replace(scheme: 'https');
        _webViewController?.loadUrl(
          urlRequest: URLRequest(url: WebUri(upgraded.toString())),
        );
        return NavigationActionPolicy.CANCEL;
      }
      return NavigationActionPolicy.ALLOW;
    }

    _openExternalUri(uri);
    return NavigationActionPolicy.CANCEL;
  }

  Future<void> _handleBackNavigation() async {
    if (_webViewController != null && await _webViewController!.canGoBack()) {
      await _webViewController!.goBack();
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit JobsInKL'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    await SessionPersistenceService.persistCurrentCookies(force: true);
    await SystemNavigator.pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SessionPersistenceService.persistCurrentCookies(force: true);
    _connectivitySub?.cancel();
    _splashSafetyTimer?.cancel();
    _pullToRefreshController?.dispose();
    _progressNotifier.dispose();
    _initialLoadDoneNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showOffline = _isOffline || _hasError;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: AppConfig.brandNavy,
        body: SafeArea(
          child: Container(
            color: Colors.white,
            child: Stack(
              children: [
                if (_sessionReady)
                  InAppWebView(
                    key: _webViewKey,
                    initialUrlRequest: URLRequest(
                      url: WebUri(AppConfig.baseUrl),
                    ),
                    initialUserScripts: UnmodifiableListView<UserScript>([
                      UserScript(
                        source: AppConfig.buildAppCssInjectionJs(isIos: _isIos),
                        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                      ),
                      UserScript(
                        source: AppConfig.sessionBridgeJs,
                        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
                      ),
                      if (_isIos)
                        UserScript(
                          source: AppConfig.iosHidePricingDomJs,
                          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
                        ),
                    ]),
                    initialSettings: _webSettings,
                    pullToRefreshController: _pullToRefreshController,
                    onWebViewCreated: (controller) {
                      _webViewController = controller;
                      controller.addJavaScriptHandler(
                        handlerName: 'jkOnLoginSubmit',
                        callback: (args) async {
                          if (args.isNotEmpty && args.first is Map) {
                            await SessionPersistenceService.savePendingLogin(
                              Map<String, dynamic>.from(args.first as Map),
                            );
                          }
                        },
                      );
                      controller.addJavaScriptHandler(
                        handlerName: 'jkOnLogout',
                        callback: (_) async {
                          await SessionPersistenceService.clearSession();
                        },
                      );
                    },
                    onLoadStart: (controller, url) async {
                      final raw = url?.toString().toLowerCase() ?? '';
                      if (raw.contains('/logout')) {
                        await SessionPersistenceService.clearSession();
                      }
                      if (mounted && _hasError) {
                        setState(() => _hasError = false);
                      }
                    },
                    onPageCommitVisible: (controller, url) {
                      if (!_initialLoadDoneNotifier.value) {
                        _initialLoadDoneNotifier.value = true;
                      }
                    },
                    onProgressChanged: (controller, progress) {
                      if (!mounted) return;
                      if (progress == 100) {
                        _pullToRefreshController?.endRefreshing();
                      }
                      _progressNotifier.value = progress / 100.0;
                      if (progress >= 55 && !_initialLoadDoneNotifier.value) {
                        _initialLoadDoneNotifier.value = true;
                      }
                    },
                    onLoadStop: (controller, url) async {
                      _pullToRefreshController?.endRefreshing();
                      _progressNotifier.value = 1.0;
                      if (!_initialLoadDoneNotifier.value) {
                        _initialLoadDoneNotifier.value = true;
                      }
                      await _handlePostLoadSession(controller, url);
                    },
                    onReceivedError: (controller, request, error) {
                      _pullToRefreshController?.endRefreshing();
                      if (request.isForMainFrame != true) return;
                      if (error.type == WebResourceErrorType.CANCELLED) return;
                      if (!mounted) return;
                      _initialLoadDoneNotifier.value = true;
                      setState(() {
                        _hasError = true;
                      });
                    },
                    shouldOverrideUrlLoading:
                        (controller, navigationAction) async {
                      return _decideNavigationPolicy(
                        navigationAction.request.url,
                        isMainFrame: navigationAction.isForMainFrame,
                      );
                    },
                    onCreateWindow: (controller, createWindowAction) async {
                      final targetUrl = createWindowAction.request.url;
                      if (targetUrl != null) {
                        final uri = Uri.tryParse(targetUrl.toString());
                        if (uri != null) {
                          if (_isIos &&
                              ((AppConfig.isInAppHost(uri.host) &&
                                      AppConfig.isIosRestrictedPath(uri)) ||
                                  AppConfig.isPaymentHost(uri.host))) {
                            return false;
                          }
                          if (AppConfig.isInAppHost(uri.host) ||
                              AppConfig.isPaymentHost(uri.host)) {
                            await controller.loadUrl(
                              urlRequest: createWindowAction.request,
                            );
                          } else {
                            await _openExternalUri(uri);
                          }
                        }
                      }
                      return false;
                    },
                    onDownloadStartRequest: (controller, request) async {
                      final uri = Uri.tryParse(request.url.toString());
                      if (uri != null) {
                        await _openExternalUri(uri);
                      }
                    },
                    onPermissionRequest: (controller, request) async {
                      return PermissionResponse(
                        resources: request.resources,
                        action: PermissionResponseAction.GRANT,
                      );
                    },
                    onGeolocationPermissionsShowPrompt:
                        (controller, origin) async {
                      return GeolocationPermissionShowPromptResponse(
                        origin: origin,
                        allow: true,
                        retain: true,
                      );
                    },
                  ),
                if (!showOffline)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _progressNotifier,
                      builder: (context, progress, _) {
                        if (progress <= 0 || progress >= 1.0) {
                          return const SizedBox.shrink();
                        }
                        return LinearProgressIndicator(
                          value: progress,
                          minHeight: 2.5,
                          backgroundColor: Colors.transparent,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppConfig.brandGold,
                          ),
                        );
                      },
                    ),
                  ),
                if (showOffline)
                  Positioned.fill(
                    child: OfflineView(onRetry: _reloadCurrentPage),
                  ),
                if (!showOffline)
                  Positioned.fill(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _initialLoadDoneNotifier,
                      builder: (context, done, _) {
                        return IgnorePointer(
                          ignoring: done,
                          child: done
                              ? const SizedBox.shrink()
                              : _InitialSplashOverlay(),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InitialSplashOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/branding/logo.png',
              height: 112,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.8,
                valueColor: AlwaysStoppedAnimation<Color>(AppConfig.brandNavy),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
