/// Who wrote a chat message.
enum ChatSender {
  user,
  assistant;

  static ChatSender fromStorage(String? value) {
    return ChatSender.values.firstWhere(
      (sender) => sender.name == value,
      orElse: () => ChatSender.assistant,
    );
  }
}

/// One line in the ICAS Assistant conversation.
///
/// [isPending] marks the "thinking" placeholder shown while an answer is being
/// produced. Today that wait is instant and local; later it will be the round
/// trip to the Python rule-based AI over MQTT. Keeping the flag in the entity
/// now means the chat UI will not need changing then.
class ChatMessage {
  const ChatMessage({
    this.id,
    required this.uuid,
    required this.sender,
    required this.text,
    required this.createdAt,
    this.isPending = false,
  });

  final int? id;
  final String uuid;
  final ChatSender sender;
  final String text;
  final DateTime createdAt;
  final bool isPending;

  bool get isFromUser => sender == ChatSender.user;

  ChatMessage copyWith({
    int? id,
    String? uuid,
    ChatSender? sender,
    String? text,
    DateTime? createdAt,
    bool? isPending,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      sender: sender ?? this.sender,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      isPending: isPending ?? this.isPending,
    );
  }

  @override
  bool operator ==(Object other) => other is ChatMessage && other.uuid == uuid;

  @override
  int get hashCode => uuid.hashCode;
}
