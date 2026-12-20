// Named dependency arguments are part of this public API, so they cannot use
// the private field names required by initializing formals.
// ignore_for_file: prefer_initializing_formals

import '../../core/constants/app_constants.dart';
import '../../core/errors/exceptions.dart';
import '../../core/errors/failures.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/sensor_reading.dart';
import '../../domain/repositories/chatbot_repository.dart';
import '../../domain/repositories/sensor_repository.dart';
import '../chatbot/icas_bot_engine.dart';
import '../local/chat_local_data_source.dart';
import '../models/chat_message_model.dart';

/// Implementation of [ChatbotRepository] backed by local rules.
///
/// [ask] takes a question and returns an answer, and nothing outside this class
/// knows how that answer was produced. Today [IcasBotEngine] answers from the
/// newest SQLite reading, matching the farmer's language and common chat
/// patterns. When the Python rule-based AI exists, [ask] will instead publish
/// the question to `icas/tank/001/commands` and await the reply on
/// `icas/tank/001/recommendations` — see the note at the end of this file.
class ChatbotRepositoryImpl implements ChatbotRepository {
  ChatbotRepositoryImpl({
    required ChatLocalDataSource localDataSource,
    required SensorRepository sensorRepository,
    String? tankId,
    String? tankName,
    IcasBotEngine? engine,
  }) : _local = localDataSource,
       _sensorRepository = sensorRepository,
       _tankId = tankId ?? TankDefaults.defaultTankId,
       _engine =
           engine ??
           IcasBotEngine(tankName: tankName ?? TankDefaults.defaultTankName);

  final ChatLocalDataSource _local;
  final SensorRepository _sensorRepository;
  final String _tankId;
  final IcasBotEngine _engine;

  @override
  Future<List<ChatMessage>> getHistory() async {
    try {
      return await _local.getMessages();
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<ChatMessage> ask(String question) async {
    final reading = await _latestReadingOrNull();
    final history = await getHistory();
    final answer = _engine.answer(
      question,
      reading,
      alreadyInConversation: history.isNotEmpty,
    );

    return saveMessage(ChatMessageModel.fromAssistant(answer));
  }

  @override
  Future<ChatMessage> saveMessage(ChatMessage message) async {
    try {
      return await _local.insert(ChatMessageModel.fromEntity(message));
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  @override
  Future<void> clearHistory() async {
    try {
      _engine.reset();
      await _local.deleteAll();
    } on CacheException catch (error) {
      throw CacheFailure(error.message);
    }
  }

  /// The assistant should answer "I have no readings yet" rather than fail if
  /// the database is unavailable, so every error becomes null here.
  Future<SensorReading?> _latestReadingOrNull() async {
    try {
      return await _sensorRepository.getLatestReading(_tankId);
    } on Failure {
      return null;
    }
  }
}

/// ---------------------------------------------------------------------------
/// FUTURE WORK: connecting the Python rule-based AI.
///
/// Replace the body of `ask` with:
///
///   1. `_mqtt.publish(MqttTopics.commands(tankNumber), {'question': question})`
///   2. wait for the first message on `MqttTopics.recommendations(tankNumber)`
///      with a timeout of a few seconds
///   3. on timeout, fall back to `_engine.answer(...)` so the assistant still
///      replies when the Python service is down
///
/// Keeping the local engine as the fallback is why it is worth writing well
/// now: it becomes the app's offline brain rather than throwaway scaffolding.
/// ---------------------------------------------------------------------------
