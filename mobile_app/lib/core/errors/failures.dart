/// User-facing error types produced by the repository layer.
///
/// A `Failure` always carries a [message] that is safe to show in the UI.
/// Repositories throw these instead of returning `Either`, which keeps the
/// code readable for beginners while still working naturally with Riverpod:
/// `AsyncValue.error` captures the thrown Failure and the widgets simply read
/// `failure.message`.
library;

/// Base class for every recoverable ICAS error.
sealed class Failure implements Exception {
  const Failure(this.message);

  /// Short sentence written for a non-technical user.
  final String message;

  @override
  String toString() => message;
}

/// Reading from or writing to the local SQLite database failed.
class CacheFailure extends Failure {
  const CacheFailure([
    super.message = 'Could not read the data stored on this device.',
  ]);
}

/// The remote backend (Firebase) rejected or dropped the request.
class ServerFailure extends Failure {
  const ServerFailure([
    super.message =
        'The server could not be reached. Data stays on this device.',
  ]);
}

/// The device is offline. Expected often, and never fatal in an
/// offline-first app.
class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'You are offline. ICAS will keep saving data locally.',
  ]);
}

/// The MQTT broker is unreachable, so live sensor updates have stopped.
class MqttFailure extends Failure {
  const MqttFailure([
    super.message = 'Lost the live connection to the tank sensors.',
  ]);
}

/// Sign-in or registration failed.
class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Incorrect email or password.']);
}

/// A query succeeded but there was nothing to show.
class EmptyDataFailure extends Failure {
  const EmptyDataFailure([
    super.message = 'No readings have been recorded yet.',
  ]);
}

/// Anything that was not anticipated.
class UnexpectedFailure extends Failure {
  const UnexpectedFailure([
    super.message = 'Something went wrong. Please try again.',
  ]);
}
