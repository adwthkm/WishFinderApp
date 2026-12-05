/// Checks a link for the typical signs of a scam, malware or an unsafe site.
/// Returns a short reason when the link looks suspicious, otherwise null.
///
/// These are on-device checks (no website is contacted): hidden log-in
/// details, number addresses, link shorteners, tunnels and file-sharing
/// hosts, disguised characters, risky endings, program / installer / macro
/// files (also hidden as a second ending), redirects, scam and malware
/// phrases and — for the Website field — harmful words and look-alikes of
/// well-known brands.
String? suspiciousLinkReason(Uri uri, {bool isWebsite = false}) {
  final raw = uri.toString();
  final host = uri.host.toLowerCase();

  // ---------- the address itself ----------
  if (raw.length > 300) return 'the link is unusually long';
  if (uri.scheme != 'https') return 'only secure https:// links are allowed';
  if (uri.userInfo.isNotEmpty) return 'it hides log-in details inside the link';
  if (host.isEmpty || host == 'localhost' || !host.contains('.')) return 'it is not a real website address';
  if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) || host.contains(':')) return 'it uses a number address instead of a website name';
  if (host.contains('%') || host.contains('_')) return 'the website name contains strange characters';
  if (host.split('.').any((l) => l.startsWith('xn--')) || host.runes.any((r) => r > 127)) return 'it uses disguised look-alike characters';
  if (uri.hasPort && uri.port != 443) return 'it uses an unusual port';
  if (host.split('.').length > 5) return 'it has too many sub-domains';

  bool onHost(Iterable<String> list) => list.any((s) => host == s || host.endsWith('.$s'));

  // ---------- hosts that hide the real destination or serve files ----------
  const shorteners = {
    'bit.ly',
    'tinyurl.com',
    'goo.gl',
    'ow.ly',
    'is.gd',
    'buff.ly',
    'rebrand.ly',
    'cutt.ly',
    'shorturl.at',
    'tiny.cc',
    'rb.gy',
    's.id',
    't.ly',
    'bl.ink',
    'lnkd.in',
    'tr.im',
    'v.gd',
    'qr.net',
    'shorte.st',
    'adf.ly',
    'cli.re',
    'clck.ru',
    'linktr.ee.link',
    'ouo.io',
    'bc.vc',
    'sh.st',
    'exe.io',
    'za.gl',
    'shrinkme.io',
    'tinyurl.is',
    'urlz.fr',
    'soo.gd',
  };
  if (onHost(shorteners)) return 'a link shortener hides where it really goes';

  const tunnels = {
    'ngrok.io',
    'ngrok.app',
    'ngrok-free.app',
    'serveo.net',
    'loca.lt',
    'localtunnel.me',
    'trycloudflare.com',
    'duckdns.org',
    'no-ip.com',
    'no-ip.org',
    'ddns.net',
    'hopto.org',
    'zapto.org',
    'pagekite.me',
    'portmap.io',
  };
  if (onHost(tunnels)) return 'it points to a temporary tunnel address, not a real website';

  const fileHosts = {
    'mega.nz',
    'mediafire.com',
    'anonfiles.com',
    'gofile.io',
    'transfer.sh',
    'sendspace.com',
    'zippyshare.com',
    '4shared.com',
    'wetransfer.com',
    'file.io',
    'filetransfer.io',
    'uploadfiles.io',
    'pastebin.com',
    'paste.ee',
    'hastebin.com',
    'ghostbin.com',
    'bashupload.com',
    'temp.sh',
    'dropmefiles.com',
    'racaty.io',
    'krakenfiles.com',
  };
  if (onHost(fileHosts)) return 'it points to a file-sharing or paste site';

  const riskyEndings = {
    'tk',
    'ml',
    'ga',
    'cf',
    'gq',
    'zip',
    'mov',
    'top',
    'click',
    'loan',
    'work',
    'party',
    'gdn',
    'bid',
    'win',
    'review',
    'stream',
    'download',
    'racing',
    'accountant',
    'cricket',
    'science',
    'date',
    'faith',
    'men',
    'country',
    'kim',
    'xin',
    'icu',
    'cyou',
    'cfd',
    'sbs',
    'rest',
    'monster',
    'buzz',
    'fit',
    'quest',
    'bond',
    'support',
    'wang',
    'host',
    'trade',
    'webcam',
    'zone',
    'lol',
    'rip',
    'sex',
    'xxx',
    'porn',
    'adult',
    'sexy',
    'bet',
    'casino',
    'poker',
    'bingo',
  };
  final tld = host.split('.').last;
  if (riskyEndings.contains(tld)) return 'its ending (.$tld) is often used by scam or unsafe sites';

  // ---------- the part after the address ----------
  String dec(String s) {
    try {
      return Uri.decodeFull(s);
    } catch (_) {
      return s;
    }
  }

  final path = dec(uri.path).toLowerCase();
  final query = dec(uri.query).toLowerCase();
  final frag = dec(uri.fragment).toLowerCase();

  // dangerous file endings (programs, installers, scripts, macros, archives …)
  const badFiles = [
    '.apk',
    '.xapk',
    '.aab',
    '.exe',
    '.msi',
    '.msp',
    '.scr',
    '.bat',
    '.cmd',
    '.pif',
    '.lnk',
    '.jar',
    '.dll',
    '.sys',
    '.ps1',
    '.psm1',
    '.vbs',
    '.vbe',
    '.js',
    '.jse',
    '.wsf',
    '.wsh',
    '.hta',
    '.reg',
    '.cpl',
    '.sh',
    '.bin',
    '.run',
    '.deb',
    '.rpm',
    '.dmg',
    '.pkg',
    '.app',
    '.ipa',
    '.crx',
    '.xpi',
    '.appx',
    '.msix',
    '.cab',
    '.iso',
    '.img',
    '.vhd',
    '.zip',
    '.rar',
    '.7z',
    '.tar',
    '.gz',
    '.tgz',
    '.docm',
    '.xlsm',
    '.pptm',
    '.dotm',
    '.xlam',
    '.torrent',
    '.swf',
  ];
  bool hasBadFile(String s) {
    // every piece between / ? & = # and spaces; a piece ends with a bad ending, or hides one before a second ending
    for (final seg in s.split(RegExp(r'[/?&=#\s;]'))) {
      if (seg.isEmpty) continue;
      for (final ext in badFiles) {
        if (seg.endsWith(ext)) return true;
        if (seg.contains('$ext.')) return true; // e.g. invoice.exe.pdf
      }
    }
    return false;
  }

  if (hasBadFile(path) || hasBadFile(query) || hasBadFile(frag)) return 'it points to a program, installer, script or downloadable file';

  // redirects to another website
  if (RegExp(r'(redirect|redir|url|next|goto|return|continue|dest|target|link|out)=(https?:|//|%2f%2f)').hasMatch(query) || query.contains('%2f%2f')) {
    return 'it redirects to another website';
  }

  // ---------- scam / malware PHRASES (checked for every link) ----------
  String norm(String s) => s.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final all = '-${norm('$host $path $query $frag')}-';
  const phrases = [
    'free-robux',
    'free-vbucks',
    'free-v-bucks',
    'free-coins',
    'free-diamonds',
    'free-gems',
    'free-followers',
    'free-likes',
    'free-money',
    'free-gift-card',
    'free-giftcard',
    'free-iphone',
    'free-recharge',
    'buy-followers',
    'get-followers',
    'followers-hack',
    'account-hack',
    'hack-account',
    'instagram-hack',
    'facebook-hack',
    'whatsapp-hack',
    'password-hack',
    'wifi-hack',
    'hack-tool',
    'hack-online',
    'cracked-apk',
    'crack-download',
    'mod-apk',
    'modded-apk',
    'apk-download',
    'download-apk',
    'serial-key',
    'license-key-generator',
    'activation-key',
    'airdrop-claim',
    'claim-airdrop',
    'claim-your-prize',
    'claim-reward',
    'claim-now',
    'you-won',
    'you-have-won',
    'lucky-winner',
    'lucky-draw',
    'verify-your-account',
    'verify-account',
    'account-suspended',
    'account-locked',
    'account-verification',
    'confirm-your-identity',
    'update-your-payment',
    'payment-failed',
    'wallet-connect',
    'connect-wallet',
    'seed-phrase',
    'recovery-phrase',
    'private-key',
    'double-your-crypto',
    'crypto-giveaway',
    'crypto-doubler',
    'guaranteed-profit',
    'investment-doubler',
    'earn-money-fast',
    'work-from-home-earn',
    'otp-verify',
    'bank-login',
    'netbanking-login',
    'kyc-update',
    'kyc-verification',
    'pan-update',
    'aadhaar-update',
    'refund-claim',
  ];
  for (final p in phrases) {
    if (all.contains('-$p-')) return 'the address contains a typical scam phrase ("${p.replaceAll('-', ' ')}")';
  }

  // ---------- extra checks for the WEBSITE field ----------
  if (isWebsite) {
    // harmful single words — matched as whole words, so "essex" or "cracker" are fine
    const badWords = {
      'phishing',
      'phish',
      'malware',
      'ransomware',
      'trojan',
      'keylogger',
      'spyware',
      'botnet',
      'rat',
      'exploit',
      'ddos',
      'booter',
      'stresser',
      'carding',
      'cvv',
      'fullz',
      'dumps',
      'warez',
      'torrent',
      'torrents',
      'crack',
      'cracked',
      'keygen',
      'nulled',
      'hacked',
      'hacks',
      'cheat',
      'cheats',
      'porn',
      'porno',
      'xxx',
      'nsfw',
      'sex',
      'escort',
      'escorts',
      'nude',
      'nudes',
      'hentai',
      'casino',
      'betting',
      'gambling',
      'jackpot',
      'slots',
      'lottery',
      'payday',
      'viagra',
      'cialis',
      'giveaway',
      'airdrop',
      'darkweb',
      'darknet',
      'scam',
      'scammer',
    };
    final tokens = '$host $path $query $frag'.split(RegExp(r'[^a-z0-9]+')).where((t) => t.isNotEmpty);
    for (final t in tokens) {
      if (badWords.contains(t)) return 'the address contains the harmful word "$t"';
    }

    // look-alikes of well-known brands (the real site belongs to the brand)
    const brands = {
      'paypal': [
        'paypal.com'
      ],
      'google': [
        'google.com',
        'google.co.in',
        'goo.gl',
        'g.co'
      ],
      'facebook': [
        'facebook.com',
        'fb.com'
      ],
      'instagram': [
        'instagram.com'
      ],
      'whatsapp': [
        'whatsapp.com'
      ],
      'telegram': [
        'telegram.org',
        't.me'
      ],
      'apple': [
        'apple.com'
      ],
      'microsoft': [
        'microsoft.com',
        'live.com',
        'office.com'
      ],
      'amazon': [
        'amazon.com',
        'amazon.in'
      ],
      'netflix': [
        'netflix.com'
      ],
      'binance': [
        'binance.com'
      ],
      'metamask': [
        'metamask.io'
      ],
      'paytm': [
        'paytm.com'
      ],
      'phonepe': [
        'phonepe.com'
      ],
      'sbi': [
        'sbi.co.in',
        'onlinesbi.sbi'
      ],
      'hdfc': [
        'hdfcbank.com'
      ],
      'icici': [
        'icicibank.com'
      ],
      'flipkart': [
        'flipkart.com'
      ],
      'youtube': [
        'youtube.com',
        'youtu.be'
      ],
      'twitter': [
        'twitter.com',
        'x.com'
      ],
      'discord': [
        'discord.com',
        'discord.gg'
      ],
      'steam': [
        'steampowered.com',
        'steamcommunity.com'
      ],
      'roblox': [
        'roblox.com'
      ],
    };
    for (final e in brands.entries) {
      if (host.contains(e.key) && !e.value.any((d) => host == d || host.endsWith('.$d'))) {
        return 'it looks like a fake ${e.key[0].toUpperCase()}${e.key.substring(1)} page';
      }
    }
    const scamWords = [
      'free-',
      '-free',
      'claim-',
      '-claim',
      'prize',
      'lucky',
      'winner',
      'crypto-',
      'wallet-',
      '-wallet',
      'verify-',
      '-verify',
      '-login',
      'login-',
      'signin-',
      'secure-',
      'account-update',
      'password',
      'coin-',
      'robux',
      'vbucks',
    ];
    if (scamWords.any(host.contains)) return 'the web address looks like a scam page';
  }
  return null;
}
