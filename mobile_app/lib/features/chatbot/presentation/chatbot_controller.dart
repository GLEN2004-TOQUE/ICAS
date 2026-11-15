import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/chat_message_model.dart';
import '../../../domain/entities/chat_message.dart';

/// Holds the ICAS BOT conversation.
///
/// This file is an addition to the requested structure: the chat is the only
/// screen with genuine mutable state (a growing message list plus a "thinking"
/// placeholder), and keeping that out of the widget is what stops
/// `chatbot_screen.dart` from becoming a large mixed-concern file.
///
/// Note that [send] never mentions where the answer comes from. It calls
/// `repository.ask(...)` and waits. Replacing the local rules with the Python
/// AI over MQTT therefore changes nothing in this controller or in the UI.
class ChatController extends AsyncNotifier<List<ChatMessage>> {
  @override
  Future<List<ChatMessage>> build() {
    return ref.read(chatbotRepositoryProvider).getHistory();
  }

  /// Sends [text] and appends the reply.
  ///
  /// The user's message is shown immediately, followed by a placeholder bubble,
  /// so the conversation feels responsive rather than freezing until the answer
  /// is ready. That placeholder is also what will cover the real network delay
  /// once the Python service is answering.
  Future<void> send(String text) async {
    final question = text.trim();
    if (question.isEmpty) return;

    final repository = ref.read(chatbotRepositoryProvider);
    final history = state.value ?? const <ChatMessage>[];

    final userMessage = ChatMessageModel.fromUser(question);
    final placeholder = ChatMessageModel.fromAssistant('', isPending: true);

    state = AsyncData([...history, userMessage, placeholder]);

    try {
      await repository.saveMessage(userMessage);

      // A short pause so the placeholder is actually visible. The local rules
      // answer instantly, which would otherwise look like nothing happened.
      await Future<void>.delayed(const Duration(milliseconds: 350));

      final reply = await repository.ask(question);
      state = AsyncData([...history, userMessage, reply]);
    } on Object catch (error, stackTrace) {
      // Keep the conversation on screen and report the problem as a reply,
      // rather than replacing the whole list with an error state.
      state = AsyncData([
        ...history,
        userMessage,
        ChatMessageModel.fromAssistant(
          'Sorry, something went wrong on my side. Please try again, '
          'or rephrase your question.',
        ),
      ]);
      // Still surface it for debugging without discarding the messages.
      ref.read(chatErrorProvider.notifier).state = (error, stackTrace);
    }
  }

  /// Clears the conversation and restores the greeting.
  Future<void> clear() async {
    await ref.read(chatbotRepositoryProvider).clearHistory();
    state = AsyncData(await ref.read(chatbotRepositoryProvider).getHistory());
  }
}

final chatControllerProvider =
    AsyncNotifierProvider<ChatController, List<ChatMessage>>(
      ChatController.new,
    );

/// Last error thrown while answering, kept for debugging only.
final chatErrorProvider = StateProvider<(Object, StackTrace)?>((ref) => null);

/// Example questions offered as tappable chips.
///
/// These match the questions documented in the thesis, so the demo can be
/// reproduced by tapping rather than typing.
const List<String> chatSuggestions = [
  'How is my tank?',
  'What is the current pH?',
  'What is the temperature?',
  'Is the water cloudy?',
  'Are the crayfish molting?',
];
