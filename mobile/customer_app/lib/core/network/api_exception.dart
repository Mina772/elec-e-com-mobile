/// Typed API failure surfaced to the UI layer.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.code = 'UNKNOWN',
    this.statusCode,
    this.details,
  });

  final String message;
  final String code;
  final int? statusCode;
  final dynamic details;

  bool get isNetwork => code == 'NETWORK' || code == 'TIMEOUT';
  bool get isAuth => statusCode == 401;

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}
