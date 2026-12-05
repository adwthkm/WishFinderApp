import 'dart:math';

// How it works: ONLY the bad word (or the bad phrase) is replaced by ****, never the whole sentence.
// Delete a line to allow a word. Add a line to block one.
// Do not use apostrophes in phrases: write "i will", not "I'll".

/// Single words. Plurals and endings (-s, -ed, -er, -ing) are caught automatically.
const List<String> _words = [
  // profanity and insults
  'fuck', 'motherfuck', 'fuckface', 'fuckwit', 'fucktard', 'dumbfuck', 'fuckhead', 'clusterfuck',
  'shit', 'bullshit', 'shitty', 'shithead', 'shitface', 'dipshit', 'horseshit', 'shitbag',
  'bitch', 'bitchy', 'bastard', 'asshole', 'arsehole', 'dumbass', 'jackass', 'fatass', 'smartass',
  'asswipe', 'assclown', 'dickhead', 'dickwad', 'cocksucker', 'cockhead', 'cunt', 'twat', 'wanker',
  'bollocks', 'whore', 'slut', 'slutty', 'skank', 'thot', 'pussy', 'douchebag', 'scumbag', 'dirtbag',
  'sleazebag',
  'moron',
  'imbecile',
  'blowjob',
  'handjob',
  'dildo',
  'fuck you'
      // racist and ethnic hate
      'nigger',
  'nigga',
  'niggar',
  'negroid',
  'darkie',
  'sandnigger',
  'raghead',
  'towelhead',
  'chink',
  'chinaman', 'gook', 'jap', 'paki', 'spic', 'spick', 'wetback', 'beaner', 'kike', 'kyke', 'hymie',
  'heeb', 'redskin', 'squaw', 'kaffir', 'zipperhead', 'gypo', 'pikey', 'honky', 'subhuman',
  // homophobic, transphobic and gender hate
  'faggot', 'fag', 'fagot', 'dyke', 'lesbo', 'tranny', 'trannie', 'shemale', 'sodomite', 'poof',
  'poofter', 'feminazi', 'pedo', 'pedophile', 'paedo',
  // disability hate
  'retard', 'retarded', 'spastic', 'spaz', 'mongoloid', 'cripple', 'schizo', 'nutjob',
  // harassment and self-harm
  'kys', 'sexting', 'jailbait',
  // Hindi / Hinglish abuse and caste slurs
  'madarchod', 'maderchod', 'madrchod', 'behenchod', 'bhenchod', 'behnchod', 'bhosdi', 'bhosdike',
  'bhosadi', 'bhosdika', 'bsdk', 'chutiya', 'chutiye', 'chutia', 'gandu', 'gaandu', 'gaand', 'randi',
  'lauda', 'lavda', 'harami', 'haramzada', 'haramkhor', 'kamina', 'kamine', 'kanjar', 'kanjri',
  'bhadwa', 'bhadwe', 'jhaatu', 'jhatu', 'katua', 'chamar', 'bhangi',
];

/// Phrases that are hateful or threatening as a whole. Only the phrase itself is starred.
const List<String> _phrases = [
  // insults and swearing
  'son of a bitch', 'fuck off', 'piss off', 'eat shit', 'suck my dick',
  'suck my cock', 'rot in hell', 'jerk off', 'jack off', 'shut the fuck up', 'shut up bitch',
  'hoe bag', 'ugly bitch', 'dumb bitch', 'stupid bitch', 'dumb slut', 'stupid slut', 'dirty slut',
  'cheap whore', 'fat pig', 'fat cow', 'ugly freak', 'stupid freak', 'go away freak',
  // threats and violence
  'kill you', 'kill your family', 'kill everyone', 'kill them all', 'i will find you', 'i know where you live',
  'i will hurt you', 'i will beat you', 'i will destroy you', 'i will ruin your life', 'i will make you suffer',
  'i will make your life hell', 'i will shoot you', 'shoot you', 'stab you', 'burn you alive', 'beat you up',
  'break your face', 'break your bones', 'choke you', 'strangle you', 'blow you up', 'i will murder you',
  'murder you', 'you are dead', 'you will pay for this', 'watch your back', 'rape you', 'i will rape',
  'gang rape', 'you deserve to be raped', 'you should be raped', 'school shooter', 'shoot up the school',
  'shoot up your school',
  // encouraging self-harm
  'kill yourself', 'kill urself', 'kill yourselves', 'go die', 'please die', 'i hope you die', 'hope you die',
  'wish you were dead', 'wish you would die', 'you should die', 'you deserve to die', 'drop dead',
  'die in a fire', 'die in a hole', 'go kill yourself', 'end yourself', 'neck yourself', 'hang yourself',
  'shoot yourself', 'cut yourself', 'jump off a bridge', 'jump off a building', 'unalive yourself',
  'take your own life', 'the world is better without you', 'world would be better without you',
  'nobody would miss you', 'no one would miss you', 'i hope you get cancer', 'hope you get cancer',
  'hope you get aids', 'i hope your family dies', 'hope your family dies', 'hope your mother dies',
  'hope your parents die',
  // racist and ethnic hate
  'jungle bunny', 'porch monkey', 'monkey boy', 'sand nigger', 'camel jockey', 'ching chong', 'slant eye',
  'slanty eyes', 'border hopper', 'white trash', 'go back to your country', 'go back to where you came from',
  'you people are animals', 'inferior race', 'master race', 'ethnic cleansing', 'race traitor', 'white power',
  'white pride', 'white supremacy', 'heil hitler', 'sieg heil', 'hitler was right', 'gas the jews',
  'blacks are animals', 'blacks are apes', 'asians are dogs', 'jews are rats', 'jews control',
  'indians are dirty', 'indians smell', 'arabs are terrorists', 'all arabs are', 'all blacks are',
  'all whites are', 'all asians are',
  // religious hate
  'death to jews', 'death to muslims', 'death to christians', 'death to hindus', 'death to sikhs',
  'death to infidels', 'kill all jews', 'kill all muslims', 'kill all christians', 'kill all hindus',
  'kill the infidels', 'all muslims are terrorists', 'muslims are terrorists', 'muslims are animals',
  'muslims are dirty', 'islam is a cancer', 'islam is evil', 'hindus are dirty', 'hindus are animals',
  'christians are idiots', 'jews are evil', 'jews are greedy', 'sikhs are terrorists', 'burn the quran',
  'burn the bible', 'burn the temple', 'terrorist scum', 'jihadi scum', 'infidel scum',
  // homophobic, transphobic and gender hate
  'gays are sick', 'gays should die', 'gays go to hell', 'kill all gays', 'kill all fags', 'faggots should die',
  'trans people are sick', 'trans people should die', 'trans are mentally ill', 'women belong in the kitchen',
  'women are property', 'women are objects', 'women are inferior', 'make me a sandwich', 'females are stupid',
  'all women are sluts', 'all women are whores', 'all women are bitches', 'incel scum', 'all men are trash',
  'all men are rapists', 'men are pigs',
  // disability and mental-health hate
  'you are autistic', 'autistic freak', 'special needs idiot', 'deaf and dumb', 'blind idiot',
  // sexual harassment
  'nude', 'nudes', 'show nudes' 'send nudes', 'send me nudes', 'nude pics', 'nude pic', 'naked pics', 'naked pic', 'show me your body',
  'show your boobs', 'show me your boobs', 'show me your tits', 'sex with me', 'sext me', 'wanna fuck',
  'want to fuck', 'let me fuck', 'i want to fuck you', 'touch yourself', 'take off your clothes',
  'strip for me', 'send a pic of your body', 'how much for a night', 'do you sell nudes', 'child porn',
  'kiddie porn', 'underage girl', 'underage boy',
  // Hindi / Hinglish
  'saala kutta', 'saali kutti', 'teri maa ki', 'teri maa ka', 'teri behen ki', 'tere baap ki', 'maa ki aankh',
  'maa chod', 'ullu ke pathe', 'tu mar ja', 'chup randi',
];

/// Hate symbols and rude gestures: replaced by ****.
const List<String> _symbols = [
  '卐',
  '卍',
  '🖕',
  'ᛋᛋ',
  'ϟϟ'
];

/// What a letter may also look like (leet speak): a → @ or 4, s → $ or 5 …
const Map<String, String> _look = {
  'a': '@4',
  'b': '8',
  'e': '3',
  'i': '1!|',
  'l': '1|',
  'o': '0',
  's': r'$5',
  't': '7+',
};

/// The characters one letter may be written as. After the FIRST letter a * also counts (f**k, sh*t).

String _cls(String c, bool first) => c + (_look[c] ?? '') + (first ? '' : '*');

String _pattern(String entry) {
  final b = StringBuffer('(?<![a-z])');
  final parts = entry.split(' ');
  for (var p = 0; p < parts.length; p++) {
    if (p > 0) b.write(r'[^a-z0-9]{1,3}');
    final ch = parts[p].split('');
    for (var i = 0; i < ch.length; i++) {
      b.write('[${_cls(ch[i], p == 0 && i == 0)}]+'); // repeated letters count: fuuuck
      if (i < ch.length - 1) b.write(r'[^a-z0-9]{0,2}'); // f.u.c.k  f u c k
    }
  }
  b.write('(?:s|es|ed|er|ers|ing)?(?![a-z])'); // fucked, fucking, bitches …
  return b.toString();
}

final RegExp _re = RegExp(
  '(?:${{
    ..._words,
    ..._phrases,
  }.map(_pattern).join('|')})',
  caseSensitive: false,
);

final RegExp _sym = RegExp(
  '(?:${_symbols.map(RegExp.escape).join('|')})',
);

final RegExp _invisible = RegExp('[\u200B-\u200D\u2060\uFEFF]');

String _clean(String t) => t.replaceAll(_invisible, '');

/// True when the text contains a blocked word, phrase or symbol.
bool containsBadWords(String text) {
  if (text.isEmpty) return false;
  final t = _clean(text);
  return _re.hasMatch(t) || _sym.hasMatch(t);
}

/// Replaces ONLY the blocked words, phrases and symbols by asterisks; the rest of the sentence stays as it is.
String filterBadWords(String text) {
  if (text.isEmpty) return text;
  return _clean(text)
      .replaceAllMapped(
        _re,
        (m) => '*' * max(4, m.group(0)!.trim().length),
      )
      .replaceAllMapped(_sym, (m) => '****');
}
