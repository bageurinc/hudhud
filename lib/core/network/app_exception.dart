import 'package:masjid_app/core/i18n/i18n.dart';

class AppException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  AppException({
    required this.message,
    this.statusCode,
    this.details,
  });

  @override
  String toString() =>
      'AppException(statusCode: $statusCode, message: $message)';
}

class NetworkException extends AppException {
  NetworkException({
    String? message,
  }) : super(message: message ?? i18n('lainnya.err_network'));
}

class ServerException extends AppException {
  ServerException({
    String? message,
    super.statusCode,
  }) : super(message: message ?? i18n('lainnya.err_server'));
}

class UnauthorizedException extends AppException {
  UnauthorizedException({
    String? message,
  }) : super(
            message: message ?? i18n('lainnya.err_session'),
            statusCode: 401);
}

class NotFoundException extends AppException {
  NotFoundException({String? message})
      : super(
            message: message ?? i18n('lainnya.err_not_found'),
            statusCode: 404);
}
