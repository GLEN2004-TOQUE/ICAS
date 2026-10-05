// Named dependency arguments are part of this public API, so they cannot use
// the private field names required by initializing formals.
// ignore_for_file: prefer_initializing_formals

import '../../core/constants/app_constants.dart';
import '../../core/errors/exceptions.dart';
import '../../core/errors/failures.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/molting_event.dart';
import '../../domain/entities/sensor_reading.dart';
import '../../domain/repositories/chatbot_repository.dart';
import '../../domain/repositories/sensor_repository.dart';
import '../local/chat_local_data_source.dart';
import '../models/chat_message_model.dart';

/// Implementation of [ChatbotRepository] backed by local rules.
///
/// The important design point is that [ask] takes a question and returns an
/// answer, and nothing outside this class knows how that answer was produced.
/// Today [_LocalRuleEngine] answers it from the newest SQLite reading. When the
/// Python rule-based AI exists, [ask] will instead publish the question to
/// `icas/tank/001/commands` and await the reply on
/// `icas/tank/001/recommendations` — see the note at the end of this file. The
/// chat screen calls the same method either way, so no UI work is needed then.
class ChatbotRepositoryImpl implements ChatbotRepository {
  ChatbotRepositoryImpl({
    required ChatLocalDataSource localDataSource,
    required SensorRepository sensorRepository,
    String? tankId,
    String? tankName,
  }) : _local = localDataSource,
       _sensorRepository = sensorRepository,
       _tankId = tankId ?? TankDefaults.defaultTankId,
       _engine = _LocalRuleEngine(
         tankName: tankName ?? TankDefaults.defaultTankName,
       );

  final ChatLocalDataSource _local;
  final SensorRepository _sensorRepository;
  final String _tankId;
  final _LocalRuleEngine _engine;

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
    // The latest reading is what makes the answers real rather than canned:
    // the assistant quotes whatever is actually in the database right now.
    final reading = await _latestReadingOrNull();
    final answer = _engine.answer(question, reading);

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

/// Turns a question into an answer using keyword matching.
///
/// This mirrors what the Python side will eventually do, deliberately kept
/// simple: find the first rule whose keywords appear in the question, then let
/// that rule build a sentence from the current reading. Adding a topic means
/// adding one entry to [_rules].
class _LocalRuleEngine {
  _LocalRuleEngine({required this.tankName});

  final String tankName;

  /// Ordered most specific first, because the first match wins.
  List<_ChatRule> get _rules => [
    _ChatRule(
      keywords: const ['ph', 'acidity', 'alkaline'],
      build: (reading) => _parameterAnswer(reading, SensorParameter.ph),
    ),
    _ChatRule(
      keywords: const ['temperature', 'temp', 'hot', 'cold', 'warm'],
      build: (reading) =>
          _parameterAnswer(reading, SensorParameter.temperature),
    ),
    _ChatRule(
      keywords: const ['turbidity', 'cloudy', 'clarity', 'murky', 'dirty'],
      build: (reading) => _parameterAnswer(reading, SensorParameter.turbidity),
    ),
    _ChatRule(
      keywords: const ['water level', 'level', 'depth', 'height'],
      build: (reading) => _parameterAnswer(reading, SensorParameter.waterLevel),
    ),
    _ChatRule(
      keywords: const ['molt', 'moult', 'shell', 'shed', 'activity'],
      build: (_) => _moltingAnswer(),
    ),
    _ChatRule(
      keywords: const ['feed', 'feeding', 'food', 'eat'],
      build: (_) => _feedingAnswer(),
    ),
    _ChatRule(
      keywords: const ['help', 'what can you', 'commands'],
      build: (_) => _helpAnswer(),
    ),
    // Broad topics last so "how is my pH" is not caught by "how is".
    _ChatRule(
      keywords: const [
        'tank',
        'how is',
        'status',
        'overall',
        'summary',
        'condition',
        'water quality',
      ],
      build: _tankSummary,
    ),
  ];

  String answer(String question, SensorReading? reading) {
    final normalised = question.toLowerCase().trim();
    if (normalised.isEmpty) {
      return 'Please type a question about your tank.';
    }

    for (final rule in _rules) {
      if (rule.matches(normalised)) return rule.build(reading);
    }
    return _fallbackAnswer();
  }

  /// e.g. `The current pH is 7.2 and its status is NORMAL.`
  String _parameterAnswer(SensorReading? reading, SensorParameter parameter) {
    if (reading == null) return _noDataAnswer();

    final value = reading.formattedValue(parameter);
    final status = reading.statusOf(parameter);

    // Temperature reads more naturally as a full sentence of its own.
    if (parameter == SensorParameter.temperature) {
      final sentence = 'The current water temperature is $value.';
      return status == SensorStatus.normal
          ? sentence
          : '$sentence Its status is ${status.label}. '
                '${_adviceFor(parameter, status)}';
    }

    final sentence =
        'The current ${parameter == SensorParameter.ph ? 'pH' : parameter.shortLabel.toLowerCase()} '
        'is $value and its status is ${status.label}.';

    return status == SensorStatus.normal
        ? sentence
        : '$sentence ${_adviceFor(parameter, status)}';
  }

  /// e.g. `Tank 01 is currently in normal condition. All monitored water
  /// parameters are within their configured ranges.`
  String _tankSummary(SensorReading? reading) {
    if (reading == null) return _noDataAnswer();

    final problems = reading.problemParameters;
    if (problems.isEmpty) {
      return '$tankName is currently in normal condition. All monitored water '
          'parameters are within their configured ranges.';
    }

    final details = problems
        .map(
          (parameter) =>
              '${parameter.shortLabel} ${reading.formattedValue(parameter)} '
              '(${reading.statusOf(parameter).label})',
        )
        .join(', ');

    return '$tankName needs attention. The overall status is '
        '${reading.overallStatus.label} because of: $details. '
        'Open the Alerts tab for the recommended action.';
  }

  String _moltingAnswer() {
    // Hard-coded because no camera exists yet; being explicit about that is
    // more useful to the farmer than inventing a detection.
    return 'The crayfish activity status is '
        '${CrayfishActivity.normalActivity.label}. '
        '${CrayfishActivity.normalActivity.description} '
        'Automatic molting detection by camera is not installed yet, so this '
        'is a simulated observation.';
  }

  String _feedingAnswer() {
    return 'Feed the crayfish once or twice a day and remove any uneaten food '
        'after about two hours. Leftover feed is the most common cause of '
        'rising turbidity and falling water quality.';
  }

  String _helpAnswer() {
    return 'You can ask me things like:\n'
        '\u2022 What is the current pH?\n'
        '\u2022 What is the temperature?\n'
        '\u2022 How is my tank?\n'
        '\u2022 Is the water cloudy?\n'
        '\u2022 Are the crayfish molting?';
  }

  String _noDataAnswer() {
    return 'I do not have any sensor readings for $tankName yet. Once the '
        'sensors start reporting, I can tell you the temperature, pH, '
        'turbidity and water level.';
  }

  String _fallbackAnswer() {
    return 'I am not sure about that yet. I can answer questions about '
        'temperature, pH, turbidity, water level and crayfish activity. '
        'Type "help" to see some examples.';
  }

  /// Short, practical advice for an out-of-range reading.
  String _adviceFor(SensorParameter parameter, SensorStatus status) {
    final urgency = status == SensorStatus.critical
        ? 'This needs attention now.'
        : 'Keep watching it.';

    final action = switch (parameter) {
      SensorParameter.temperature =>
        'Shade the tank and increase aeration if it is too warm, or reduce '
            'cooling if it is too cold.',
      SensorParameter.ph =>
        'Test the water with a manual kit to confirm, then adjust slowly. '
            'Sudden pH changes stress crayfish more than the wrong value does.',
      SensorParameter.turbidity =>
        'Remove uneaten feed and waste, and check that the filter is running.',
      SensorParameter.waterLevel =>
        'Check for leaks and top up with dechlorinated water of a similar '
            'temperature.',
    };

    return '$urgency $action';
  }
}

/// One keyword-to-answer rule.
class _ChatRule {
  const _ChatRule({required this.keywords, required this.build});

  final List<String> keywords;
  final String Function(SensorReading? reading) build;

  bool matches(String normalisedQuestion) =>
      keywords.any(normalisedQuestion.contains);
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
