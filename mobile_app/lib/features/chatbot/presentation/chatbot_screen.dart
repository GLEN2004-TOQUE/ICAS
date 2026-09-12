import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/error_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import 'chatbot_controller.dart';
import 'widgets/chat_bubble.dart';

/// The ICAS Assistant chat screen.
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
    ref.listen(chatControllerProvider, (_, __) => _scrollToBottom());

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ICAS Assistant'),
            Text(
              'Answers from your tank data',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear conversation',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => ref.read(chatControllerProvider.notifier).clear(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: switch (messagesAsync) {
              AsyncError(:final error) => AppErrorWidget.fromError(
                  error,
                  onRetry: () => ref.invalidate(chatControllerProvider),
                ),
              AsyncLoading() => const LoadingWidget(),
              AsyncData(:final value) => ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: value.length,
                  itemBuilder: (context, index) =>
                      ChatBubble(message: value[index]),
                ),
              _ => const LoadingWidget(),
            },
          ),
          const Divider(height: 1),
          _SuggestionRow(onSelected: _send),
          _MessageInput(controller: _inputController, onSubmit: _send),
        ],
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          for (final suggestion in chatSuggestions)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(suggestion),
                onPressed: () => onSelected(suggestion),
              ),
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
      // `viewInsets` lifts the field above the on-screen keyboard.
      padding: EdgeInsets.fromLTRB(
        12,
        4,
        12,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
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
                hintText: 'Ask about your tank...',
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
