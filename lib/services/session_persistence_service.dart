import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

/// Persists WebView session cookies to disk and stores confirmed login
/// credentials locally so users stay logged in across app restarts.
class SessionPersistenceService {
  SessionPersistenceService._();

  static const String _cookiesKey = 'jk_saved_cookies_v1';
  static const String _savedLoginKey = 'jk_saved_login_v1';
  static const String _pendingLoginKey = 'jk_pending_login_v1';
  static const MethodChannel _cookieChannel =
      MethodChannel('com.jobsinkl.app/cookies');

  static final CookieManager _cookieManager = CookieManager.instance();
  static DateTime? _lastPersistAt;
  static bool _hasPendingLoginCached = false;

  /// Restores previously persisted cookies into the WebView cookie store
  /// before the initial URL request is dispatched, skipping disk work when
  /// the native WebView cookie store already holds `ci_session`.
  static Future<void> restoreCookiesBeforeLoad() async {
    try {
      final url = WebUri(AppConfig.baseUrl);
      final existingSession = await _cookieManager.getCookie(
        url: url,
        name: 'ci_session',
      );
      if (existingSession != null && existingSession.value.toString().isNotEmpty) {
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cookiesKey);
      if (raw == null || raw.isEmpty) return;

      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final fallbackExpiry = DateTime.now()
          .add(const Duration(days: 30))
          .millisecondsSinceEpoch;

      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final name = item['name'] as String?;
        final value = item['value'] as String?;
        if (name == null || value == null || name.isEmpty) continue;

        final storedExpiry = item['expiresDate'] as int?;
        final effectiveExpiry =
            (storedExpiry == null || storedExpiry <= nowMs)
                ? fallbackExpiry
                : storedExpiry;

        await _cookieManager.setCookie(
          url: url,
          name: name,
          value: value,
          domain: item['domain'] as String? ?? AppConfig.primaryHost,
          path: item['path'] as String? ?? '/',
          expiresDate: effectiveExpiry,
          isHttpOnly: item['isHttpOnly'] as bool?,
          isSecure: item['isSecure'] as bool? ?? true,
        );
      }
      await flushCookies();
    } catch (_) {
      // Never block app startup if cookie restoration fails.
    }
  }

  /// Flushes WebView cookies to persistent storage and backs them up locally.
  /// Debounced by default so rapid page navigations stay snappy.
  static Future<void> persistCurrentCookies({bool force = false}) async {
    try {
      final now = DateTime.now();
      if (!force &&
          _lastPersistAt != null &&
          now.difference(_lastPersistAt!) < const Duration(seconds: 20)) {
        return;
      }
      _lastPersistAt = now;

      await flushCookies();
      final cookies = await _cookieManager.getCookies(
        url: WebUri(AppConfig.baseUrl),
      );
      if (cookies.isEmpty) return;

      final serialized = cookies
          .map(
            (c) => <String, dynamic>{
              'name': c.name,
              'value': c.value,
              'domain': c.domain,
              'path': c.path,
              'expiresDate': c.expiresDate,
              'isHttpOnly': c.isHttpOnly,
              'isSecure': c.isSecure,
            },
          )
          .toList();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cookiesKey, jsonEncode(serialized));
    } catch (_) {
      // Ignore transient WebView cookie read errors.
    }
  }

  /// Forces the underlying native cookie store to flush memory buffers to disk.
  static Future<void> flushCookies() async {
    try {
      await _cookieChannel.invokeMethod<void>('flush');
    } catch (_) {
      // No-op on platforms where native flush channel is not registered.
    }
  }

  /// Temporarily stores submitted login form data until post-login page confirms success.
  static Future<void> savePendingLogin(Map<String, dynamic> payload) async {
    final actionUrl = payload['actionUrl'] as String?;
    final rawFields = payload['fields'];
    if (actionUrl == null || actionUrl.isEmpty || rawFields is! Map) return;

    final fields = <String, String>{};
    rawFields.forEach((key, value) {
      if (key != null && value != null) {
        fields[key.toString()] = value.toString();
      }
    });
    if (fields.isEmpty) return;

    _hasPendingLoginCached = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pendingLoginKey,
      jsonEncode({'actionUrl': actionUrl, 'fields': fields}),
    );
  }

  /// Promotes pending login credentials to permanent saved session once authenticated.
  static Future<void> promotePendingLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getString(_pendingLoginKey);
    _hasPendingLoginCached = false;
    if (pending == null || pending.isEmpty) return;
    await prefs.setString(_savedLoginKey, pending);
    await prefs.remove(_pendingLoginKey);
    await persistCurrentCookies(force: true);
  }

  static bool get hasPendingLoginHint => _hasPendingLoginCached;

  /// Returns saved login payload if present, or null.
  static Future<Map<String, dynamic>?> getSavedLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedLoginKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed = jsonDecode(raw);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {}
    return null;
  }

  /// Clears saved cookies and credentials when the user explicitly logs out.
  static Future<void> clearSession() async {
    try {
      _hasPendingLoginCached = false;
      _lastPersistAt = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cookiesKey);
      await prefs.remove(_savedLoginKey);
      await prefs.remove(_pendingLoginKey);
      await _cookieManager.deleteAllCookies();
      await flushCookies();
    } catch (_) {}
  }
}
