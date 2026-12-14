import 'dart:async';
import 'dart:io';

import '../../l10n/app_localizations.dart';

/// A user-presentable failure from the Lemmy API or the network layer.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.isUnauthorized = false,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;

  /// The stored session is no longer accepted by the instance.
  final bool isUnauthorized;

  /// No HTTP response was received (connection, TLS or timeout failure).
  final bool isNetworkError;

  @override
  String toString() => message;

  static ApiException network(Object error) {
    if (error is TimeoutException) {
      return const ApiException(
        'The instance took too long to respond. Check your connection and try again.',
        isNetworkError: true,
      );
    }
    if (error is SocketException) {
      return const ApiException(
        'Could not reach the instance. Check your connection and the instance URL.',
        isNetworkError: true,
      );
    }
    if (error is HttpException) {
      return const ApiException(
        'The connection to the instance failed. Try again.',
        isNetworkError: true,
      );
    }
    return const ApiException(
      'A network error occurred. Check your connection and try again.',
      isNetworkError: true,
    );
  }

  static String friendly(Object error) {
    if (error is ApiException) return error.message;
    return 'Something went wrong. Please try again.';
  }
}

/// Localized variant of [ApiException.friendly]: maps status codes and
/// error kinds to localized messages, falling back to the server's message
/// for unclassified API errors.
String friendlyLocalized(AppLocalizations l, Object error) {
  if (error is ApiException) {
    if (error.isUnauthorized) return l.errSessionExpired;
    if (error.isNetworkError) return l.errNetwork;
    final status = error.statusCode;
    if (status == 401) return l.errSessionExpired;
    if (status == 403) return l.errForbidden;
    if (status == 404) return l.errEndpointNotSupported;
    if (status == 429) return l.errRateLimited;
    if (status != null && status >= 500) return l.errServer;
    if (error.message.startsWith('Sign in to ')) {
      return l.errSignInRequired;
    }
    if (error.message == 'Connect to an instance first.') {
      return l.errConnectFirst;
    }
    if (error.message.startsWith('The instance did not accept')) {
      return l.errSessionNotAccepted;
    }
    if (error.message.isEmpty) return l.errGeneric;
    if (error.message == 'The instance did not return a session token.') {
      return l.errNoToken;
    }
    if (error.message.isNotEmpty) return error.message;
    return l.errGeneric;
  }
  return l.errGeneric;
}

/// True when the server rejected a too-deep pagination request with
/// `couldnt_get_posts` (HTTP 400) instead of returning an empty page.
/// Lemmy does this past the end of a feed/search/profile result set, so
/// paginators should treat it as a clean end-of-list, not an error.
bool isEndOfListError(Object error) =>
    error is ApiException && error.message.contains('couldnt_get_posts');
