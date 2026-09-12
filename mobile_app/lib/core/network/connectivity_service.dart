import 'dart:async';
import 'dart:io';

import '../constants/app_constants.dart';
import 'network_info.dart';

/// Detects internet access by attempting a DNS lookup on a timer.
///
/// A DNS lookup is used instead of the `connectivity_plus` package because
/// that package reports whether Wi-Fi is *attached*, not whether the internet
/// is actually reachable — and the sync service needs the latter. This keeps
/// the dependency list minimal, which the project brief asks for.
///
/// Every failure path returns `false` rather than throwing: being offline is a
/// normal state in an offline-first app, never an error.
class ConnectivityService implements NetworkInfo {
  ConnectivityService();

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  Timer? _timer;
  bool _lastKnownStatus = false;

  @override
  bool get lastKnownStatus => _lastKnownStatus;

  @override
  Stream<bool> get onStatusChange => _controller.stream;

  /// Performs a first check and then re-checks on a fixed interval.
  void start() {
    if (_timer != null) return;
    _check();
    _timer = Timer.periodic(
      AppDurations.connectivityCheckInterval,
      (_) => _check(),
    );
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _controller.close();
  }

  @override
  Future<bool> get isConnected async {
    try {
      final result = await InternetAddress.lookup(
        'one.one.one.one',
      ).timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    } catch (_) {
      // Platforms without socket support (for example Flutter web) land here.
      return false;
    }
  }

  Future<void> _check() async {
    final connected = await isConnected;
    if (connected == _lastKnownStatus) return;
    _lastKnownStatus = connected;
    if (!_controller.isClosed) _controller.add(connected);
  }
}
