import '../entities/chat_message.dart';

/// The ICAS Assistant conversation.
///
/// [ask] hides where the answer comes from. Today it is answered locally by
/// rules inside `ChatbotRepositoryImpl`. Later the same method will publish the
/// question to MQTT and await the Python rule-based AI's reply on
/// `icas/tank/001/recommendations`. The chat UI calls [ask] either way and so
/// does not need to change.
abstract interface class ChatbotRepository {
  /// Previously exchanged messages, oldest first.
  Future<List<ChatMessage>> getHistory();

  /// Stores the user's [question] and returns the assistant's reply.
  Future<ChatMessage> ask(String question);

  /// Saves a message without generating a reply. Used for the greeting.
  Future<ChatMessage> saveMessage(ChatMessage message);

  Future<void> clearHistory();
}
