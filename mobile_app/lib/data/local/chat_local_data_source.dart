import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/database_constants.dart';
import '../../core/database/sqlite_database.dart';
import '../../core/errors/exceptions.dart';
import '../mock/mock_data.dart';
import '../models/chat_message_model.dart';

/// Stores the ICAS Assistant conversation so it survives app restarts.
///
/// Same seed-then-fallback pattern as the other local data sources. The seed
/// here is only the assistant's greeting; the rest of the conversation is
/// created by the user.
class ChatLocalDataSource {
  ChatLocalDataSource();

  Database? _database;
  Future<void>? _ready;
  final List<ChatMessageModel> _fallbackRows = [];

  bool get isUsingFallback => _database == null;

  Future<void> _ensureReady() => _ready ??= _initialise();

  Future<void> _initialise() async {
    try {
      final db = await SqliteDatabase.instance.database;
      _database = db;
      await _seedIfEmpty(db);
    } on Object {
      _database = null;
      if (_fallbackRows.isEmpty) _fallbackRows.add(MockData.chatGreeting());
    }
  }

  Future<void> _seedIfEmpty(Database db) async {
    final existing = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${DbTable.chatMessages}'),
    );
    if (existing != null && existing > 0) return;

    await db.insert(DbTable.chatMessages, MockData.chatGreeting().toMap());
  }

  /// Messages oldest first, which is the order a chat list is built in.
  Future<List<ChatMessageModel>> getMessages({
    int limit = AppLimits.maxChatMessages,
  }) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      return List<ChatMessageModel>.unmodifiable(_fallbackRows);
    }

    try {
      final rows = await db.query(
        DbTable.chatMessages,
        orderBy: '${ChatMessageColumn.createdAt} ASC',
        limit: limit,
      );
      return rows.map(ChatMessageModel.fromMap).toList();
    } on DatabaseException catch (error) {
      throw CacheException('Could not read the conversation: $error');
    }
  }

  Future<ChatMessageModel> insert(ChatMessageModel message) async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      _fallbackRows.add(message);
      return message;
    }

    try {
      final id = await db.insert(
        DbTable.chatMessages,
        message.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      return ChatMessageModel.fromEntity(message.copyWith(id: id));
    } on DatabaseException catch (error) {
      throw CacheException('Could not save the message: $error');
    }
  }

  Future<void> deleteAll() async {
    await _ensureReady();
    final db = _database;

    if (db == null) {
      _fallbackRows.clear();
      _fallbackRows.add(MockData.chatGreeting());
      return;
    }

    await db.delete(DbTable.chatMessages);
    await db.insert(DbTable.chatMessages, MockData.chatGreeting().toMap());
  }
}
