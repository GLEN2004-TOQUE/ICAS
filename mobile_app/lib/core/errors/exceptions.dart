/// Low-level exceptions thrown by data sources.
///
/// Data sources speak in exceptions because that is what packages like sqflite
/// already do. Repositories catch these and translate them into the
/// user-facing `Failure` types in `failures.dart`.
library;

/// Base class so a repository can catch every ICAS data-source error at once.
abstract class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// A SQLite read or write failed.
class CacheException extends AppException {
  const CacheException([super.message = 'Local database operation failed.']);
}

/// A Firebase / HTTP call failed. Not used yet, kept for the sync service.
class ServerException extends AppException {
  const ServerException([super.message = 'Remote server request failed.']);
}

/// The device has no usable internet connection.
class NetworkException extends AppException {
  const NetworkException([super.message = 'No internet connection.']);
}

/// The MQTT client could not connect, subscribe or publish.
class MqttException extends AppException {
  const MqttException([super.message = 'MQTT broker is unavailable.']);
}

/// Firebase Authentication rejected the credentials.
class AuthException extends AppException {
  const AuthException([super.message = 'Authentication failed.']);
}

/// A stored row or MQTT payload could not be turned into a model.
class ParsingException extends AppException {
  const ParsingException([super.message = 'Received data was malformed.']);
}
