import 'dart:convert';
import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig({
    this.supabaseUrl = '',
    this.publishableKey = '',
    this.apiUrl = '',
    this.siteUrl = '',
    this.otpLength = 8,
    this.resendSeconds = 60,
  });

  factory AppConfig.environment() => AppConfig(
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    publishableKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    apiUrl: const String.fromEnvironment('API_URL'),
    siteUrl: const String.fromEnvironment('SITE_URL'),
    otpLength: const int.fromEnvironment('OTP_LENGTH', defaultValue: 8),
    resendSeconds: const int.fromEnvironment(
      'OTP_RESEND_SECONDS',
      defaultValue: 60,
    ),
  );

  final String supabaseUrl;
  final String publishableKey;
  final String apiUrl;
  final String siteUrl;
  final int otpLength;
  final int resendSeconds;

  bool get isConfigured =>
      _validUrl(supabaseUrl) &&
      _validUrl(apiUrl) &&
      _validUrl(siteUrl) &&
      _isPublicKey(publishableKey) &&
      !supabaseUrl.contains('your-project') &&
      otpLength >= 6 &&
      otpLength <= 10 &&
      resendSeconds >= 1;

  bool _isPublicKey(String value) {
    if (value.startsWith('sb_publishable_')) return true;
    try {
      final parts = value.split('.');
      if (parts.length != 3) return false;
      final claims =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
              )
              as Map;
      return claims['role'] == 'anon';
    } catch (_) {
      return false;
    }
  }

  bool _validUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return false;
    }
    return uri.scheme == 'https' || (kDebugMode && uri.scheme == 'http');
  }

  Uri? legalUri(String path) {
    if (!_validUrl(siteUrl)) return null;
    return Uri.parse('${siteUrl.replaceFirst(RegExp(r'/+$'), '')}/$path');
  }
}
