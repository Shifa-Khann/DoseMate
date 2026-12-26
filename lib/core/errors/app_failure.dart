/// User-facing failure returned by repositories and services.
///
/// Widgets should always display [message] and never raw exception text.
class AppFailure implements Exception {
  const AppFailure(
    this.message, {
    this.code = 'unknown',
    this.isRetryable = false,
  });

  final String message;
  final String code;
  final bool isRetryable;

  static const AppFailure offline = AppFailure(
    'You appear to be offline. Please check your internet connection and try again.',
    code: 'offline',
    isRetryable: true,
  );

  static const AppFailure unexpected = AppFailure(
    'Something went wrong. Please try again.',
    code: 'unexpected',
    isRetryable: true,
  );

  @override
  String toString() => message;
}
