import 'package:uuid/uuid.dart';

import '../../core/constants/database_constants.dart';
import '../../core/utils/date_time_helper.dart';
import '../../domain/entities/chat_message.dart';

/// Serialisation layer for [ChatMessage].
class ChatMessageModel extends ChatMessage {
  const ChatMessageModel({
    super.id,
    required super.uuid,
    required super.sender,
    required super.text,
    required super.createdAt,
    super.isPending,
  });

  static final Uuid _uuidGenerator = const Uuid();

  factory ChatMessageModel.fromEntity(ChatMessage message) {
    return ChatMessageModel(
      id: message.id,
      uuid: message.uuid,
      sender: message.sender,
      text: message.text,
      createdAt: message.createdAt,
      isPending: message.isPending,
    );
  }

  factory ChatMessageModel.fromMap(Map<String, Object?> map) {
    return ChatMessageModel(
      id: map[ChatMessageColumn.id] as int?,
      uuid: map[ChatMessageColumn.uuid] as String? ?? '',
      sender: ChatSender.fromStorage(map[ChatMessageColumn.sender] as String?),
      text: map[ChatMessageColumn.text] as String? ?? '',
      createdAt: DateTimeHelper.fromStorage(
        map[ChatMessageColumn.createdAt] as String?,
      ),
    );
  }

  /// Creates a message typed by the farmer.
  factory ChatMessageModel.fromUser(String text) {
    return ChatMessageModel(
      uuid: _uuidGenerator.v4(),
      sender: ChatSender.user,
      text: text,
      createdAt: DateTime.now(),
    );
  }

  /// Creates a reply from the assistant.
  factory ChatMessageModel.fromAssistant(
    String text, {
    bool isPending = false,
  }) {
    return ChatMessageModel(
      uuid: _uuidGenerator.v4(),
      sender: ChatSender.assistant,
      text: text,
      createdAt: DateTime.now(),
      isPending: isPending,
    );
  }

  /// `isPending` is not stored: a half-finished answer has no value after the
  /// app restarts, so it exists only in memory.
  Map<String, Object?> toMap() {
    return {
      ChatMessageColumn.uuid: uuid,
      ChatMessageColumn.sender: sender.name,
      ChatMessageColumn.text: text,
      ChatMessageColumn.createdAt: DateTimeHelper.toStorage(createdAt),
    };
  }
}
