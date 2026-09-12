/// Abstraction over "does this device currently have internet?".
///
/// The repositories and the sync service depend on this interface rather than
/// on a concrete implementation, so the connectivity check can be swapped for
/// `connectivity_plus` later, or faked in tests, without touching them.
abstract interface class NetworkInfo {
  /// One-off check.
  Future<bool> get isConnected;

  /// Emits every time the connection state changes.
  Stream<bool> get onStatusChange;

  /// The most recently observed value, available without awaiting.
  bool get lastKnownStatus;
}
