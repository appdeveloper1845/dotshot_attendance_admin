/// Typed application exceptions for consistent error handling across services,
/// repositories, controllers, and UI feedback.
class AppException implements Exception {
  final String code;
  final String message;
  final Object? cause;

  const AppException({
    required this.code,
    required this.message,
    this.cause,
  });

  factory AppException.unauthenticated([String? message]) => AppException(
        code: 'unauthenticated',
        message: message ?? 'Your session has expired. Please sign in again.',
      );

  factory AppException.permissionDenied([String? message]) => AppException(
        code: 'permission-denied',
        message: message ?? 'You do not have permission to perform this action.',
      );

  factory AppException.notFound([String? message]) => AppException(
        code: 'not-found',
        message: message ?? 'The requested record could not be found.',
      );

  factory AppException.validation(String message) => AppException(
        code: 'validation-error',
        message: message,
      );

  factory AppException.network([String? message]) => AppException(
        code: 'network-error',
        message: message ?? 'Network error. Please check your internet connection.',
      );

  factory AppException.storage(String message, {Object? cause}) => AppException(
        code: 'storage-error',
        message: message,
        cause: cause,
      );

  factory AppException.featureDisabled(String message) => AppException(
        code: 'feature-disabled',
        message: message,
      );

  factory AppException.unknown(String message, {Object? cause}) => AppException(
        code: 'unknown',
        message: message,
        cause: cause,
      );

  @override
  String toString() => message;
}
