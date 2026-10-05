import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers/app_providers.dart';
import 'firebase_options.dart';

/// Entry point for ICAS.
///
/// This function stays intentionally short. Nothing here can fail in a way that
/// prevents the app from starting, which is the requirement that shapes the
/// whole file:
///
/// * **SQLite** is not opened here. The database opens lazily on first use, so a
///   platform without a SQLite implementation still reaches the dashboard.
/// * **Firebase** is initialised with the generated platform configuration.
/// * **MQTT** connects through a simulated service that never touches a socket.
/// * Services are started *after* the first frame, so a slow start-up cannot
///   delay the UI appearing.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    // ProviderScope makes every provider in `core/providers/app_providers.dart`
    // available to the whole widget tree.
    const ProviderScope(child: _Bootstrap()),
  );
}

/// Starts the background services once the first frame is on screen.
///
/// The services are created by reading their providers. Each one starts itself
/// in its provider, so simply reading them is enough — and reading them here
/// rather than inside a screen means they keep running while the user moves
/// between tabs.
class _Bootstrap extends ConsumerStatefulWidget {
  const _Bootstrap();

  @override
  ConsumerState<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends ConsumerState<_Bootstrap> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Connectivity polling, so the ONLINE/OFFLINE badge is accurate.
      ref.read(connectivityServiceProvider);

      // The simulated ESP32 feed. Replace with the real broker later.
      ref.read(mqttServiceProvider);

      // Periodic Firebase upload attempts. A no-op until Firebase exists.
      ref.read(syncServiceProvider);

      // Notification plumbing. Currently a safe no-op; see
      // `services/notification_service.dart` for what it will do.
      ref.read(notificationServiceProvider).initialise();
    });
  }

  @override
  Widget build(BuildContext context) => const IcasApp();
}
