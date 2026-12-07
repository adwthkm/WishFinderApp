import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'clock.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';
import 'features.dart';
import 'ui_alert.dart';
import 'shop_look.dart';
import 'profile_lock.dart';

export 'ui_alert.dart';

/// Rebuilds whenever the store changes.
class Live extends StatelessWidget {
  final Widget Function(BuildContext) builder;
  const Live(this.builder, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([
        store,
        features
      ]),
      builder: (c, _) => builder(c));
}

Future<T?> push<T>(BuildContext c, Widget w) => Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => w));

// ---------------------------------------------------------------------------
// Messages: EVERY message of the app is an alert with an OK button (no bottom strips).
// ---------------------------------------------------------------------------
final Set<String> _openMessages = {};

/// Texts that tell about a problem get the orange alert; everything else gets the success alert.
bool _looksLikeProblem(String t) {
  final s = t.toLowerCase();
  const words = [
    'could not',
    'cannot',
    "can't",
    'not enough',
    'wrong',
    'failed',
    'invalid',
    'try again',
    'already',
    'too many',
    'not found',
    'no longer',
    'unable',
    'error',
    'denied',
    'blocked',
    'not allowed',
    'not available',
    'expired',
    'please log in',
    'check your internet',
    'too large',
    'too fast',
    'only ',
    'must ',
    'locked',
  ];
  for (final w in words) {
    if (s.contains(w)) return true;
  }
  return false;
}

/// Opens the message in the app's alert. A short pause lets a sheet that closes right after the call
/// finish closing first (so it can never close the alert by mistake).
void _okAlert(String text, {ScaffoldMessengerState? fallback}) {
  if (text.trim().isEmpty || _openMessages.contains(text)) return;
  _openMessages.add(text);
  Future<void>.delayed(const Duration(milliseconds: 60)).then((_) => _present(text, fallback)).catchError((Object _) {}).whenComplete(() => _openMessages.remove(text));
}

Future<void> _present(String text, ScaffoldMessengerState? fallback) {
  final ctx = appNavKey.currentContext;
  if (ctx == null) {
    fallback
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, backgroundColor: C.ink));
    return Future.value();
  }
  return _looksLikeProblem(text) ? showFailAlert(ctx, title: 'Oops!', message: text) : showDoneAlert(ctx, title: 'Done!', message: text);
}

void snack(ScaffoldMessengerState m, String t) => _okAlert(t, fallback: m);

void toast(BuildContext c, String t) {
  ScaffoldMessengerState? m;
  try {
    m = ScaffoldMessenger.maybeOf(c);
  } catch (_) {
    m = null;
  }
  _okAlert(t, fallback: m);
}

const _mon = [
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
const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];

String shortDate(DateTime d) => '${_mon[d.month - 1]} ${d.day}';
String countdownText(int d) => d == 0 ? 'Today' : (d == 1 ? 'Tomorrow' : 'In $d days');

/// "just now", "12s ago", "5m ago", "3h ago" … by the in-app (country) clock.
String timeAgo(DateTime t) => appTimeAgo(t);

/// "HH:MM" in the in-app (country) time.
String hm(DateTime t) => appHm(t);

class _Lower extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) => n.copyWith(text: n.text.toLowerCase());
}

final List<TextInputFormatter> usernameFormatters = [
  _Lower(),
  FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9_.]')),
  LengthLimitingTextInputFormatter(20),
];

class GradientBg extends StatelessWidget {
  final Widget child;
  const GradientBg({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(decoration: const BoxDecoration(gradient: C.bgGrad), child: child);
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding, margin;
  final VoidCallback? onTap;
  final Gradient? gradient;
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.gradient,
  });
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(24);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: gradient == null ? Colors.white.withAlpha(220) : null,
        gradient: gradient,
        borderRadius: r,
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(color: C.cyan.withAlpha(35), blurRadius: 16, offset: const Offset(0, 6))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: r, onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

// Profile photos are stored as text in the profile. They are decoded ONCE and
// remembered, so lists with many avatars do not decode them on every rebuild.
final Map<String, Uint8List> _avatarBytes = {};

Uint8List? _avatarOf(AppUser u) {
  final s = u.avatarImage;
  if (s == null || s.isEmpty) return null;
  final key = '${u.username}:${s.length}:${s.hashCode}';
  final cached = _avatarBytes[key];
  if (cached != null) return cached;
  try {
    final b = base64Decode(s);
    if (_avatarBytes.length > 80) _avatarBytes.remove(_avatarBytes.keys.first);
    _avatarBytes[key] = b;
    return b;
  } catch (_) {
    return null; // a damaged photo simply shows the emoji instead
  }
}

class Avatar extends StatelessWidget {
  final AppUser u;
  final double size;
  const Avatar(this.u, {super.key, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final hidden = profileLock.photoHidden(u);
    final bytes = hidden ? null : _avatarOf(u);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(u.avFrame.isEmpty ? 3.0 : (size * 0.07 < 4 ? 4.0 : size * 0.07)),
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: frameGradient(u.avFrame) ?? C.heroGrad, boxShadow: frameGlow(u.avFrame, size)),
      child: CircleAvatar(
        backgroundColor: hidden ? const Color(0xFFD9DEEA) : Color(u.color),
        backgroundImage: bytes == null ? null : MemoryImage(bytes),
        child: hidden ? Icon(Icons.lock_rounded, size: size * 0.4, color: Colors.white) : (bytes != null ? null : Text(u.emoji, style: TextStyle(fontSize: size * 0.42))),
      ),
    );
  }
}

class GradBtn extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Gradient gradient;
  final double height, fontSize;
  const GradBtn(this.label, {super.key, this.icon, this.onTap, this.gradient = C.pinkGrad, this.height = 44, this.fontSize = 15});
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(height / 2);
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient, borderRadius: r),
          child: InkWell(
            borderRadius: r,
            onTap: onTap,
            child: LayoutBuilder(
              builder: (context, box) => Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: box.hasTightWidth ? Alignment.center : null,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: fontSize + 5),
                    const SizedBox(width: 6)
                  ],
                  Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(fontSize, w: FontWeight.w800, c: Colors.white))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? trailing;
  final VoidCallback? onTap;
  const SectionHeader({super.key, required this.icon, required this.title, this.color = C.pink, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: ts(20, w: FontWeight.w800))),
            if (trailing != null) Text(trailing!, style: ts(14, w: FontWeight.w600, c: C.cyanDark)),
            if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
          ]),
        ),
      );
}

class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: ts(14, c: C.sub))),
      );
}

/// Text where the first occurrence of [bold] is emphasised.
class NameText extends StatelessWidget {
  final String text, bold;
  const NameText(this.text, this.bold, {super.key});
  @override
  Widget build(BuildContext context) {
    final i = bold.isEmpty ? -1 : text.indexOf(bold);
    final base = ts(14.5);
    if (i < 0) return Text(text, style: base);
    return Text.rich(
      TextSpan(style: base, children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(text: bold, style: const TextStyle(fontWeight: FontWeight.w800)),
        TextSpan(text: text.substring(i + bold.length)),
      ]),
    );
  }
}

/// The Blue Tick shown after a verified user's name.
class VerifiedTick extends StatelessWidget {
  final double size;
  const VerifiedTick({super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => Icon(Icons.verified_rounded, color: const Color(0xFF1D9BF0), size: size);
}

/// A user's name with the Blue Tick after it when they are verified.
class NameWithTick extends StatelessWidget {
  final AppUser u;
  final TextStyle style;
  final String? prefix, suffix;
  final TextAlign align;
  const NameWithTick(this.u, this.style, {super.key, this.prefix, this.suffix, this.align = TextAlign.start});
  @override
  Widget build(BuildContext context) {
    final fx = nameFxColors(u.nameFx);
    final tag = tagEmoji(u.nameTag);
    final text = '${prefix ?? ''}${u.name}${suffix ?? ''}';
    final f = applyNameFont(style, u.nameFont); // the font changes only the NAME
    final Widget name = fx == null
        ? Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: f)
        : ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => LinearGradient(
                    colors: fx.length == 1
                        ? [
                            fx.first,
                            fx.first
                          ]
                        : fx)
                .createShader(r),
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: f.copyWith(color: Colors.white)),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: align == TextAlign.center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        Flexible(child: name),
        if (tag != null) ...[
          const SizedBox(width: 3),
          Text(tag, style: TextStyle(fontSize: (style.fontSize ?? 16) * 0.9))
        ],
        if (u.verified) ...[
          const SizedBox(width: 4),
          VerifiedTick(size: (style.fontSize ?? 16) * 0.95)
        ],
      ],
    );
  }
}

class WishLogo extends StatelessWidget {
  const WishLogo({super.key});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('Wish', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFF14286B), height: 1)),
            const SizedBox(width: 4),
            const Icon(Icons.favorite, color: C.pink, size: 20),
          ]),
          Text('FINDER', style: ts(18, w: FontWeight.w900, c: C.pink).copyWith(letterSpacing: 3, height: 1)),
          Text('Birthday · Wishes · Friends · Gifts · Memories', style: ts(9, w: FontWeight.w700, c: C.cyanDark)),
        ],
      );
}

class CoinDot extends StatelessWidget {
  final double size;
  const CoinDot({super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: C.goldGrad),
        child: Text('\$', style: TextStyle(fontSize: size * 0.62, fontWeight: FontWeight.w900, color: Colors.white)),
      );
}

class WishPill extends StatelessWidget {
  final int count;
  const WishPill(this.count, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.favorite, color: Colors.white, size: 14),
          const SizedBox(width: 4),
          Text(formatK(count), style: ts(14, w: FontWeight.w800, c: Colors.white)),
        ]),
      );
}

/// An [Avatar] wrapped with the medal banner for the career top 5.
/// The position comes from the cached Career top list (one shared query),
/// not from a separate database query per avatar.
class RankedAvatar extends StatelessWidget {
  final AppUser u;
  final double size;
  const RankedAvatar(this.u, {super.key, this.size = 56});
  @override
  Widget build(BuildContext context) => Live((c) {
        if (u.authUid == kAdminUidForRanking) return Avatar(u, size: size);
        final top = store.globalRanking(season: false, limit: 5);
        final idx = top.indexWhere((x) => x.username == u.username);
        final pos = idx < 0 ? 0 : idx + 1;
        final tier = rankTierFor(pos);
        if (tier == null) return Avatar(u, size: size);
        return Stack(clipBehavior: Clip.none, children: [
          Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(size * 0.07),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [
                tier.color,
                tier.colorDark
              ], begin: Alignment.topLeft, end: Alignment.bottomRight),
              boxShadow: [
                BoxShadow(color: tier.colorDark.withAlpha(140), blurRadius: size * 0.18)
              ],
            ),
            child: Avatar(u, size: size * 0.86),
          ),
          Positioned(
            bottom: -size * 0.08,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: size * 0.14, vertical: size * 0.03),
                decoration: BoxDecoration(
                  color: tier.colorDark,
                  borderRadius: BorderRadius.circular(size),
                  border: Border.all(color: Colors.white, width: size * 0.03),
                ),
                child: Text('#$pos ${tier.name}', style: ts(size * 0.14, w: FontWeight.w900, c: Colors.white).copyWith(height: 1)),
              ),
            ),
          ),
        ]);
      });
}

/// The main admin is never ranked (same account id as in mailbox_service.dart).
const String kAdminUidForRanking = '2ZZ6KiRf89VmBT2GB9aeFL7OA4b2';

/// Birthday as other people see it: day + month, and the year only when the
/// person turned "Show birth year" ON in Settings.
String birthdayText(AppUser u) => u.showBirthYear ? '${u.dob.day} ${monthNames[u.dob.month - 1]} ${u.dob.year}' : '${u.dob.day} ${monthNames[u.dob.month - 1]}';

/// The gradient header of a profile. When the person chose a banner image it
/// is shown behind the content (slightly darkened so the text stays readable).
class ProfileBanner extends StatefulWidget {
  final String username;
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final List<BoxShadow>? shadow;
  const ProfileBanner({
    super.key,
    required this.username,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 30,
    this.shadow,
  });
  @override
  State<ProfileBanner> createState() => _ProfileBannerState();
}

class _ProfileBannerState extends State<ProfileBanner> {
  late Stream<String?> _stream = store.bannerStream(widget.username);
  String? _data;
  Uint8List? _bytes;

  @override
  void didUpdateWidget(ProfileBanner old) {
    super.didUpdateWidget(old);
    if (old.username != widget.username) _stream = store.bannerStream(widget.username);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
        stream: _stream,
        builder: (c, snap) {
          final d = snap.hasError ? null : snap.data;
          if (d != _data) {
            _data = d;
            try {
              _bytes = (d == null || d.isEmpty) ? null : base64Decode(d);
            } catch (_) {
              _bytes = null; // a damaged banner is simply not shown
            }
          }
          final bu = store.user == null ? null : (widget.username == store.me.username ? store.me : store.users[widget.username]);
          final hideImg = bu != null && profileLock.photoHidden(bu);
          return Container(
            width: double.infinity,
            padding: widget.padding,
            decoration: BoxDecoration(
              gradient: (bu == null ? null : headerGradient(bu.headerTheme)) ?? C.heroGrad,
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: widget.shadow,
              image: (_bytes == null || hideImg)
                  ? null
                  : DecorationImage(
                      image: MemoryImage(_bytes!),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(Colors.black.withAlpha(80), BlendMode.darken),
                    ),
            ),
            child: widget.child,
          );
        },
      );
}

/// A round medal badge with the position number printed on it.
class BadgeShield extends StatelessWidget {
  final BadgeView b;
  final double size;
  const BadgeShield(this.b, {super.key, this.size = 64});
  @override
  Widget build(BuildContext context) {
    final t = b.tier;
    if (b.position == null) {
      // streak collectibles: just the emoji
      return CircleAvatar(radius: size / 2, backgroundColor: C.pink.withAlpha(30), child: Text(b.emoji, style: TextStyle(fontSize: size * 0.5)));
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: t != null
            ? LinearGradient(colors: [
                t.color,
                t.colorDark
              ], begin: Alignment.topLeft, end: Alignment.bottomRight)
            : const LinearGradient(colors: [
                Color(0xFFD3F4FF),
                Color(0xFF8FD3F4)
              ]),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(color: (t?.colorDark ?? C.cyan).withAlpha(120), blurRadius: size * 0.2)
        ],
      ),
      child: Text('${b.position}', style: ts(size * 0.42, w: FontWeight.w900, c: Colors.white)),
    );
  }
}

class DobField extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String label;
  const DobField({super.key, required this.value, required this.onChanged, this.label = 'Date of Birth'});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime(2000, 1, 1),
            firstDate: DateTime(1900),
            lastDate: clock.now, // the in-app date, not the phone's
          );
          if (d != null) onChanged(d);
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.cake_outlined)),
          child: Text(value == null ? 'Select date of birth' : '${value!.day}/${value!.month}/${value!.year}', style: ts(16, c: value == null ? C.sub : C.ink)),
        ),
      );
}

class SafetyNotice extends StatelessWidget {
  const SafetyNotice({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(10, 6, 10, 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFD27A)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.shield_outlined, color: Color(0xFFB26A00), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "Stay safe: don't share personal information such as bank account or card details, OTPs, passwords, ID numbers or your home address.",
              style: ts(12, c: const Color(0xFF7A4A00), w: FontWeight.w600),
            ),
          ),
        ]),
      );
}

class StatBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;
  final VoidCallback? onTap;
  const StatBox(this.icon, this.value, this.label, {super.key, this.color = C.pink, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(value, style: ts(22, w: FontWeight.w900)),
            FittedBox(child: Text(label, style: ts(11, w: FontWeight.w700, c: C.sub))),
          ]),
        ),
      );
}
