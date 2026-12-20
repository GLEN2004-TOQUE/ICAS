/// Languages ICAS BOT can reply in.
enum BotLanguage {
  english,
  tagalog,
  taglish,
}

/// Detects English, Tagalog/Filipino, or Taglish from a user message.
///
/// Loanwords such as tank, pH, and crayfish are ignored so a mostly Filipino
/// sentence is not treated as Taglish just because it uses those terms.
class BotLanguageDetector {
  const BotLanguageDetector();

  /// Distinctive Tagalog/Filipino words and particles.
  static const Set<String> tagalogMarkers = {
    'po',
    'opo',
    'ho',
    'kumusta',
    'kamusta',
    'maganda',
    'magandang',
    'salamat',
    'paalam',
    'oo',
    'hindi',
    'huwag',
    'wag',
    'ano',
    'anong',
    'ano ba',
    'paano',
    'pano',
    'bakit',
    'saan',
    'kailan',
    'sino',
    'alin',
    'naman',
    'lang',
    'pala',
    'kasi',
    'daw',
    'raw',
    'nga',
    'din',
    'rin',
    'yung',
    'iyong',
    'iyon',
    'iyan',
    'yan',
    'ito',
    'nito',
    'niyan',
    'ako',
    'ikaw',
    'kayo',
    'tayo',
    'sila',
    'kami',
    'namin',
    'ninyo',
    'nila',
    'ko',
    'mo',
    'pwede',
    'pwedeng',
    'puwede',
    'maaari',
    'paki',
    'pakicheck',
    'pakisabi',
    'tulong',
    'tulungan',
    'tumulong',
    'umaga',
    'hapon',
    'gabi',
    'tanghali',
    'sige',
    'wala',
    'walang',
    'meron',
    'mayroon',
    'para',
    'tungkol',
    'tanong',
    'magtanong',
    'ulit',
    'ulitin',
    'pasensya',
    'pasensiya',
    'patawad',
    'ingat',
    'ba',
    'ate',
    'kuya',
    'hoy',
    'oy',
    'teh',
    'pre',
    'tol',
    'musta',
    'ayus',
    'ayos',
    'ganda',
    'salamat po',
    'tangke',
    'tubig',
    'pagkain',
    'pakain',
    'pakainin',
    'malabo',
    'marumi',
    'mainit',
    'malamig',
    'lamig',
    'init',
    'kalagayan',
    'antas',
    'lebel',
    'pangalan',
    'kasalukuyan',
    'ngayon',
    'pwede ba',
    'can mo',
  };

  /// Everyday English function words that signal a mixed (Taglish) sentence.
  static const Set<String> englishFunctionWords = {
    'the',
    'is',
    'are',
    'am',
    'was',
    'were',
    'a',
    'an',
    'my',
    'your',
    'please',
    'can',
    'could',
    'would',
    'how',
    'what',
    'why',
    'when',
    'where',
    'who',
    'hello',
    'hi',
    'hey',
    'thanks',
    'thank',
    'bye',
    'goodbye',
    'help',
    'about',
    'this',
    'that',
    'with',
    'from',
    'have',
    'has',
    'do',
    'does',
    'did',
    'you',
    'we',
    'it',
    'i',
    'me',
    'ok',
    'okay',
    'yes',
    'no',
    'good',
    'morning',
    'afternoon',
    'evening',
    'sorry',
    'repeat',
    'again',
  };

  /// Domain terms that appear in all three languages and should not swing
  /// detection toward English.
  static const Set<String> sharedDomainTerms = {
    'tank',
    'ph',
    'pH',
    'temperature',
    'temp',
    'turbidity',
    'crayfish',
    'molt',
    'molting',
    'feed',
    'feeding',
    'icas',
    'bot',
    'status',
    'sensor',
    'sensors',
    'ntu',
    'level',
    'water',
  };

  BotLanguage detect(String message, {BotLanguage? previous}) {
    final tokens = _tokenize(message);
    if (tokens.isEmpty) return previous ?? BotLanguage.english;

    var tagalogHits = 0;
    var englishHits = 0;

    for (final token in tokens) {
      if (sharedDomainTerms.contains(token)) continue;
      if (tagalogMarkers.contains(token)) tagalogHits++;
      if (englishFunctionWords.contains(token)) englishHits++;
    }

    // Multi-word Tagalog phrases that token matching can miss.
    final lower = message.toLowerCase();
    if (lower.contains('pwede ba') ||
        lower.contains('ano po') ||
        lower.contains('salamat po') ||
        lower.contains('good morning po') ||
        lower.contains('hello po') ||
        lower.contains('hi po')) {
      tagalogHits++;
    }

    if (tagalogHits == 0) {
      return previous != null && _isAmbiguous(tokens)
          ? previous
          : BotLanguage.english;
    }
    if (englishHits == 0) return BotLanguage.tagalog;
    return BotLanguage.taglish;
  }

  /// Short replies like "ok" or "yes" should keep the conversation language.
  bool _isAmbiguous(List<String> tokens) {
    if (tokens.length > 2) return false;
    const ambiguous = {
      'ok',
      'okay',
      'yes',
      'no',
      'sige',
      'oo',
      'thanks',
      'thank',
      'wow',
      'nice',
      'cool',
    };
    return tokens.every(ambiguous.contains);
  }

  List<String> _tokenize(String message) {
    return message
        .toLowerCase()
        .replaceAll(RegExp(r"[’']"), '')
        .split(RegExp(r'[^a-z0-9ñáéíóúü]+'))
        .where((token) => token.isNotEmpty)
        .toList();
  }
}
