import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/l10n/generated/app_localizations.dart';

enum FailureKind {
  unavailable,
  network,
  rateLimit,
  expiredCode,
  unauthorized,
  partialSave,
  notFound,
  unknown,
  photoTooLarge,
  invalidPhoto,
  photoLimit,
  photoPermission,
  subscriptionRequired,
  messagingForbidden,
  invalidMessage,
  reportAlreadySent,
  invalidReport,
}

class AppFailure implements Exception {
  const AppFailure(this.kind);
  final FailureKind kind;
  static AppFailure from(Object error) {
    if (error is AppFailure) return error;
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException ||
        error is AuthRetryableFetchException) {
      return const AppFailure(FailureKind.network);
    }
    if (error is AuthException) {
      if (error.statusCode == '429' ||
          error.code == 'over_email_send_rate_limit' ||
          error.code == 'over_request_rate_limit') {
        return const AppFailure(FailureKind.rateLimit);
      }
      if (error.code == 'otp_expired' || error.code == 'otp_disabled') {
        return const AppFailure(FailureKind.expiredCode);
      }
      if (error.statusCode == '401') {
        return const AppFailure(FailureKind.unauthorized);
      }
    }
    if (error is PostgrestException && error.code == 'P0002') {
      return const AppFailure(FailureKind.notFound);
    }
    return const AppFailure(FailureKind.unknown);
  }

  String message(AppLocalizations l10n) => switch (kind) {
    FailureKind.subscriptionRequired => l10n.messageSubscriptionRequired,
    FailureKind.messagingForbidden => l10n.messageForbidden,
    FailureKind.invalidMessage => l10n.messageInvalid,
    FailureKind.reportAlreadySent => l10n.reportAlreadySent,
    FailureKind.invalidReport => l10n.reportInvalid,
    FailureKind.unavailable => l10n.authUnavailable,
    FailureKind.network => l10n.errorNetwork,
    FailureKind.rateLimit => l10n.errorRateLimit,
    FailureKind.expiredCode => l10n.errorExpiredCode,
    FailureKind.unauthorized => l10n.errorUnauthorized,
    FailureKind.partialSave => l10n.errorPartialSave,
    FailureKind.notFound => l10n.profileUnavailable,
    FailureKind.unknown => l10n.errorGeneric,
    FailureKind.photoTooLarge => l10n.photoTooLarge,
    FailureKind.invalidPhoto => l10n.photoInvalid,
    FailureKind.photoLimit => l10n.photoLimit,
    FailureKind.photoPermission => l10n.photoPermission,
  };
}
