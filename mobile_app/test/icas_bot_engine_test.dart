import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/data/chatbot/bot_language.dart';
import 'package:mobile_app/data/chatbot/icas_bot_engine.dart';
import 'package:mobile_app/domain/entities/sensor_reading.dart';

void main() {
  late IcasBotEngine engine;

  SensorReading reading() => SensorReading(
    uuid: 'test',
    tankId: 'tank_001',
    temperature: 26.0,
    ph: 7.2,
    turbidity: 10.0,
    waterLevel: 40,
    recordedAt: DateTime(2026, 11, 9, 9),
  );

  IcasBotEngine build({DateTime? now}) {
    return IcasBotEngine(
      tankName: 'Tank 01',
      clock: () => now ?? DateTime(2026, 11, 9, 9),
    );
  }

  setUp(() {
    engine = build();
  });

  group('language matching', () {
    test('replies in English when the user writes English', () {
      final reply = engine.answer('Who are you?', reading());
      expect(reply, contains('I am ICAS BOT'));
      expect(reply, contains('Intelligent Crayfish Assistant System'));
    });

    test('replies in Tagalog when the user writes Tagalog', () {
      final reply = engine.answer('Sino ka?', reading());
      expect(reply, contains('Ako si ICAS BOT'));
      expect(reply, contains('chatbot ng Intelligent Crayfish Assistant System'));
    });

    test('replies in Taglish when the user mixes languages', () {
      final reply = engine.answer('Hi po, sino ka?', reading());
      expect(reply, contains('Ako si ICAS BOT'));
      expect(reply, contains('help you monitor'));
    });

    test('keeps the conversation language for a short follow-up', () {
      engine.answer('Salamat po', reading());
      final reply = engine.answer('ok', reading());
      expect(reply, contains('naintindihan'));
    });
  });

  group('greetings', () {
    test('uses Good morning in the morning', () {
      engine = build(now: DateTime(2026, 11, 9, 8));
      final reply = engine.answer('Hello', null);
      expect(reply, startsWith('Good morning!'));
      expect(reply, contains('Welcome to ICAS BOT'));
    });

    test('uses Good afternoon in the afternoon', () {
      engine = build(now: DateTime(2026, 11, 9, 14));
      final reply = engine.answer('Hi', null);
      expect(reply, startsWith('Good afternoon!'));
    });

    test('uses Good evening in the evening', () {
      engine = build(now: DateTime(2026, 11, 9, 20));
      final reply = engine.answer('Hey', null);
      expect(reply, startsWith('Good evening!'));
    });

    test('does not repeat the full welcome during an ongoing chat', () {
      engine.answer('Hello', null);
      final reply = engine.answer('Hi', null);
      expect(reply, contains('Hi again'));
      expect(reply, isNot(contains('Welcome to ICAS BOT')));
    });

    test('Tagalog greetings use Magandang umaga', () {
      engine = build(now: DateTime(2026, 11, 9, 7));
      final reply = engine.answer('Kumusta', null);
      expect(reply, startsWith('Magandang umaga!'));
      expect(reply, contains('ICAS BOT'));
    });
  });

  group('conversation patterns', () {
    test('explains what it can do', () {
      final reply = engine.answer('What can you do?', null);
      expect(reply, contains('current pH'));
      expect(reply, contains('ICAS BOT'));
    });

    test('answers thank-you messages', () {
      final reply = engine.answer('Thank you', null);
      expect(reply.toLowerCase(), contains('welcome'));
    });

    test('says goodbye', () {
      final reply = engine.answer('Bye', null);
      expect(reply, contains('Take care'));
    });

    test('asks the user to rephrase unknown questions', () {
      final reply = engine.answer('asdfgh qwerty', null);
      expect(reply, contains('rephrase'));
    });

    test('stays on topic for unrelated questions', () {
      final reply = engine.answer('Tell me a joke', null);
      expect(reply, contains('crayfish'));
    });

    test('repeats the last answer', () {
      engine.answer('Who are you?', null);
      final reply = engine.answer('Please say that again', null);
      expect(reply, contains('I am ICAS BOT'));
    });

    test('explains what ICAS is', () {
      final reply = engine.answer('What is ICAS?', null);
      expect(reply, contains('Intelligent Crayfish Assistant System'));
    });
  });

  group('tank questions', () {
    test('does not treat help as a pH question', () {
      final reply = engine.answer('help', reading());
      expect(reply, isNot(contains('The current pH is')));
      expect(reply, contains('I am ICAS BOT'));
      expect(reply, contains('You can ask me'));
    });

    test('answers a pH question from live readings', () {
      final reply = engine.answer('What is the current pH?', reading());
      expect(reply, contains('7.2'));
      expect(reply, contains('NORMAL'));
    });

    test('answers a Tagalog tank question in Tagalog', () {
      final reply = engine.answer('Kamusta ang tangke ko?', reading());
      expect(reply, contains('Normal ang kalagayan'));
      expect(reply, contains('Tank 01'));
    });

    test('confirms a check request before answering', () {
      final reply = engine.answer('Please check the temperature', reading());
      expect(reply, startsWith('Sure'));
      expect(reply, contains('26.0'));
    });
  });

  group('language detector', () {
    const detector = BotLanguageDetector();

    test('detects English, Tagalog, and Taglish', () {
      expect(detector.detect('How is my tank?'), BotLanguage.english);
      expect(detector.detect('Kamusta ang tangke ko?'), BotLanguage.tagalog);
      expect(detector.detect('Can you check yung pH naman?'), BotLanguage.taglish);
    });
  });

  test('opening greeting is time-aware', () {
    expect(
      IcasBotEngine.openingGreeting(DateTime(2026, 11, 9, 9)),
      startsWith('Good morning! Welcome to ICAS BOT'),
    );
    expect(
      IcasBotEngine.openingGreeting(DateTime(2026, 11, 9, 15)),
      startsWith('Good afternoon! Welcome to ICAS BOT'),
    );
  });
}
