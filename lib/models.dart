import 'package:material_ui/material_ui.dart';
import 'clock.dart';
import 'link_safety.dart';

/// The official WISH FINDER email address (Contact, Support, Help, reports).
const String kOfficialEmail = 'wishfinderapp@gmail.com';

/// The minimum age to create an account.
const int kMinAge = 15;

// ---------- Safe number reading ----------
/// Firestore may give a double where an int is expected — never crash on it.
int _int(dynamic v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

// ---------- Validation ----------
final RegExp _userRe = RegExp(r'^[a-z0-9_.]+$');

String? validateUsername(String v) {
  if (v.isEmpty) return 'Username cannot be empty.';
  if (v.length < 3) return 'Username must be at least 3 characters.';
  if (v.length > 20) return 'Username can be at most 20 characters.';
  if (!_userRe.hasMatch(v)) {
    return 'Use only lowercase letters, numbers, _ and . (no spaces).';
  }
  if (!RegExp(r'[a-z]').hasMatch(v)) {
    return 'Username must contain at least one letter (not only numbers).';
  }
  return null;
}

final RegExp _gmailRe = RegExp(r'^[a-z0-9._%+\-]+@gmail\.com$');

/// Email must be a @gmail.com address.
String? validateGmail(String v) {
  final e = v.trim().toLowerCase();
  if (e.isEmpty) return 'Email ID cannot be empty.';
  if (!_gmailRe.hasMatch(e)) return 'Please enter a valid @gmail.com email ID.';
  return null;
}

// ---------- In-app time (the player's COUNTRY time, never the device time) ----------
const List<String> _mon = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

/// A stored time → the reader's in-app (country) wall-clock time.
/// New records are saved as an exact moment (UTC); old ones were saved as the
/// sender's wall clock and are returned unchanged.
DateTime parseStamp(dynamic v) {
  final t = DateTime.tryParse('$v');
  if (t == null) return clock.now;
  return t.isUtc ? clock.local(t) : t;
}

/// A moment stored as milliseconds since 1970 → the player's in-app (country) time.
DateTime msToLocal(int ms) => clock.local(DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true));

/// "just now", "12s ago", "5m ago", "3h ago", "2d ago", then the date — always
/// by the in-app (country) clock, never the phone's clock.
String appTimeAgo(DateTime t) {
  final d = (t.isUtc ? clock.nowUtc : clock.now).difference(t);
  if (d.isNegative || d.inSeconds < 10) return 'just now';
  if (d.inSeconds < 60) return '${d.inSeconds}s ago';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  final l = clock.local(t);
  return '${l.day} ${_mon[l.month - 1]} ${l.year}';
}

/// "HH:MM" in the in-app (country) time.
String appHm(DateTime t) {
  final l = clock.local(t);
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

// ---------- Ranking keys ----------
/// The sortable text of a ranking place: MORE Wishes first, and on a tie the one who
/// reached that number EARLIER first. (Earlier = a larger number here, so a plain
/// "highest first" sort puts the earlier player on top.) A player with an unknown
/// time (0) counts as the earliest.
String rankKey(int wishes, int atMs) => '${wishes.toString().padLeft(9, '0')}|${(9999999999999 - atMs).toString().padLeft(13, '0')}';

// ---------- Birthday helpers ----------
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

DateTime _occ(int y, DateTime dob) => (dob.month == 2 && dob.day == 29 && !_leap(y)) ? DateTime.utc(y, 2, 28) : DateTime.utc(y, dob.month, dob.day);

DateTime nextBirthday(DateTime dob) {
  final n = clock.now; // the player's country date
  final t = DateTime.utc(n.year, n.month, n.day);
  var d = _occ(n.year, dob);
  if (d.isBefore(t)) d = _occ(n.year + 1, dob);
  return d;
}

int daysUntil(DateTime dob) {
  final n = clock.now;
  final t = DateTime.utc(n.year, n.month, n.day);
  return nextBirthday(dob).difference(t).inDays;
}

String formatDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

// ---------- Season (monthly) helpers ----------
/// A season ends on the LAST DAY of its month at this hour, UTC — the same
/// moment for every player in the world (every country, England, Scotland,
/// Wales and Northern Ireland included). The next season starts right then.
const int kSeasonEndHourUtc = 10;

/// The moment (UTC) at which the season of [month] ends.
DateTime seasonEndUtc(int year, int month) => DateTime.utc(year, month + 1, 0, kSeasonEndHourUtc);

/// The key of the season that is running now, e.g. "2026-11".
String currentSeasonKey() {
  final n = clock.nowUtc;
  var y = n.year;
  var m = n.month;
  if (!n.isBefore(seasonEndUtc(y, m))) {
    m++;
    if (m > 12) {
      m = 1;
      y++;
    }
  }
  return '$y-$m';
}

/// The exact moment (UTC) at which the running season ends.
DateTime currentSeasonEndUtc() {
  final p = currentSeasonKey().split('-');
  return seasonEndUtc(int.parse(p[0]), int.parse(p[1]));
}

/// Time left in the running season.
Duration seasonTimeLeft() {
  final d = currentSeasonEndUtc().difference(clock.nowUtc);
  return d.isNegative ? Duration.zero : d;
}

/// Whole days left in the running season (rounded up; 1 = ends within 24 hours).
int daysUntilSeasonEnd() => (seasonTimeLeft().inSeconds / 86400).ceil();

/// "2026-10" -> 202610 (sortable).
int seasonOrder(String s) {
  final p = s.split('-');
  if (p.length != 2) return 0;
  return (int.tryParse(p[0]) ?? 0) * 100 + (int.tryParse(p[1]) ?? 0);
}

// ---------- Big-number formatting ----------
/// App-wide counts: 1,500 -> "1.5K", 2,000,000 -> "2M".
String formatK(int n) {
  final neg = n < 0;
  final v = n.abs();
  String trim(double d) {
    final r = (d * 10).round() / 10;
    return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  }

  String s;
  if (v >= 1000000) {
    s = '${trim(v / 1000000)}M';
  } else if (v >= 1000) {
    s = '${trim(v / 1000)}K';
  } else {
    return n.toString();
  }
  return neg ? '-$s' : s;
}

/// Exact number with thousands separators: 1234567 -> "1,234,567".
String withCommas(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

/// Short form for the Age Calculator: Thousand / Million / Billion / Trillion.
/// Returns '' when the number is below 1,000 (nothing to shorten).
String formatBig(int n) {
  final v = n.abs();
  const units = <List<Object>>[
    [
      1000000000000,
      'Trillion'
    ],
    [
      1000000000,
      'Billion'
    ],
    [
      1000000,
      'Million'
    ],
    [
      1000,
      'Thousand'
    ],
  ];
  for (final u in units) {
    final size = u[0] as int;
    if (v >= size) {
      final d = v / size;
      final r = (d * 100).round() / 100;
      final txt = r == r.roundToDouble() ? r.toInt().toString() : r.toString();
      return '${n < 0 ? '-' : ''}$txt ${u[1]}';
    }
  }
  return '';
}

// ---------- Rank tiers (top 5 of the Global Ranking) ----------
class RankTier {
  final String name;
  final Color color, colorDark;
  const RankTier(this.name, this.color, this.colorDark);
}

const List<RankTier> kRankTiers = [
  RankTier('Diamond', Color(0xFFBEE9FF), Color(0xFF2E9FD6)),
  RankTier('Platinum', Color(0xFFE7E9F2), Color(0xFF8D95A8)),
  RankTier('Gold', Color(0xFFFFE28A), Color(0xFFCB9600)),
  RankTier('Silver', Color(0xFFE6E6E6), Color(0xFF9A9A9A)),
  RankTier('Bronze', Color(0xFFE9B788), Color(0xFFA2652A)),
];

RankTier? rankTierFor(int? position) {
  if (position == null || position < 1 || position > 5) return null;
  return kRankTiers[position - 1];
}

RankTier? rankTierByName(String name) {
  for (final t in kRankTiers) {
    if (t.name == name) return t;
  }
  return null;
}

// ---------- Season badges (earned when a season ends) ----------
class SeasonBadge {
  final String season; // e.g. "2026-10"
  final String tier; // Diamond / Platinum / Gold / Silver / Bronze / Normal
  final int position; // final ranking position of that season
  const SeasonBadge({required this.season, required this.tier, required this.position});

  Map<String, dynamic> toJson() => {
        'season': season,
        'tier': tier,
        'position': position
      };
  static SeasonBadge fromJson(Map<String, dynamic> j) => SeasonBadge(season: j['season'] ?? '', tier: j['tier'] ?? 'Normal', position: _int(j['position']));
}

/// One badge as shown in the Wish Gallery "Badges" section.
class BadgeView {
  final String title, subtitle, emoji;
  final int value; // bigger = more valuable
  final RankTier? tier; // medal colours for Diamond…Bronze season badges
  final int? position; // number printed on the badge
  const BadgeView(this.title, this.subtitle, this.emoji, this.value, {this.tier, this.position});
}

// ---------- Countries (sign-up Country picker, Global Ranking filter) ----------
class Country {
  final String name, code; // ISO 3166-1 alpha-2 (England, Scotland, Wales, Northern Ireland: GB-ENG, GB-SCT, GB-WLS, GB-NIR)
  final String? flagEmoji; // set where the flag cannot be derived from the code
  const Country(this.name, this.code, [this.flagEmoji]);
  String get flag => flagEmoji ?? code.toUpperCase().codeUnits.map((c) => String.fromCharCode(0x1F1E6 + c - 65)).join();
}

// Flags of the countries of the United Kingdom (black flag + tag letters = the emoji flag of the region).
// Northern Ireland has no emoji flag in Unicode, so it shows the Union Jack.
const String _flagEngland = '\u{1F3F4}\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}';
const String _flagScotland = '\u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}';
const String _flagWales = '\u{1F3F4}\u{E0067}\u{E0062}\u{E0077}\u{E006C}\u{E0073}\u{E007F}';
const String _flagNorthernIreland = '🇬🇧';

/// Accounts created before the split still have "United Kingdom": it is no longer offered, but it keeps its flag.
const String kLegacyUk = 'United Kingdom';

/// The four countries of the United Kingdom (all in the Europe/London time zone).
const List<String> kUkCountries = [
  'England',
  'Scotland',
  'Wales',
  'Northern Ireland'
];

const List<Country> kCountries = [
  Country('Afghanistan', 'AF'),
  Country('Albania', 'AL'),
  Country('Algeria', 'DZ'),
  Country('Andorra', 'AD'),
  Country('Angola', 'AO'),
  Country('Argentina', 'AR'),
  Country('Armenia', 'AM'),
  Country('Australia', 'AU'),
  Country('Austria', 'AT'),
  Country('Azerbaijan', 'AZ'),
  Country('Bahamas', 'BS'),
  Country('Bahrain', 'BH'),
  Country('Bangladesh', 'BD'),
  Country('Barbados', 'BB'),
  Country('Belarus', 'BY'),
  Country('Belgium', 'BE'),
  Country('Belize', 'BZ'),
  Country('Benin', 'BJ'),
  Country('Bhutan', 'BT'),
  Country('Bolivia', 'BO'),
  Country('Bosnia and Herzegovina', 'BA'),
  Country('Botswana', 'BW'),
  Country('Brazil', 'BR'),
  Country('Brunei', 'BN'),
  Country('Bulgaria', 'BG'),
  Country('Burkina Faso', 'BF'),
  Country('Burundi', 'BI'),
  Country('Cambodia', 'KH'),
  Country('Cameroon', 'CM'),
  Country('Canada', 'CA'),
  Country('Cape Verde', 'CV'),
  Country('Central African Republic', 'CF'),
  Country('Chad', 'TD'),
  Country('Chile', 'CL'),
  Country('China', 'CN'),
  Country('Colombia', 'CO'),
  Country('Comoros', 'KM'),
  Country('Congo', 'CG'),
  Country('Costa Rica', 'CR'),
  Country('Croatia', 'HR'),
  Country('Cuba', 'CU'),
  Country('Cyprus', 'CY'),
  Country('Czech Republic', 'CZ'),
  Country('Denmark', 'DK'),
  Country('Djibouti', 'DJ'),
  Country('Dominica', 'DM'),
  Country('Dominican Republic', 'DO'),
  Country('DR Congo', 'CD'),
  Country('Ecuador', 'EC'),
  Country('Egypt', 'EG'),
  Country('El Salvador', 'SV'),
  Country('England', 'GB-ENG', _flagEngland),
  Country('Equatorial Guinea', 'GQ'),
  Country('Eritrea', 'ER'),
  Country('Estonia', 'EE'),
  Country('Eswatini', 'SZ'),
  Country('Ethiopia', 'ET'),
  Country('Fiji', 'FJ'),
  Country('Finland', 'FI'),
  Country('France', 'FR'),
  Country('Gabon', 'GA'),
  Country('Gambia', 'GM'),
  Country('Georgia', 'GE'),
  Country('Germany', 'DE'),
  Country('Ghana', 'GH'),
  Country('Greece', 'GR'),
  Country('Grenada', 'GD'),
  Country('Guatemala', 'GT'),
  Country('Guinea', 'GN'),
  Country('Guinea-Bissau', 'GW'),
  Country('Guyana', 'GY'),
  Country('Haiti', 'HT'),
  Country('Honduras', 'HN'),
  Country('Hong Kong', 'HK'),
  Country('Hungary', 'HU'),
  Country('Iceland', 'IS'),
  Country('India', 'IN'),
  Country('Indonesia', 'ID'),
  Country('Iran', 'IR'),
  Country('Iraq', 'IQ'),
  Country('Ireland', 'IE'),
  Country('Israel', 'IL'),
  Country('Italy', 'IT'),
  Country('Ivory Coast', 'CI'),
  Country('Jamaica', 'JM'),
  Country('Japan', 'JP'),
  Country('Jordan', 'JO'),
  Country('Kazakhstan', 'KZ'),
  Country('Kenya', 'KE'),
  Country('Kiribati', 'KI'),
  Country('Kosovo', 'XK'),
  Country('Kuwait', 'KW'),
  Country('Kyrgyzstan', 'KG'),
  Country('Laos', 'LA'),
  Country('Latvia', 'LV'),
  Country('Lebanon', 'LB'),
  Country('Lesotho', 'LS'),
  Country('Liberia', 'LR'),
  Country('Libya', 'LY'),
  Country('Liechtenstein', 'LI'),
  Country('Lithuania', 'LT'),
  Country('Luxembourg', 'LU'),
  Country('Madagascar', 'MG'),
  Country('Malawi', 'MW'),
  Country('Malaysia', 'MY'),
  Country('Maldives', 'MV'),
  Country('Mali', 'ML'),
  Country('Malta', 'MT'),
  Country('Marshall Islands', 'MH'),
  Country('Mauritania', 'MR'),
  Country('Mauritius', 'MU'),
  Country('Mexico', 'MX'),
  Country('Micronesia', 'FM'),
  Country('Moldova', 'MD'),
  Country('Monaco', 'MC'),
  Country('Mongolia', 'MN'),
  Country('Montenegro', 'ME'),
  Country('Morocco', 'MA'),
  Country('Mozambique', 'MZ'),
  Country('Myanmar', 'MM'),
  Country('Namibia', 'NA'),
  Country('Nauru', 'NR'),
  Country('Nepal', 'NP'),
  Country('Netherlands', 'NL'),
  Country('New Zealand', 'NZ'),
  Country('Nicaragua', 'NI'),
  Country('Niger', 'NE'),
  Country('Nigeria', 'NG'),
  Country('North Korea', 'KP'),
  Country('North Macedonia', 'MK'),
  Country('Northern Ireland', 'GB-NIR', _flagNorthernIreland),
  Country('Norway', 'NO'),
  Country('Oman', 'OM'),
  Country('Pakistan', 'PK'),
  Country('Palau', 'PW'),
  Country('Palestine', 'PS'),
  Country('Panama', 'PA'),
  Country('Papua New Guinea', 'PG'),
  Country('Paraguay', 'PY'),
  Country('Peru', 'PE'),
  Country('Philippines', 'PH'),
  Country('Poland', 'PL'),
  Country('Portugal', 'PT'),
  Country('Qatar', 'QA'),
  Country('Romania', 'RO'),
  Country('Russia', 'RU'),
  Country('Rwanda', 'RW'),
  Country('Saint Lucia', 'LC'),
  Country('Samoa', 'WS'),
  Country('San Marino', 'SM'),
  Country('Saudi Arabia', 'SA'),
  Country('Scotland', 'GB-SCT', _flagScotland),
  Country('Senegal', 'SN'),
  Country('Serbia', 'RS'),
  Country('Seychelles', 'SC'),
  Country('Sierra Leone', 'SL'),
  Country('Singapore', 'SG'),
  Country('Slovakia', 'SK'),
  Country('Slovenia', 'SI'),
  Country('Solomon Islands', 'SB'),
  Country('Somalia', 'SO'),
  Country('South Africa', 'ZA'),
  Country('South Korea', 'KR'),
  Country('South Sudan', 'SS'),
  Country('Spain', 'ES'),
  Country('Sri Lanka', 'LK'),
  Country('Sudan', 'SD'),
  Country('Suriname', 'SR'),
  Country('Sweden', 'SE'),
  Country('Switzerland', 'CH'),
  Country('Syria', 'SY'),
  Country('Taiwan', 'TW'),
  Country('Tajikistan', 'TJ'),
  Country('Tanzania', 'TZ'),
  Country('Thailand', 'TH'),
  Country('Timor-Leste', 'TL'),
  Country('Togo', 'TG'),
  Country('Tonga', 'TO'),
  Country('Trinidad and Tobago', 'TT'),
  Country('Tunisia', 'TN'),
  Country('Turkey', 'TR'),
  Country('Turkmenistan', 'TM'),
  Country('Tuvalu', 'TV'),
  Country('Uganda', 'UG'),
  Country('Ukraine', 'UA'),
  Country('United Arab Emirates', 'AE'),
  Country('United States', 'US'),
  Country('Uruguay', 'UY'),
  Country('Uzbekistan', 'UZ'),
  Country('Vanuatu', 'VU'),
  Country('Vatican City', 'VA'),
  Country('Venezuela', 'VE'),
  Country('Vietnam', 'VN'),
  Country('Wales', 'GB-WLS', _flagWales),
  Country('Yemen', 'YE'),
  Country('Zambia', 'ZM'),
  Country('Zimbabwe', 'ZW'),
];

String flagFor(String countryName) {
  if (countryName == kLegacyUk) return '🇬🇧'; // accounts made before the split
  for (final c in kCountries) {
    if (c.name == countryName) return c.flag;
  }
  return '🏳️';
}

/// True for England, Scotland, Wales, Northern Ireland and the old "United Kingdom".
bool isUkCountry(String countryName) => countryName == kLegacyUk || kUkCountries.contains(countryName);

// ---------- Avatar / chat emoji palettes ----------
const List<String> kAvatarEmojis = [
  '🧑',
  '👩',
  '👧',
  '🧔',
  '👨',
  '👴',
  '👵',
  '🧑‍🦱',
  '🧑‍🦰',
  '🧑‍🦳',
  '😀',
  '😎',
  '🥳',
  '🤠',
  '🥰',
  '😇',
  '🤩',
  '🥸',
  '🦄',
  '🐱',
  '🐶',
  '🦊',
  '🐼',
  '🐨',
  '🐵',
  '🦁',
  '🐸',
  '🐰',
  '🌈',
  '⭐',
  '🌙',
  '☀️',
  '🌸',
  '🍀',
  '🎧',
  '🎮',
  '⚽',
  '🎨',
];

const List<String> kChatEmojis = [
  '😀',
  '😂',
  '🥹',
  '😍',
  '😘',
  '😜',
  '🤔',
  '😴',
  '🥳',
  '😎',
  '🙌',
  '👍',
  '👏',
  '🙏',
  '💪',
  '✌️',
  '🤝',
  '👋',
  '❤️',
  '💖',
  '💕',
  '🔥',
  '✨',
  '🎉',
  '🎂',
  '🎁',
  '🌸',
  '🌈',
  '😢',
  '😭',
  '😅',
  '🤗',
  '🥰',
  '😇',
  '🤩',
  '😋',
];

// ---------- Models ----------
class AppUser {
  final String username; // also the Firestore document id in 'users'
  String authUid; // Firebase Auth uid this profile belongs to
  int userId = 0; // unique public User ID, starts at 10001
  String name;
  DateTime dob; // locked at sign-up
  final DateTime createdAt; // exact sign-up moment (in-app country time)
  String bio;
  String nationality; // locked at sign-up
  String gender; // locked at sign-up
  bool onboarded;
  bool verified = false; // Blue Tick
  List<String> hobbies;
  int wishes;
  int coins;
  final Set<String> friends = {};
  int color;
  String emoji;
  String? avatarImage; // base64 custom profile picture
  bool online;
  int streak = 0;
  int bestStreak = 0;

  /// DEPRECATED: the "Wishes Received" feature was removed. Never written any more;
  /// kept only so older screens still compile.
  int wishesReceivedCount = 0;
  final Map<String, int> giftsReceivedCounts = {}; // gift name -> times received
  final Set<String> wishedFriends = {}; // distinct people this user has Birthday-Wished
  int seasonWishes = 0;
  String seasonMonth = '';

  /// The moment (ms since 1970, UTC) the player reached the CURRENT number of Wishes.
  /// On a tie in the ranking, the earlier one is higher. 0 = unknown (counts as earliest).
  int wishesAt = 0;

  /// What the database currently holds in careerRank / seasonRank (to repair old accounts).
  String storedCareerRank = '', storedSeasonRank = '';

  /// The lower-case name the database holds (older accounts get it at their next login).
  String storedNameLower = '';
  DateTime? lastWishDay;
  String profileVisibility = 'Public';
  String birthdayVisibility = 'Everyone';
  String friendRequests = 'Everyone';
  String messagesPrivacy = 'Everyone';
  bool showOnline = true;
  bool lockName = false, lockId = false; // profile key lock (see profile_lock.dart)
  bool showBirthYear = false; // Settings toggle: show the birth year next to the birthday
  String place = ''; // exact place / location
  List<String> languages = [];
  String maritalStatus = 'Prefer Not to Say';
  final Map<String, String> socialLinks = {}; // platform id -> profile URL
  final Set<String> blocked = {};
  final Set<String> notifyBirthdays = {};
  final List<SeasonBadge> seasonBadges = [];
  int wishesSentTotal = 0; // every Wish (birthday + custom) sent
  /// DEPRECATED (see wishesReceivedCount).
  int wishesReceivedTotal = 0;
  int giftsSentTotal = 0;
  final Set<String> claimedRewards = {}; // milestone ids whose Coins were collected
  int? tzMin; // minutes from UTC of the player's time zone (their birthday day is judged there)
  final Set<String> showcaseHidden = {}; // badges / achievements the player hides from other people
  bool exploreVisible = true; // show my birthday in Explore on my birthday
  bool adminHideSections = false; // admin only: hide About, Wish Gallery and Wishlist from other users

  /// Cosmetic customization: avatar frame, name effect and name tag.
  String avFrame = '', nameFx = '', nameTag = '';

  bool hidePhoto = false, showInSuggestions = true, notificationsOn = true;
  String nameFont = '', headerTheme = '', aboutTheme = '', showcaseTheme = '', bubbleSkin = '', chatFx = '';

  int get giftsReceivedTotal => giftsReceivedCounts.values.fold(0, (a, b) => a + b);

  /// The sortable ranking texts (more Wishes first; on a tie the earlier player first).
  String get careerRankKey => rankKey(wishes, wishesAt);
  String get seasonRankKey => '$seasonMonth|${rankKey(seasonWishes, wishesAt)}';

  AppUser({
    required this.username,
    required this.name,
    required this.dob,
    this.authUid = '',
    DateTime? createdAt,
    this.bio = '',
    this.nationality = '',
    this.gender = '',
    List<String>? hobbies,
    this.wishes = 0,
    this.coins = 0,
    this.color = 0xFFBDEBFF,
    this.emoji = '🙂',
    this.avatarImage,
    this.online = false,
    this.onboarded = false,
  })  : hobbies = hobbies ?? [],
        createdAt = createdAt ?? clock.now;

  Map<String, dynamic> toJson() => {
        'username': username,
        'authUid': authUid,
        'userId': userId,
        'name': name,
        'dob': dob.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'bio': bio,
        'nationality': nationality,
        'gender': gender,
        'onboarded': onboarded,
        'verified': verified,
        'seasonWishes': seasonWishes,
        'seasonMonth': seasonMonth,
        'hobbies': hobbies,
        'wishes': wishes,
        'coins': coins,
        'friends': friends.toList(),
        'color': color,
        'emoji': emoji,
        'avatarImage': avatarImage,
        'streak': streak,
        'bestStreak': bestStreak,
        'giftsReceivedCounts': giftsReceivedCounts,
        'wishedFriends': wishedFriends.toList(),
        'lastWishDay': lastWishDay?.toIso8601String(),
        'profileVisibility': profileVisibility,
        'birthdayVisibility': birthdayVisibility,
        'friendRequests': friendRequests,
        'messagesPrivacy': messagesPrivacy,
        'showOnline': showOnline,
        'lockName': lockName,
        'lockId': lockId,
        'showBirthYear': showBirthYear,
        'place': place,
        'languages': languages,
        'maritalStatus': maritalStatus,
        'socialLinks': socialLinks,
        'blocked': blocked.toList(),
        'notifyBirthdays': notifyBirthdays.toList(),
        'seasonBadges': seasonBadges.map((b) => b.toJson()).toList(),
        'wishesSentTotal': wishesSentTotal,
        'giftsSentTotal': giftsSentTotal,
        'claimedRewards': claimedRewards.toList(),
        'tzMin': tzMin,
        'showcaseHidden': showcaseHidden.toList(),
        'exploreVisible': exploreVisible,
        'adminHideSections': adminHideSections,
        'avFrame': avFrame,
        'nameFx': nameFx,
        'nameTag': nameTag,
        'dobMd': '${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
        'wishesAt': wishesAt,
        'nameLower': name.toLowerCase(),
        'careerRank': careerRankKey,
        'seasonRank': seasonRankKey,
        'hidePhoto': hidePhoto,
        'showInSuggestions': showInSuggestions,
        'notificationsOn': notificationsOn,
        'nameFont': nameFont,
        'headerTheme': headerTheme,
        'aboutTheme': aboutTheme,
        'showcaseTheme': showcaseTheme,
        'bubbleSkin': bubbleSkin,
        'chatFx': chatFx,
      };

  static AppUser fromJson(Map<String, dynamic> j) {
    final u = AppUser(
      username: j['username'],
      name: j['name'] ?? j['username'],
      dob: DateTime.parse(j['dob']),
      authUid: j['authUid'] ?? '',
      createdAt: j['createdAt'] != null ? DateTime.tryParse('${j['createdAt']}') : null,
      bio: j['bio'] ?? '',
      nationality: j['nationality'] ?? '',
      gender: j['gender'] ?? '',
      hobbies: (j['hobbies'] as List?)?.cast<String>() ?? [],
      wishes: _int(j['wishes']),
      coins: _int(j['coins']),
      color: _int(j['color'], 0xFFBDEBFF),
      emoji: j['emoji'] ?? '🙂',
      avatarImage: j['avatarImage'],
      online: false,
      onboarded: j['onboarded'] ?? false,
    );
    u.userId = _int(j['userId']);
    u.verified = j['verified'] ?? false;
    u.friends.addAll((j['friends'] as List?)?.cast<String>() ?? []);
    u.streak = _int(j['streak']);
    u.bestStreak = _int(j['bestStreak']);
    u.wishesReceivedCount = _int(j['wishesReceivedCount']); // old data only
    (j['giftsReceivedCounts'] as Map?)?.forEach((k, v) => u.giftsReceivedCounts['$k'] = _int(v));
    u.wishedFriends.addAll((j['wishedFriends'] as List?)?.cast<String>() ?? []);
    u.seasonWishes = _int(j['seasonWishes']);
    u.seasonMonth = j['seasonMonth'] ?? '';
    u.wishesAt = _int(j['wishesAt']);
    u.storedCareerRank = '${j['careerRank'] ?? ''}';
    u.storedNameLower = '${j['nameLower'] ?? ''}';
    u.storedSeasonRank = '${j['seasonRank'] ?? ''}';
    u.lastWishDay = j['lastWishDay'] != null ? DateTime.tryParse('${j['lastWishDay']}') : null;
    u.profileVisibility = j['profileVisibility'] ?? 'Public';
    u.birthdayVisibility = j['birthdayVisibility'] ?? 'Everyone';
    u.friendRequests = j['friendRequests'] ?? 'Everyone';
    u.messagesPrivacy = j['messagesPrivacy'] ?? 'Everyone';
    u.showOnline = j['showOnline'] ?? true;
    u.lockName = j['lockName'] == true;
    u.lockId = j['lockId'] == true;
    u.showBirthYear = j['showBirthYear'] ?? false;
    u.place = j['place'] ?? '';
    u.languages = (j['languages'] as List?)?.cast<String>() ?? [];
    u.maritalStatus = j['maritalStatus'] ?? 'Prefer Not to Say';
    (j['socialLinks'] as Map?)?.forEach((k, v) => u.socialLinks['$k'] = '$v');
    u.blocked.addAll((j['blocked'] as List?)?.cast<String>() ?? []);
    u.notifyBirthdays.addAll((j['notifyBirthdays'] as List?)?.cast<String>() ?? []);
    for (final b in (j['seasonBadges'] as List?) ?? const []) {
      u.seasonBadges.add(SeasonBadge.fromJson(Map<String, dynamic>.from(b as Map)));
    }
    u.wishesSentTotal = _int(j['wishesSentTotal']);
    u.wishesReceivedTotal = _int(j['wishesReceivedTotal']); // old data only
    u.giftsSentTotal = _int(j['giftsSentTotal']);
    u.claimedRewards.addAll((j['claimedRewards'] as List?)?.cast<String>() ?? []);
    u.tzMin = j['tzMin'] is num ? (j['tzMin'] as num).toInt() : null;
    u.showcaseHidden.addAll((j['showcaseHidden'] as List?)?.cast<String>() ?? []);
    u.exploreVisible = j['exploreVisible'] ?? true;
    u.adminHideSections = j['adminHideSections'] == true;
    u.avFrame = (j['avFrame'] ?? '') as String;
    u.nameFx = (j['nameFx'] ?? '') as String;
    u.nameTag = (j['nameTag'] ?? '') as String;
    u.hidePhoto = j['hidePhoto'] == true;
    u.showInSuggestions = j['showInSuggestions'] != false;
    u.notificationsOn = j['notificationsOn'] != false;
    u.nameFont = (j['nameFont'] ?? '') as String;
    u.headerTheme = (j['headerTheme'] ?? '') as String;
    u.aboutTheme = (j['aboutTheme'] ?? '') as String;
    u.showcaseTheme = (j['showcaseTheme'] ?? '') as String;
    u.bubbleSkin = (j['bubbleSkin'] ?? '') as String;
    u.chatFx = (j['chatFx'] ?? '') as String;
    return u;
  }
}

class GiftItem {
  final String name;
  final int cost;
  final String emoji;
  final int wishBonus;
  const GiftItem(this.name, this.cost, this.emoji, this.wishBonus);
}

const List<GiftItem> kGifts = [
  GiftItem('Sweetie Drop', 10, '🍬', 1),
  GiftItem('Cookie Bite', 20, '🍪', 2),
  GiftItem('Choco Love', 50, '🍫', 5),
  GiftItem('Cupcake Cuddle', 100, '🧁', 15),
  GiftItem('Birthday Bliss', 200, '🎂', 30),
  GiftItem('Moonlight Hug', 500, '🌙', 100),
  GiftItem('From My Heart', 1000, '💖', 300),
];

const int kMaxGiftsPerUserPerDay = 5;
const int kMaxCustomWishesPerUserPerDay = 2; // two Custom Wishes per person per day
const int kCustomWishCost = 5; // Wishes spent on each Custom Wish
const int kMaxWishLength = 1000;

// ---------- Marital status ----------
const List<String> kMaritalStatuses = [
  'Single',
  'In a Relationship',
  'Engaged',
  'Married',
  'Prefer Not to Say',
];

// ---------- Social media links ----------
class SocialPlatform {
  final String id, label, hint;
  final List<String> domains; // the link must belong to one of these sites
  const SocialPlatform(this.id, this.label, this.hint, this.domains);
}

const List<SocialPlatform> kSocialPlatforms = [
  SocialPlatform('instagram', 'Instagram', 'instagram.com/yourname', [
    'instagram.com'
  ]),
  SocialPlatform('facebook', 'Facebook', 'facebook.com/yourname', [
    'facebook.com',
    'fb.com',
    'fb.me'
  ]),
  SocialPlatform('x', 'X', 'x.com/yourname', [
    'x.com',
    'twitter.com'
  ]),
  SocialPlatform('linkedin', 'LinkedIn', 'linkedin.com/in/yourname', [
    'linkedin.com'
  ]),
  SocialPlatform('discord', 'Discord', 'discord.gg/yourinvite', [
    'discord.gg',
    'discord.com',
    'discordapp.com'
  ]),
  SocialPlatform('website', 'Website', 'https://yourwebsite.com', []), // any website (checked for safety)
];

/// Turns what the person typed into a clean https link ('' = no link).
String normalizeSocialUrl(String input) {
  final t = input.trim();
  if (t.isEmpty) return '';
  return t.contains('://') ? t : 'https://$t';
}

/// null = OK. Social links must belong to the platform's own website, and
/// EVERY link (the Website too) is checked for scams before it is accepted.
String? validateSocialUrl(SocialPlatform p, String input) {
  final n = normalizeSocialUrl(input);
  if (n.isEmpty) return null;
  final uri = Uri.tryParse(n);
  if (uri == null || uri.host.isEmpty || !(uri.scheme == 'https' || uri.scheme == 'http')) {
    return 'Enter a valid ${p.label} link.';
  }
  final host = uri.host.toLowerCase();
  if (p.domains.isNotEmpty) {
    final ok = p.domains.any((d) => host == d || host == 'www.$d' || host.endsWith('.$d'));
    if (!ok) return 'This is not a ${p.label} link (use ${p.hint}).';
  }
  final bad = suspiciousLinkReason(uri, isWebsite: p.domains.isEmpty);
  if (bad != null) return "This link can't be added — it looks suspicious ($bad).";
  return null;
}

class WishRecord {
  final String from, to, message;
  final DateTime time; // in-app (country) time of the reader
  final String kind; // 'birthday' or 'custom'
  final bool auto; // sent by the Automated Birthday Wish feature
  WishRecord({required this.from, required this.to, required this.message, required this.time, this.kind = 'birthday', this.auto = false});

  bool get isCustom => kind == 'custom';

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'participants': [
          from,
          to
        ],
        'message': message,
        'kind': kind,
        'auto': auto,
        'time': time.toIso8601String(),
      };
  static WishRecord fromJson(Map<String, dynamic> j) => WishRecord(from: j['from'], to: j['to'], message: j['message'], kind: j['kind'] ?? 'birthday', auto: j['auto'] ?? false, time: parseStamp(j['time']));
}

class GiftRecord {
  final String from, to;
  final GiftItem gift;
  final DateTime time;
  GiftRecord({required this.from, required this.to, required this.gift, required this.time});

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'participants': [
          from,
          to
        ],
        'gift': gift.name,
        'time': time.toIso8601String(),
      };
  static GiftRecord fromJson(Map<String, dynamic> j) => GiftRecord(from: j['from'], to: j['to'], gift: kGifts.firstWhere((g) => g.name == j['gift'], orElse: () => kGifts.first), time: parseStamp(j['time']));
}

enum ActKind {
  wishIn,
  wishOut,
  giftIn,
  giftOut,
  friend
}

class ActivityItem {
  final String owner, text, other;
  final ActKind kind;
  final DateTime time;
  final String rawTime; // the time exactly as stored (used to find the document again)
  ActivityItem({required this.owner, required this.kind, required this.text, required this.other, required this.time, this.rawTime = ''});

  Map<String, dynamic> toJson() => {
        'owner': owner,
        'text': text,
        'other': other,
        'kind': kind.name,
        'time': time.toIso8601String(),
      };
  static ActivityItem fromJson(Map<String, dynamic> j) => ActivityItem(
        owner: j['owner'],
        text: j['text'],
        other: j['other'],
        kind: ActKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => ActKind.friend),
        time: parseStamp(j['time']),
        rawTime: '${j['time']}',
      );
}

class ChatMessage {
  final String id; // Firestore document id
  final String from, to, text;
  final DateTime time;
  final String kind; // 'text' | 'story' | 'game' | 'reaction'
  final String refId; // story id / game id
  final List<String> deletedFor; // "deleted for me" by these users
  bool read;
  ChatMessage({this.id = '', required this.from, required this.to, required this.text, required this.time, this.kind = 'text', this.refId = '', List<String>? deletedFor, this.read = false}) : deletedFor = deletedFor ?? [];

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'participants': [
          from,
          to
        ],
        'text': text,
        'time': time.toIso8601String(),
        'ms': time.millisecondsSinceEpoch,
        'read': read,
        'kind': kind,
        'refId': refId,
        'deletedFor': deletedFor,
      };
  static ChatMessage fromJson(Map<String, dynamic> j, [String id = '']) => ChatMessage(
        id: id,
        from: j['from'],
        to: j['to'],
        text: j['text'],
        time: parseStamp(j['time']),
        kind: j['kind'] ?? 'text',
        refId: j['refId'] ?? '',
        deletedFor: (j['deletedFor'] as List?)?.cast<String>(),
        read: j['read'] ?? false,
      );
}

class Room {
  final String id;
  String roomNumber; // unique 5-digit number
  String name;
  String bio;
  String emoji;
  int color;
  bool adminsOnly; // only the Room Admin can send messages
  bool isPrivate; // private rooms need the Admin's permission to join
  final String admin;
  final List<String> members;
  final List<String> joinRequests; // usernames waiting for the Admin's answer
  Room({
    required this.id,
    required this.name,
    required this.admin,
    required this.members,
    this.roomNumber = '',
    this.bio = '',
    this.emoji = '🎈',
    this.color = 0xFFFFD6EC,
    this.adminsOnly = false,
    this.isPrivate = false,
    List<String>? joinRequests,
  }) : joinRequests = joinRequests ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomNumber': roomNumber,
        'name': name,
        'bio': bio,
        'emoji': emoji,
        'color': color,
        'adminsOnly': adminsOnly,
        'isPrivate': isPrivate,
        'admin': admin,
        'members': members,
        'joinRequests': joinRequests,
      };
  static Room fromJson(Map<String, dynamic> j) => Room(
        id: j['id'],
        roomNumber: j['roomNumber'] ?? '',
        name: j['name'],
        admin: j['admin'],
        members: (j['members'] as List).cast<String>(),
        bio: j['bio'] ?? '',
        emoji: j['emoji'] ?? '🎈',
        color: _int(j['color'], 0xFFFFD6EC),
        adminsOnly: j['adminsOnly'] ?? false,
        isPrivate: j['isPrivate'] ?? false,
        joinRequests: (j['joinRequests'] as List?)?.cast<String>(),
      );
}

class RoomMessage {
  final String id, roomId, from, text;
  final DateTime time;
  final List<String> deletedFor;
  RoomMessage({this.id = '', required this.roomId, required this.from, required this.text, required this.time, List<String>? deletedFor}) : deletedFor = deletedFor ?? [];

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'from': from,
        'text': text,
        'time': time.toIso8601String(),
        'deletedFor': deletedFor,
      };
  static RoomMessage fromJson(Map<String, dynamic> j, [String id = '']) => RoomMessage(id: id, roomId: j['roomId'], from: j['from'], text: j['text'], time: parseStamp(j['time']), deletedFor: (j['deletedFor'] as List?)?.cast<String>());
}

class FriendRequest {
  final String from, to;
  FriendRequest(this.from, this.to);

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'participants': [
          from,
          to
        ],
      };
  static FriendRequest fromJson(Map<String, dynamic> j) => FriendRequest(j['from'], j['to']);
}

class AppNotification {
  final String to, category, title, body, ref;
  final DateTime time;
  final String rawTime; // the time exactly as stored (used to find the document again)
  bool read;
  AppNotification({required this.to, required this.category, required this.title, required this.body, required this.time, this.ref = '', this.read = false, this.rawTime = ''});

  Map<String, dynamic> toJson() => {
        'to': to,
        'category': category,
        'title': title,
        'body': body,
        'ref': ref,
        'time': time.toIso8601String(),
        'read': read,
      };
  static AppNotification fromJson(Map<String, dynamic> j) => AppNotification(
        to: j['to'],
        category: j['category'],
        title: j['title'],
        body: j['body'],
        ref: j['ref'] ?? '',
        time: parseStamp(j['time']),
        read: j['read'] ?? false,
        rawTime: '${j['time']}',
      );
}

class ReportRecord {
  final String by, against, reason;
  final DateTime time;
  ReportRecord({required this.by, required this.against, required this.reason, required this.time});

  Map<String, dynamic> toJson() => {
        'by': by,
        'against': against,
        'reason': reason,
        'time': time.toIso8601String(),
      };
  static ReportRecord fromJson(Map<String, dynamic> j) => ReportRecord(by: j['by'], against: j['against'], reason: j['reason'], time: parseStamp(j['time']));
}

class TaskDef {
  final String id, title;
  final IconData icon;
  final int reward;
  const TaskDef(this.id, this.title, this.icon, this.reward);
}

const List<TaskDef> kTasks = [
  TaskDef('login', 'Login today', Icons.check_circle_rounded, 10),
  TaskDef('wish', 'Send a birthday Wish', Icons.favorite_rounded, 20),
  TaskDef('gift', 'Send a Gift', Icons.card_giftcard_rounded, 15),
  TaskDef('messages', 'Check your Messages', Icons.chat_bubble_rounded, 10),
  TaskDef('chat', 'Chat with a friend', Icons.chat_bubble_rounded, 15),
  TaskDef('friend', 'Add a New Friend', Icons.person_add_alt_1_rounded, 20),
];

class ChallengeDef {
  final String id, title;
  final int reward, target;
  const ChallengeDef(this.id, this.title, this.reward, this.target);
}

const List<ChallengeDef> kChallenges = [
  ChallengeDef('c1', 'Send 3 Birthday Wishes', 10, 3),
  ChallengeDef('c2', "Complete today's challenge: finish 3 daily tasks", 20, 3),
];

class AchievementDef {
  final String id, title, desc, emoji;
  final int target;
  const AchievementDef(this.id, this.title, this.desc, this.emoji, this.target);
}

const List<AchievementDef> kAchievements = [
  AchievementDef('first', 'First Wish', 'Send your first Wish', '🌟', 1),
  AchievementDef('w10', '10 Wishes', 'Send 10 Wishes', '💗', 10),
  AchievementDef('w50', '50 Wishes', 'Send 50 Wishes', '💞', 50),
  AchievementDef('w100', '100 Wishes', 'Send 100 Wishes', '💯', 100),
  AchievementDef('hero', 'Birthday Hero', 'Wish 5 different people', '🦸', 5),
  AchievementDef('streak', 'Wish Streak', 'Reach a 5-day Wish Streak', '🔥', 5),
  AchievementDef('master', 'Wish Master', 'Send 250 Wishes', '🧙', 250),
  AchievementDef('w500', '500 Wishes', 'Send 500 Wishes', '💎', 500),
  AchievementDef('legend', 'Wish Legend', 'Send 1000 Wishes', '👑', 1000),
];

class SpecialItem {
  final String emoji, name;
  final int days;
  const SpecialItem(this.emoji, this.name, this.days);
}

const List<SpecialItem> kSpecialItems = [
  SpecialItem('🎄', 'Wish Tree Decoration', 7),
  SpecialItem('⭐', 'Golden Star Ornament', 15),
  SpecialItem('🔔', 'Silver Bell', 30),
  SpecialItem('🌈', 'Rainbow Heart', 50),
  SpecialItem('🪄', 'Wish Wand', 100),
];

const List<int> kMilestones = [
  1,
  10,
  50,
  100,
  250,
  500,
  1000,
  10000
];

String wishRank(int n) {
  if (n < 10) return 'Wish Rookie';
  if (n < 50) return 'Wish Star';
  if (n < 250) return 'Wish Hero';
  if (n < 1000) return 'Wish Master';
  return 'Wish Legend';
}

/// Every badge [u] owns, MOST VALUABLE FIRST:
/// Diamond > Platinum > Gold > Silver > Bronze season badges, then normal
/// season badges (better position first), then streak collectibles.
List<BadgeView> badgesFor(AppUser u) {
  final out = <(
    BadgeView,
    int
  )>[];
  for (final b in u.seasonBadges) {
    final tier = rankTierByName(b.tier);
    final tierIdx = tier == null ? -1 : kRankTiers.indexOf(tier);
    final value = tier != null ? 900000 - tierIdx * 10000 : 500000 - b.position;
    final label = tier != null ? '${tier.name} Badge' : 'Season Badge';
    out.add((
      BadgeView(label, 'Season ${b.season} · Rank #${b.position}', tier != null ? '🏅' : '🎖️', value, tier: tier, position: b.position),
      seasonOrder(b.season),
    ));
  }
  for (final s in kSpecialItems) {
    if (u.bestStreak >= s.days) {
      out.add((
        BadgeView(s.name, '${s.days}-day Wish Streak', s.emoji, s.days),
        0
      ));
    }
  }
  out.sort((a, b) {
    final c = b.$1.value.compareTo(a.$1.value);
    return c != 0 ? c : b.$2.compareTo(a.$2); // same value → newer season first
  });
  return out.map((e) => e.$1).toList();
}

// ---------- Wish Gallery milestones ----------
class MilestoneDef {
  final String id, title, emoji;
  final int target, coins; // coins = the reward
  const MilestoneDef(this.id, this.title, this.emoji, this.target, this.coins);
}

class MilestoneGroup {
  final String id, title;
  final List<MilestoneDef> items;
  MilestoneGroup(this.id, this.title, this.items);
}

String _bigLabel(int n) {
  if (n >= 1000000000) return '${n ~/ 1000000000} Billion';
  if (n >= 1000000) return '${n ~/ 1000000} Million';
  return withCommas(n);
}

const List<int> _bigTargets = [
  1,
  10,
  100,
  500,
  1000,
  1000000,
  10000000,
  50000000,
  1000000000
];
const List<int> _bigCoins = [
  10,
  30,
  100,
  300,
  600,
  5000,
  20000,
  50000,
  200000
];
const List<String> _bigEmoji = [
  '🌱',
  '🌿',
  '🌸',
  '🌟',
  '💎',
  '🏆',
  '👑',
  '🚀',
  '🌌'
];

List<MilestoneDef> _bigMilestones(String id, String verb, String one, String many) => [
      for (var i = 0; i < _bigTargets.length; i++) MilestoneDef('${id}_${_bigTargets[i]}', '$verb ${_bigLabel(_bigTargets[i])} ${_bigTargets[i] == 1 ? one : many}', _bigEmoji[i], _bigTargets[i], _bigCoins[i]),
    ];

final List<MilestoneDef> kWishSentMilestones = _bigMilestones('ws', 'Send', 'Wish', 'Wishes');

/// DEPRECATED — "Wishes Received" was removed from the app (no longer in [kMilestoneGroups]).
final List<MilestoneDef> kWishReceivedMilestones = _bigMilestones('wr', 'Receive', 'Wish', 'Wishes');
final List<MilestoneDef> kGiftSentMilestones = _bigMilestones('gs', 'Send', 'Gift', 'Gifts');
final List<MilestoneDef> kGiftReceivedMilestones = _bigMilestones('gr', 'Receive', 'Gift', 'Gifts');

const List<MilestoneDef> kStreakMilestones = [
  MilestoneDef('st_2', '2-Day Streak', '🔥', 2, 10),
  MilestoneDef('st_4', '4-Day Streak', '⚡', 4, 25),
  MilestoneDef('st_7', '7-Day Streak', '🎄', 7, 60),
  MilestoneDef('st_10', '10-Day Streak', '⭐', 10, 100),
  MilestoneDef('st_15', '15-Day Streak', '🔔', 15, 150),
  MilestoneDef('st_30', '30-Day Streak', '🌈', 30, 400),
  MilestoneDef('st_60', '60-Day Streak', '🪄', 60, 900),
  MilestoneDef('st_100', '100-Day Streak', '👑', 100, 2000),
];

final List<MilestoneGroup> kMilestoneGroups = [
  MilestoneGroup('ws', 'Wishes Sent', kWishSentMilestones),
  MilestoneGroup('gs', 'Gifts Sent', kGiftSentMilestones),
  MilestoneGroup('gr', 'Gifts Received', kGiftReceivedMilestones),
  MilestoneGroup('st', 'Streak', kStreakMilestones),
];

int milestoneValue(AppUser u, String group) {
  switch (group) {
    case 'ws':
      return u.wishesSentTotal;
    case 'wr':
      return u.wishesReceivedTotal; // deprecated
    case 'gs':
      return u.giftsSentTotal;
    case 'gr':
      return u.giftsReceivedTotal;
    default:
      return u.bestStreak;
  }
}

List<MilestoneDef> earnedMilestones(AppUser u) => [
      for (final g in kMilestoneGroups)
        for (final d in g.items)
          if (milestoneValue(u, g.id) >= d.target) d,
    ];
