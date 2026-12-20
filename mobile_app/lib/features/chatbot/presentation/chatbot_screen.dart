import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../../../shared/widgets/tank_page_header.dart';
import 'chatbot_controller.dart';
import 'widgets/chat_bubble.dart';

/// The ICAS BOT chat screen.
///
/// Answers currently come from the local rule engine in
/// `ChatbotRepositoryImpl`, which reads the newest reading out of SQLite. The
/// screen only calls `ChatController.send`, so when the Python rule-based AI
/// takes over the answering, nothing in this file changes.
class ChatbotScreen extends ConsumerStatefulWidget {
  const ChatbotScreen({super.key});

  @override
  ConsumerState<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends ConsumerState<ChatbotScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;

    _inputController.clear();
    await ref.read(chatControllerProvider.notifier).send(text);
    _scrollToBottom();
  }

  /// Jumps to the newest message after the list has been rebuilt.
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final messagesAsync = ref.watch(chatControllerProvider);

    // Keep the newest message in view as replies arrive.
    ref.listen(chatControllerProvider, (_, _) => _scrollToBottom());

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            TankPageHeader(
              title: 'ICAS BOT',
              action: PopupMenuButton<String>(
                tooltip: 'Chat actions',
                icon: const Icon(Icons.more_horiz_rounded),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'clear',
                    child: Text('Clear conversation'),
                  ),
                ],
                onSelected: (value) {
                  if (value == 'clear') {
                    ref.read(chatControllerProvider.notifier).clear();
                  }
                },
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: switch (messagesAsync) {
                    AsyncError(:final error) => AppErrorWidget.fromError(
                      error,
                      onRetry: () => ref.invalidate(chatControllerProvider),
                    ),
                    AsyncLoading() => const LoadingWidget(),
                    AsyncData(:final value) => ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      itemCount: value.length,
                      itemBuilder: (context, index) =>
                          ChatBubble(message: value[index]),
                    ),
                  },
                ),
              ),
            ),
            const Divider(height: 1),
            _SuggestionRow(onSelected: _send),
            _MessageInput(controller: _inputController, onSubmit: _send),
          ],
        ),
      ),
    );
  }
}

/// Tappable example questions.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 7,
        runSpacing: 2,
        children: [
          for (final suggestion in chatSuggestions)
            ActionChip(
              visualDensity: VisualDensity.compact,
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              backgroundColor: Theme.of(context).colorScheme.surface,
              shape: const StadiumBorder(),
              label: Text(
                suggestion,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => onSelected(suggestion),
            ),
        ],
      ),
    );
  }
}

/// Text field plus send button.
class _MessageInput extends StatelessWidget {
  const _MessageInput({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.send,
              onSubmitted: onSubmit,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Ask ICAS BOT...',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: () => onSubmit(controller.text),
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
