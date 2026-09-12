import 'package:flutter/material.dart';

import '../../core/errors/failures.dart';

/// Shows a failure with an optional retry button.
///
/// Named `AppErrorWidget` because Flutter already defines a class called
/// `ErrorWidget`; reusing that name would shadow the framework's own type.
///
/// [fromError] is the important part: it prints a [Failure]'s friendly
/// [Failure.message] when it recognises one, and a generic sentence otherwise,
/// so a raw exception string is never shown to a farmer.
class AppErrorWidget extends StatelessWidget {
  const AppErrorWidget({super.key, required this.message, this.onRetry});

  /// Builds the widget from whatever an `AsyncValue.error` produced.
  factory AppErrorWidget.fromError(Object error, {VoidCallback? onRetry}) {
    return AppErrorWidget(
      message: error is Failure
          ? error.message
          : 'Something went wrong while loading this screen.',
      onRetry: onRetry,
    );
  }

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 44, color: colorScheme.error),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
