import '../../domain/entities/molting_event.dart';
import '../../domain/entities/sensor_reading.dart';
import 'bot_language.dart';

/// Time-of-day bucket used for greetings.
enum BotTimeOfDay { morning, afternoon, evening }

/// Rule-based brain of ICAS BOT.
///
/// Matches common conversation patterns and tank questions, then replies in
/// the same language the user just used (English, Tagalog, or Taglish).
class IcasBotEngine {
  IcasBotEngine({
    required this.tankName,
    DateTime Function()? clock,
    BotLanguageDetector? languageDetector,
  }) : _clock = clock ?? DateTime.now,
       _languageDetector = languageDetector ?? const BotLanguageDetector();

  final String tankName;
  final DateTime Function() _clock;
  final BotLanguageDetector _languageDetector;

  BotLanguage _preferredLanguage = BotLanguage.english;
  bool _hasGreeted = false;
  String? _lastAnswer;

  /// Call when the farmer starts a fresh conversation.
  void reset() {
    _preferredLanguage = BotLanguage.english;
    _hasGreeted = false;
    _lastAnswer = null;
  }

  /// Seeded chats already contain a welcome message, so do not greet again.
  void noteExistingConversation() {
    _hasGreeted = true;
  }

  /// Opening line stored when the chat history is empty.
  static String openingGreeting([DateTime? now]) {
    final greeting = _timeGreetingText(
      _timeOfDayFor(now ?? DateTime.now()),
      BotLanguage.english,
    );
    return '$greeting Welcome to ICAS BOT. How can I assist you today?';
  }

  String answer(
    String question,
    SensorReading? reading, {
    bool alreadyInConversation = false,
  }) {
    if (alreadyInConversation) _hasGreeted = true;

    final trimmed = question.trim();
    if (trimmed.isEmpty) {
      return _remember(_pick(_emptyReplies));
    }

    final language = _languageDetector.detect(
      trimmed,
      previous: _preferredLanguage,
    );
    _preferredLanguage = language;

    final normalised = _normalise(trimmed);
    final social = _matchSocialIntent(normalised);
    final domain = _matchDomainIntent(normalised);
    final isQuestion = _looksLikeQuestion(normalised, trimmed);

    late final String reply;
    if (social == _SocialIntent.repeat) {
      reply = _repeatAnswer(language);
    } else if (social == _SocialIntent.thanks && !(isQuestion && domain != null)) {
      reply = _pick(_thanksReplies);
    } else if (social == _SocialIntent.goodbye) {
      reply = _pick(_goodbyeReplies);
    } else if (domain != null) {
      reply = _domainAnswer(domain, reading, language, normalised);
    } else if (social == _SocialIntent.identity) {
      reply = _pick(_identityReplies);
    } else if (social == _SocialIntent.help) {
      reply = _helpAnswer(language);
    } else if (social == _SocialIntent.aboutIcas) {
      reply = _pick(_aboutIcasReplies);
    } else if (social == _SocialIntent.howAreYou) {
      reply = _pick(_howAreYouReplies);
    } else if (social == _SocialIntent.greeting) {
      reply = _greetingAnswer(language);
    } else if (social == _SocialIntent.apology) {
      reply = _pick(_apologyReplies);
    } else if (social == _SocialIntent.confirm) {
      reply = _pick(_confirmReplies);
    } else if (social == _SocialIntent.smallTalk) {
      reply = _pick(_smallTalkReplies);
    } else if (social == _SocialIntent.unsupported) {
      reply = _pick(_unsupportedReplies);
    } else {
      reply = _pick(_fallbackReplies);
    }

    return _remember(reply);
  }

  String _remember(String reply) {
    _lastAnswer = reply;
    return reply;
  }

  String _greetingAnswer(BotLanguage language) {
    final time = _timeOfDayFor(_clock());
    final hello = _timeGreetingText(time, language);

    if (_hasGreeted) {
      return _pick(_repeatGreetingReplies);
    }
    _hasGreeted = true;
    return _pick({
      BotLanguage.english:
          '$hello Welcome to ICAS BOT. How can I assist you today?',
      BotLanguage.tagalog:
          '$hello Welcome sa ICAS BOT. Paano kita matutulungan ngayon?',
      BotLanguage.taglish:
          '$hello Welcome sa ICAS BOT. How can I help you today?',
    });
  }

  String _helpAnswer(BotLanguage language) {
    return _pick({
      BotLanguage.english:
          'I am ICAS BOT. You can ask me things like:\n'
          '• What is the current pH?\n'
          '• What is the temperature?\n'
          '• How is my tank?\n'
          '• Is the water cloudy?\n'
          '• Are the crayfish molting?\n'
          '• When should I feed them?',
      BotLanguage.tagalog:
          'Ako si ICAS BOT. Pwede mo akong tanungin ng ganito:\n'
          '• Ano ang current pH?\n'
          '• Ano ang temperatura?\n'
          '• Kamusta ang tangke ko?\n'
          '• Malabo ba ang tubig?\n'
          '• Nagmo-molt ba ang crayfish?\n'
          '• Kailan ko sila dapat pakainin?',
      BotLanguage.taglish:
          'Ako si ICAS BOT. You can ask me things like:\n'
          '• Anong current pH?\n'
          '• Kamusta ang temperature?\n'
          '• How is my tank?\n'
          '• Malabo ba ang water?\n'
          '• Nagmo-molt ba ang crayfish?\n'
          '• Kailan mag-feed?',
    });
  }

  String _repeatAnswer(BotLanguage language) {
    final last = _lastAnswer;
    if (last == null || last.isEmpty) {
      return _pick(_nothingToRepeatReplies);
    }
    final prefix = _pick({
      BotLanguage.english: 'Sure — here it is again:\n\n',
      BotLanguage.tagalog: 'Sige — ito ulit:\n\n',
      BotLanguage.taglish: 'Sige — here it is ulit:\n\n',
    });
    return '$prefix$last';
  }

  String _domainAnswer(
    _DomainIntent domain,
    SensorReading? reading,
    BotLanguage language,
    String normalised,
  ) {
    final confirm = _looksLikeRequest(normalised)
        ? _pick(_requestConfirmations)
        : '';

    final body = switch (domain) {
      _DomainIntent.ph =>
        _parameterAnswer(reading, SensorParameter.ph, language),
      _DomainIntent.temperature =>
        _parameterAnswer(reading, SensorParameter.temperature, language),
      _DomainIntent.turbidity =>
        _parameterAnswer(reading, SensorParameter.turbidity, language),
      _DomainIntent.waterLevel =>
        _parameterAnswer(reading, SensorParameter.waterLevel, language),
      _DomainIntent.molting => _moltingAnswer(language),
      _DomainIntent.feeding => _pick(_feedingReplies),
      _DomainIntent.tankStatus => _tankSummary(reading, language),
    };

    final followUp = switch (domain) {
      _DomainIntent.ph ||
      _DomainIntent.temperature ||
      _DomainIntent.turbidity ||
      _DomainIntent.waterLevel ||
      _DomainIntent.tankStatus => _pick(_followUpReplies),
      _ => '',
    };

    return '$confirm$body${followUp.isEmpty ? '' : ' $followUp'}';
  }

  String _parameterAnswer(
    SensorReading? reading,
    SensorParameter parameter,
    BotLanguage language,
  ) {
    if (reading == null) return _pick(_noDataReplies);

    final value = reading.formattedValue(parameter);
    final status = reading.statusOf(parameter);
    final name = _parameterName(parameter, language);
    final statusLabel = status.label;

    String sentence;
    if (parameter == SensorParameter.temperature) {
      sentence = switch (language) {
        BotLanguage.english => 'The current water temperature is $value.',
        BotLanguage.tagalog =>
          'Ang kasalukuyang temperatura ng tubig ay $value.',
        BotLanguage.taglish => 'Ang current water temperature ay $value.',
      };
    } else {
      sentence = switch (language) {
        BotLanguage.english =>
          'The current $name is $value and its status is $statusLabel.',
        BotLanguage.tagalog =>
          'Ang kasalukuyang $name ay $value at ang status nito ay $statusLabel.',
        BotLanguage.taglish =>
          'Ang current $name ay $value at ang status nito is $statusLabel.',
      };
    }

    if (status == SensorStatus.normal) {
      if (parameter == SensorParameter.temperature) return sentence;
      return sentence;
    }

    final advice = _adviceFor(parameter, status, language);
    if (parameter == SensorParameter.temperature) {
      final extra = switch (language) {
        BotLanguage.english => 'Its status is $statusLabel.',
        BotLanguage.tagalog => 'Ang status nito ay $statusLabel.',
        BotLanguage.taglish => 'Ang status nito is $statusLabel.',
      };
      return '$sentence $extra $advice';
    }
    return '$sentence $advice';
  }

  String _tankSummary(SensorReading? reading, BotLanguage language) {
    if (reading == null) return _pick(_noDataReplies);

    final problems = reading.problemParameters;
    if (problems.isEmpty) {
      return switch (language) {
        BotLanguage.english =>
          '$tankName is currently in normal condition. All monitored water '
              'parameters are within their safe ranges.',
        BotLanguage.tagalog =>
          'Normal ang kalagayan ng $tankName ngayon. Nasa safe range ang lahat '
              'ng sinusubaybayang parameter ng tubig.',
        BotLanguage.taglish =>
          'Normal ang condition ng $tankName ngayon. All monitored water '
              'parameters are within their safe ranges.',
      };
    }

    final details = problems
        .map(
          (parameter) =>
              '${parameter.shortLabel} ${reading.formattedValue(parameter)} '
              '(${reading.statusOf(parameter).label})',
        )
        .join(', ');

    return switch (language) {
      BotLanguage.english =>
        '$tankName needs attention. The overall status is '
            '${reading.overallStatus.label} because of: $details. '
            'Open the Alerts tab for the recommended action.',
      BotLanguage.tagalog =>
        'Kailangan ng atensyon ang $tankName. Ang overall status ay '
            '${reading.overallStatus.label} dahil sa: $details. '
            'Buksan ang Alerts tab para sa rekomendadong aksyon.',
      BotLanguage.taglish =>
        'Kailangan ng attention ang $tankName. Overall status is '
            '${reading.overallStatus.label} because of: $details. '
            'Open the Alerts tab for the recommended action.',
    };
  }

  String _moltingAnswer(BotLanguage language) {
    final activity = CrayfishActivity.normalActivity;
    return switch (language) {
      BotLanguage.english =>
        'The crayfish activity status is ${activity.label}. '
            '${activity.description} '
            'Automatic molting detection by camera is not installed yet, so this '
            'is a simulated observation.',
      BotLanguage.tagalog =>
        'Ang activity status ng crayfish ay ${activity.label}. '
            'Normal silang gumagalaw at kumakain. '
            'Wala pang camera para sa automatic molting detection, kaya simulated '
            'observation pa ito.',
      BotLanguage.taglish =>
        'Ang crayfish activity status ay ${activity.label}. '
            '${activity.description} '
            'Wala pang camera for automatic molting detection, so simulated '
            'observation pa ito.',
    };
  }

  String _adviceFor(
    SensorParameter parameter,
    SensorStatus status,
    BotLanguage language,
  ) {
    final urgency = status == SensorStatus.critical
        ? _pick({
            BotLanguage.english: 'This needs attention now.',
            BotLanguage.tagalog: 'Kailangan ito ng atensyon ngayon.',
            BotLanguage.taglish: 'Kailangan nito ng attention now.',
          })
        : _pick({
            BotLanguage.english: 'Keep watching it.',
            BotLanguage.tagalog: 'Panatilihin mong bantayan ito.',
            BotLanguage.taglish: 'Keep watching ito.',
          });

    final action = switch ((parameter, language)) {
      (SensorParameter.temperature, BotLanguage.english) =>
        'Shade the tank and increase aeration if it is too warm, or reduce '
            'cooling if it is too cold.',
      (SensorParameter.temperature, BotLanguage.tagalog) =>
        'Lagyan ng lilim ang tangke at dagdagan ang aeration kung masyadong '
            'mainit, o bawasan ang pagpapalamig kung masyadong malamig.',
      (SensorParameter.temperature, BotLanguage.taglish) =>
        'Lagyan ng shade ang tank at dagdagan ang aeration if it is too warm, '
            'or reduce cooling if it is too cold.',
      (SensorParameter.ph, BotLanguage.english) =>
        'Test the water with a manual kit to confirm, then adjust slowly. '
            'Sudden pH changes stress crayfish more than the wrong value does.',
      (SensorParameter.ph, BotLanguage.tagalog) =>
        'Kumpirmahin muna gamit ang manual test kit, tapos baguhin nang dahan-dahan. '
            'Mas nakaka-stress sa crayfish ang biglaang pagbabago ng pH kaysa mismong maling value.',
      (SensorParameter.ph, BotLanguage.taglish) =>
        'I-test muna with a manual kit, then adjust slowly. Sudden pH changes '
            'mas nakaka-stress sa crayfish kaysa sa slightly wrong value.',
      (SensorParameter.turbidity, BotLanguage.english) =>
        'Remove uneaten feed and waste, and check that the filter is running.',
      (SensorParameter.turbidity, BotLanguage.tagalog) =>
        'Alisin ang natirang pagkain at dumi, at tiyaking gumagana ang filter.',
      (SensorParameter.turbidity, BotLanguage.taglish) =>
        'Alisin ang uneaten feed at waste, and check na gumagana ang filter.',
      (SensorParameter.waterLevel, BotLanguage.english) =>
        'Check for leaks and top up with dechlorinated water of a similar '
            'temperature.',
      (SensorParameter.waterLevel, BotLanguage.tagalog) =>
        'Tingnan kung may sira o tagas, tapos dagdagan ng dechlorinated na tubig '
            'na malapit ang temperatura.',
      (SensorParameter.waterLevel, BotLanguage.taglish) =>
        'Check for leaks and mag-top up ng dechlorinated water na similar ang '
            'temperature.',
    };

    return '$urgency $action';
  }

  String _parameterName(SensorParameter parameter, BotLanguage language) {
    return switch ((parameter, language)) {
      (SensorParameter.ph, _) => 'pH',
      (SensorParameter.temperature, BotLanguage.tagalog) => 'temperatura',
      (SensorParameter.temperature, _) => 'temperature',
      (SensorParameter.turbidity, BotLanguage.tagalog) => 'turbidity (kalabuan)',
      (SensorParameter.turbidity, _) => 'turbidity',
      (SensorParameter.waterLevel, BotLanguage.tagalog) => 'antas ng tubig',
      (SensorParameter.waterLevel, BotLanguage.taglish) => 'water level',
      (SensorParameter.waterLevel, BotLanguage.english) => 'water level',
    };
  }

  String _pick(Map<BotLanguage, String> replies) =>
      replies[_preferredLanguage] ?? replies[BotLanguage.english]!;

  _SocialIntent? _matchSocialIntent(String text) {
    if (_hasAny(text, _identityPhrases)) return _SocialIntent.identity;
    if (_hasAny(text, _helpPhrases)) return _SocialIntent.help;
    if (_hasAny(text, _aboutIcasPhrases)) return _SocialIntent.aboutIcas;
    if (_hasAny(text, _repeatPhrases)) return _SocialIntent.repeat;
    if (_hasAny(text, _thanksPhrases)) return _SocialIntent.thanks;
    if (_hasAny(text, _goodbyePhrases)) return _SocialIntent.goodbye;
    if (_hasAny(text, _howAreYouPhrases)) return _SocialIntent.howAreYou;
    if (_isGreeting(text)) return _SocialIntent.greeting;
    if (_hasAny(text, _apologyPhrases)) return _SocialIntent.apology;
    if (_isConfirm(text)) return _SocialIntent.confirm;
    if (_hasAny(text, _smallTalkPhrases)) return _SocialIntent.smallTalk;
    if (_hasAny(text, _unsupportedPhrases)) return _SocialIntent.unsupported;
    return null;
  }

  _DomainIntent? _matchDomainIntent(String text) {
    if (_hasAny(text, const ['ph', 'acidity', 'alkaline', 'asido', 'alkalina', 'kaasiman'])) {
      return _DomainIntent.ph;
    }
    if (_hasAny(text, const [
      'temperature',
      'temp',
      'hot',
      'cold',
      'warm',
      'temperatura',
      'mainit',
      'malamig',
      'init',
      'lamig',
    ])) {
      return _DomainIntent.temperature;
    }
    if (_hasAny(text, const [
      'turbidity',
      'cloudy',
      'clarity',
      'murky',
      'dirty',
      'malabo',
      'marumi',
      'kalinawan',
      'maulap',
    ])) {
      return _DomainIntent.turbidity;
    }
    if (_hasAny(text, const [
      'water level',
      'waterlevel',
      'depth',
      'height',
      'antas ng tubig',
      'lebel ng tubig',
      'level ng tubig',
    ]) ||
        (_hasPhrase(text, 'level') && _hasAny(text, const ['water', 'tubig', 'tank', 'tangke']))) {
      return _DomainIntent.waterLevel;
    }
    if (_hasAny(text, const [
      'molt',
      'moult',
      'molting',
      'moulting',
      'shell',
      'shed',
      'shedding',
      'activity',
      'balat',
    ])) {
      return _DomainIntent.molting;
    }
    if (_hasAny(text, const [
      'feed',
      'feeding',
      'food',
      'eat',
      'pagkain',
      'pakain',
      'pakainin',
      'kain',
    ])) {
      return _DomainIntent.feeding;
    }
    if (_hasAny(text, const [
          'tank',
          'tangke',
          'status',
          'overall',
          'summary',
          'condition',
          'water quality',
          'kalagayan',
          'kamusta ang',
          'kumusta ang',
        ]) ||
        (text.contains('how is') &&
            _hasAny(text, const ['tank', 'tangke', 'water', 'tubig']))) {
      return _DomainIntent.tankStatus;
    }
    return null;
  }

  bool _isGreeting(String text) {
    if (_hasAny(text, const [
      'good morning',
      'good afternoon',
      'good evening',
      'magandang umaga',
      'magandang hapon',
      'magandang gabi',
      'magandang tanghali',
      'hello po',
      'hi po',
      'hey po',
    ])) {
      return true;
    }
    // Short greetings must be the whole message, or only a brief hello.
    final tokens = text
        .split(RegExp(r'[^a-z0-9ñ]+'))
        .where((token) => token.isNotEmpty)
        .toList();
    const greetings = {
      'hi',
      'hello',
      'hey',
      'yo',
      'sup',
      'hola',
      'kumusta',
      'kamusta',
      'musta',
    };
    if (tokens.isEmpty) return false;
    if (tokens.length <= 4 && tokens.any(greetings.contains)) {
      const extras = {
        'po',
        'icas',
        'bot',
        'there',
        'icasbot',
        'good',
        'day',
        'musta',
      };
      return tokens.every(
        (token) => greetings.contains(token) || extras.contains(token),
      );
    }
    return false;
  }

  bool _isConfirm(String text) {
    const confirms = {
      'ok',
      'okay',
      'okey',
      'yes',
      'yeah',
      'yep',
      'sure',
      'alright',
      'got it',
      'understood',
      'sige',
      'oo',
      'oo nga',
      'sige po',
      'okay po',
      'noted',
      'copy',
    };
    return confirms.contains(text) ||
        _hasAny(text, const ['got it', 'understood', 'noted', 'sige po']);
  }

  bool _looksLikeQuestion(String normalised, String original) {
    if (original.contains('?')) return true;
    return _hasAny(normalised, const [
      'what',
      'whats',
      'how',
      'why',
      'when',
      'where',
      'who',
      'ano',
      'anong',
      'paano',
      'pano',
      'bakit',
      'saan',
      'kailan',
      'sino',
      'can you',
      'could you',
      'pwede',
      'pwedeng',
    ]);
  }

  bool _looksLikeRequest(String text) {
    return _hasAny(text, const [
      'please',
      'can you',
      'could you',
      'check',
      'paki',
      'pakicheck',
      'paki-check',
      'pwede',
      'tingnan',
      'i-check',
      'icheck',
    ]);
  }

  bool _hasAny(String text, List<String> phrases) =>
      phrases.any((phrase) => _hasPhrase(text, phrase));

  bool _hasPhrase(String text, String phrase) {
    final needle = phrase.toLowerCase();
    if (needle.contains(' ')) return text.contains(needle);
    return RegExp(
      '(^|[^a-z0-9ñ])${RegExp.escape(needle)}(\$|[^a-z0-9ñ])',
    ).hasMatch(text);
  }

  String _normalise(String question) =>
      question.toLowerCase().replaceAll(RegExp(r"[’']"), '').trim();

  static BotTimeOfDay _timeOfDayFor(DateTime now) {
    final hour = now.hour;
    if (hour >= 5 && hour < 12) return BotTimeOfDay.morning;
    if (hour >= 12 && hour < 18) return BotTimeOfDay.afternoon;
    return BotTimeOfDay.evening;
  }

  static String _timeGreetingText(BotTimeOfDay time, BotLanguage language) {
    return switch ((time, language)) {
      (BotTimeOfDay.morning, BotLanguage.english) => 'Good morning!',
      (BotTimeOfDay.afternoon, BotLanguage.english) => 'Good afternoon!',
      (BotTimeOfDay.evening, BotLanguage.english) => 'Good evening!',
      (BotTimeOfDay.morning, BotLanguage.tagalog) => 'Magandang umaga!',
      (BotTimeOfDay.afternoon, BotLanguage.tagalog) => 'Magandang hapon!',
      (BotTimeOfDay.evening, BotLanguage.tagalog) => 'Magandang gabi!',
      (BotTimeOfDay.morning, BotLanguage.taglish) => 'Good morning!',
      (BotTimeOfDay.afternoon, BotLanguage.taglish) => 'Good afternoon!',
      (BotTimeOfDay.evening, BotLanguage.taglish) => 'Good evening!',
    };
  }
}

enum _SocialIntent {
  identity,
  help,
  aboutIcas,
  repeat,
  thanks,
  goodbye,
  howAreYou,
  greeting,
  apology,
  confirm,
  smallTalk,
  unsupported,
}

enum _DomainIntent {
  ph,
  temperature,
  turbidity,
  waterLevel,
  molting,
  feeding,
  tankStatus,
}

const _identityPhrases = [
  'who are you',
  'what are you',
  'your name',
  'whats your name',
  "what's your name",
  'who is this',
  'introduce yourself',
  'are you icas',
  'sino ka',
  'ano ka',
  'anong pangalan',
  'ano ang pangalan',
  'pangalan mo',
  'sino kayo',
  'anong bot',
  'who is icas bot',
  'what is your name',
];

const _helpPhrases = [
  'help',
  'what can you',
  'what do you do',
  'commands',
  'how can you help',
  'ano ang magagawa',
  'anong magagawa',
  'paano ka gagamitin',
  'tulong',
  'assist',
  'assistance',
  'what can i ask',
  'ano pwede',
  'anong pwede',
];

const _aboutIcasPhrases = [
  'what is icas',
  'whats icas',
  "what's icas",
  'icas stand',
  'about icas',
  'intelligent crayfish',
  'ano ang icas',
  'anong icas',
  'ano ba ang icas',
  'what does icas',
  'this app',
  'this system',
  'how does icas',
  'how does this work',
  'ano itong app',
  'sensors do you',
  'what sensors',
];

const _repeatPhrases = [
  'repeat',
  'say that again',
  'say it again',
  'one more time',
  'ulit',
  'ulitin',
  'ano ulit',
  'pakiulit',
  'again please',
];

const _thanksPhrases = [
  'thank you',
  'thanks',
  'thank u',
  'ty',
  'salamat',
  'maraming salamat',
  'thankyou',
];

const _goodbyePhrases = [
  'bye',
  'goodbye',
  'good bye',
  'see you',
  'see ya',
  'paalam',
  'ingat',
  'see you later',
  'talk later',
];

const _howAreYouPhrases = [
  'how are you',
  'how r you',
  'how r u',
  'how are u',
  'hows it going',
  "how's it going",
  'kamusta ka',
  'kumusta ka',
  'musta ka',
  'kamusta po',
  'kumusta po',
];

const _apologyPhrases = [
  'sorry',
  'my bad',
  'oops',
  'pasensya',
  'pasensiya',
  'patawad',
  'sorry po',
];

const _smallTalkPhrases = [
  'nice',
  'cool',
  'awesome',
  'great',
  'wow',
  'galing',
  'angas',
  'good job',
  'well done',
  'love you',
  'i like you',
];

const _unsupportedPhrases = [
  'weather',
  'joke',
  'tell me a joke',
  'love advice',
  'recipe',
  'homework',
  'stock price',
  'bitcoin',
  'football',
  'basketball',
  'president',
  'politics',
];

const _emptyReplies = {
  BotLanguage.english: 'Please type a question about your tank.',
  BotLanguage.tagalog: 'Mag-type po ng tanong tungkol sa tangke ninyo.',
  BotLanguage.taglish: 'Please mag-type ng question about your tank.',
};

const _identityReplies = {
  BotLanguage.english:
      'I am ICAS BOT, the Intelligent Crayfish Assistant System chatbot. '
      'I am here to help you monitor your crayfish tank in a simple, friendly way.',
  BotLanguage.tagalog:
      'Ako si ICAS BOT, ang chatbot ng Intelligent Crayfish Assistant System. '
      'Nandito ako para tulungan kang bantayan ang tangke ng crayfish.',
  BotLanguage.taglish:
      'Ako si ICAS BOT, the Intelligent Crayfish Assistant System chatbot. '
      'Nandito ako to help you monitor your crayfish tank.',
};

const _aboutIcasReplies = {
  BotLanguage.english:
      'ICAS stands for Intelligent Crayfish Assistant System. '
      'It watches water temperature, pH, turbidity, and water level, and I can '
      'explain those readings in plain language. You can also ask about feeding '
      'and crayfish activity.',
  BotLanguage.tagalog:
      'Ang ICAS ay Intelligent Crayfish Assistant System. '
      'Sinusubaybayan nito ang temperatura, pH, turbidity, at antas ng tubig. '
      'Pwede mo rin akong tanungin tungkol sa pagpapakain at activity ng crayfish.',
  BotLanguage.taglish:
      'ICAS stands for Intelligent Crayfish Assistant System. '
      'It watches temperature, pH, turbidity, at water level, and I can explain '
      'those readings in simple words. Pwede mo rin akong tanungin about feeding '
      'and crayfish activity.',
};

const _thanksReplies = {
  BotLanguage.english:
      'You are welcome. If anything else about the tank is on your mind, just ask.',
  BotLanguage.tagalog:
      'Walang anuman. Kung may iba ka pang gusto itanong tungkol sa tangke, sabihin mo lang.',
  BotLanguage.taglish:
      'Walang anuman! If may iba ka pang question about the tank, just tell me.',
};

const _goodbyeReplies = {
  BotLanguage.english:
      'Take care. I will be here when you need help with the tank again.',
  BotLanguage.tagalog:
      'Ingat. Nandito lang ako kung kailangan mo ulit ng tulong sa tangke.',
  BotLanguage.taglish:
      'Ingat! Nandito lang ako when you need help with the tank ulit.',
};

const _howAreYouReplies = {
  BotLanguage.english:
      'I am doing well, thank you for asking. How can I help with your tank today?',
  BotLanguage.tagalog:
      'Ayos naman ako, salamat sa pagtatanong. May gusto ka bang i-check sa tangke?',
  BotLanguage.taglish:
      'Ayos naman ako, thanks for asking! May gusto ka bang i-check sa tank today?',
};

const _repeatGreetingReplies = {
  BotLanguage.english: 'Hi again! What would you like to know about your tank?',
  BotLanguage.tagalog:
      'Hi ulit! Ano ang gusto mong malaman tungkol sa tangke?',
  BotLanguage.taglish: 'Hi ulit! What would you like to know about your tank?',
};

const _apologyReplies = {
  BotLanguage.english:
      'No worries at all. Whenever you are ready, tell me what you would like to check.',
  BotLanguage.tagalog:
      'Ayos lang iyon. Sabihin mo lang kung ano ang gusto mong i-check.',
  BotLanguage.taglish:
      'Ayos lang yan. Whenever you are ready, tell me what you want to check.',
};

const _confirmReplies = {
  BotLanguage.english:
      'Got it. Would you like me to check a water reading, feeding, or crayfish activity?',
  BotLanguage.tagalog:
      'Sige, naintindihan ko. Gusto mo bang i-check ang reading ng tubig, pagpapakain, o activity ng crayfish?',
  BotLanguage.taglish:
      'Got it. Gusto mo bang i-check ang water reading, feeding, or crayfish activity?',
};

const _smallTalkReplies = {
  BotLanguage.english:
      'Glad to hear that. I am here if you want to look at the tank together.',
  BotLanguage.tagalog:
      'Salamat. Nandito lang ako kung gusto mong tingnan ang tangke.',
  BotLanguage.taglish:
      'Glad to hear that. Nandito lang ako if you want to check the tank.',
};

const _unsupportedReplies = {
  BotLanguage.english:
      'I am ICAS BOT, so I stay focused on crayfish and water quality. '
      'Ask me about temperature, pH, turbidity, water level, feeding, or activity.',
  BotLanguage.tagalog:
      'Ako si ICAS BOT, kaya nakatutok ako sa crayfish at water quality. '
      'Tanungin mo ako tungkol sa temperatura, pH, turbidity, antas ng tubig, pagkain, o activity.',
  BotLanguage.taglish:
      'Ako si ICAS BOT, so focused ako sa crayfish and water quality. '
      'Ask me about temperature, pH, turbidity, water level, feeding, or activity.',
};

const _fallbackReplies = {
  BotLanguage.english:
      'I am not sure I understood that. Could you rephrase it? '
      'I can help with temperature, pH, turbidity, water level, and crayfish activity.',
  BotLanguage.tagalog:
      'Pasensya na, hindi ko masyadong naintindihan. Pwede mo bang ulitin o i-rephrase ang tanong? '
      'Matutulungan kita sa temperatura, pH, turbidity, antas ng tubig, at activity ng crayfish.',
  BotLanguage.taglish:
      'Pasensya, hindi ko sure if naintindihan ko. Pwede mo bang i-rephrase? '
      'I can help with temperature, pH, turbidity, water level, and crayfish activity.',
};

const _nothingToRepeatReplies = {
  BotLanguage.english:
      'We have not talked about a tank reading yet. Ask me about pH, temperature, or how the tank is doing.',
  BotLanguage.tagalog:
      'Wala pa tayong reading na napag-usapan. Tanungin mo ako tungkol sa pH, temperatura, o kalagayan ng tangke.',
  BotLanguage.taglish:
      'Wala pa tayong reading na na-cover. Ask me about pH, temperature, or how the tank is doing.',
};

const _noDataReplies = {
  BotLanguage.english:
      'I do not have any sensor readings for this tank yet. Once the sensors start reporting, I can tell you the temperature, pH, turbidity, and water level.',
  BotLanguage.tagalog:
      'Wala pa akong sensor readings para sa tangke na ito. Kapag nagsimula nang mag-report ang sensors, masasabi ko na ang temperatura, pH, turbidity, at antas ng tubig.',
  BotLanguage.taglish:
      'Wala pa akong sensor readings for this tank. Once mag-report na ang sensors, I can tell you the temperature, pH, turbidity, and water level.',
};

const _feedingReplies = {
  BotLanguage.english:
      'Feed the crayfish once or twice a day and remove any uneaten food after about two hours. Leftover feed is a common cause of cloudy water and falling water quality.',
  BotLanguage.tagalog:
      'Pakainin ang crayfish minsan o dalawang beses sa isang araw, at alisin ang natirang pagkain pagkalipas ng mga dalawang oras. Ang leftover feed ang madalas na dahilan kung bakit lumalabo ang tubig.',
  BotLanguage.taglish:
      'Feed the crayfish once or twice a day, then alisin ang uneaten food after about two hours. Leftover feed is a common cause kung bakit lumalabo ang water.',
};

const _followUpReplies = {
  BotLanguage.english: 'Would you like me to check another parameter?',
  BotLanguage.tagalog: 'Gusto mo bang i-check ang ibang parameter?',
  BotLanguage.taglish: 'Gusto mo bang i-check ang another parameter?',
};

const _requestConfirmations = {
  BotLanguage.english: 'Sure — here is what I see. ',
  BotLanguage.tagalog: 'Sige — ito ang nakikita ko. ',
  BotLanguage.taglish: 'Sige — here is what I see. ',
};
