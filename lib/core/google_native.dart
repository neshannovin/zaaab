import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'applog.dart';

// =====================================================================
//  Shavix 4.2 – native Google sign-in (Android only)
//   google_sign_in 7 → Android Credential Manager: the account picker
//   is a bottom sheet INSIDE the app (no browser, no background realtime
//   connection – the reason the old flow failed with «Auth failed»).
//   The ID token is issued for the Web client id (serverClientId) and is
//   verified by the server route POST /api/shavix/google-native.
//   Requirements (see README_SERVER_FA.md): an «Android» OAuth client in
//   the same Google Cloud project with package com.shavix.shavix and the
//   SHA-1 of the release keystore used by the GitHub workflow.
//   Windows keeps the browser flow.
// =====================================================================

class GoogleNativeError implements Exception {
  final String fa;
  final String code;
  GoogleNativeError(this.fa, [this.code = '']);
  @override
  String toString() => fa;
}

class GoogleNative {
  /// Web application client id (public, not a secret).
  static const webClientId = '572264697200-lg5frf8nvtrb031vhkrb9hr1r4lb1179.apps.googleusercontent.com';

  static Future<void>? _init;

  static bool get available => !kIsWeb && Platform.isAndroid;

  static Future<void> _ensure() {
    return _init ??= () async {
      try {
        await GoogleSignIn.instance.initialize(serverClientId: webClientId);
      } catch (e) {
        _init = null;
        rethrow;
      }
    }();
  }

  /// Opens the in-app account picker and returns the Google ID token.
  /// Returns null when the user closed the picker.
  static Future<String?> idToken() async {
    if (!available) throw GoogleNativeError('ورود بومی گوگل فقط روی اندروید است.');
    try {
      await _ensure().timeout(const Duration(seconds: 15));
    } catch (e) {
      AppLog.w('google init: $e');
      throw GoogleNativeError('سرویس ورود گوگل روی این گوشی آماده نشد.', 'init');
    }
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw GoogleNativeError('گوگل شناسه ورود را برنگرداند.', 'no_token');
      }
      return token;
    } on GoogleSignInException catch (e) {
      final d = (e.description ?? '').trim();
      final tech = '[${e.code.name}${d.isEmpty ? '' : ': $d'}]';
      AppLog.w('google sign-in: ${e.code.name} $d');
      // v4.2.1: Android reports a wrong app signature / Google Cloud setup
      // (e.g. "[16] Reauth failed") as «canceled» too. Returning null here
      // made the app silently do nothing, so now it is always shown.
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw GoogleNativeError(
          'ورود کامل نشد. اگر خودت انصراف ندادی، یعنی تنظیمات امضای برنامه در Google Cloud (Android client و SHA-1) درست نیست.\n$tech',
          'canceled',
        );
      }
      throw GoogleNativeError('${_fa(e.code.name, d)}\n$tech', e.code.name);
    } on GoogleNativeError {
      rethrow;
    } catch (e) {
      AppLog.w('google sign-in: $e');
      throw GoogleNativeError('ورود با گوگل روی این گوشی انجام نشد.\n[$e]', 'unknown');
    }
  }

  static String _fa(String code, String desc) {
    final d = desc.toLowerCase();
    if (code == 'clientConfigurationError' || code == 'providerConfigurationError' || d.contains('developer console') || d.contains('10:')) {
      return 'پیکربندی ورود گوگل برای این نسخه کامل نیست (SHA-1 امضای برنامه در Google Cloud ثبت نشده).';
    }
    if (code == 'uiUnavailable') return 'پنجره‌ی انتخاب حساب گوگل باز نشد.';
    if (code == 'interrupted') return 'ورود با گوگل نیمه‌کاره ماند؛ دوباره تلاش کن.';
    if (d.contains('no credential') || d.contains('no account')) return 'هیچ حساب گوگلی روی این گوشی نیست؛ از «روش دیگر» یا ایمیل استفاده کن.';
    return 'ورود با گوگل روی این گوشی انجام نشد.';
  }

  /// Forget the chosen account so that the picker appears again next time.
  static Future<void> signOutQuietly() async {
    if (!available) return;
    try {
      await _ensure().timeout(const Duration(seconds: 5));
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
