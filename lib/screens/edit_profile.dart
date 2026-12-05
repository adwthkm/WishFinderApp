import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../error_reporter.dart';
import '../minor.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';
import 'minor_notice.dart';
import 'social_links.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final me = store.me;
  late final name = TextEditingController(text: me.name);
  late final bio = TextEditingController(text: me.bio);
  late final hob = TextEditingController(text: me.hobbies.join(', '));
  late final langs = TextEditingController(text: me.languages.join(', '));
  late final place = TextEditingController(text: me.place);
  late final Map<String, TextEditingController> links = {
    for (final p in kSocialPlatforms) p.id: TextEditingController(text: me.socialLinks[p.id] ?? ''),
  };
  final Map<String, String?> linkErr = {};
  late String emoji = me.emoji;
  late String? customImage = me.avatarImage;
  late String marital = kMaritalStatuses.contains(me.maritalStatus) ? me.maritalStatus : 'Prefer Not to Say';
  String? bannerData; // base64 banner image (null = none)
  bool bannerChanged = false, bannerLoading = true, saving = false;

  /// Accounts under 18: emoji avatar only, no banner, no links, no place, no marital status.
  late final bool minor = isMinorUser(me);

  /// Website links: verified accounts only.
  bool get canWebsite => me.verified;
  late final bool hadWebsite = (me.socialLinks['website'] ?? '').trim().isNotEmpty;
  bool removeWebsite = false;

  @override
  void initState() {
    super.initState();
    if (minor) {
      bannerLoading = false;
      customImage = null;
      return;
    }
    store.loadBanner(me.username).then((d) {
      if (mounted) {
        setState(() {
          bannerData = d;
          bannerLoading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    hob.dispose();
    langs.dispose();
    place.dispose();
    for (final c in links.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------- look ----------------
  OutlineInputBorder _b(Color c, [double w = 1.3]) => OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: c, width: w));

  InputDecoration _dec(String label, IconData icon, {String? hint, String? error, Widget? suffix, bool alignTop = false}) => InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
        errorMaxLines: 3,
        alignLabelWithHint: alignTop,
        prefixIcon: Icon(icon, color: C.cyanDark),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        floatingLabelStyle: ts(13, w: FontWeight.w800, c: C.pinkDark),
        labelStyle: ts(14, c: C.sub, w: FontWeight.w600),
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
        border: _b(C.cyan.withAlpha(110)),
        enabledBorder: _b(C.cyan.withAlpha(110)),
        focusedBorder: _b(C.pink, 1.8),
        errorBorder: _b(Colors.red.shade400, 1.6),
        focusedErrorBorder: _b(Colors.red.shade600, 1.8),
      );

  Widget _section(IconData icon, String title, List<Widget> children, {String? note}) => GlassCard(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: ts(18, w: FontWeight.w900))),
          ]),
          if (note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note, style: ts(12, c: C.sub, w: FontWeight.w600))),
          const SizedBox(height: 14),
          ...children,
        ]),
      );

  Widget _chips(String csv) {
    final l = csv.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (l.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in l)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: C.pink.withAlpha(28), borderRadius: BorderRadius.circular(14), border: Border.all(color: C.pink.withAlpha(80))),
            child: Text(e, style: ts(12, w: FontWeight.w800, c: C.pinkDark)),
          ),
      ]),
    );
  }

  Widget _pill(String label, bool selected, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(colors: [
                    Color(0xFFFF3F9F),
                    Color(0xFFFF6BBA)
                  ])
                : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? Colors.transparent : C.cyan.withAlpha(120), width: 1.3),
            boxShadow: selected
                ? [
                    BoxShadow(color: C.pink.withAlpha(70), blurRadius: 10, offset: const Offset(0, 4))
                  ]
                : null,
          ),
          child: Text(label, style: ts(13, w: FontWeight.w800, c: selected ? Colors.white : C.ink)),
        ),
      );

  Widget _smallBtn(IconData i, String t, VoidCallback f) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 15, color: C.pinkDark),
            const SizedBox(width: 5),
            Text(t, style: ts(11.5, w: FontWeight.w900, c: C.pinkDark)),
          ]),
        ),
      );

  // ---------------- pictures ----------------
  Future<void> pickPhoto() async {
    if (minor) {
      toast(context, kMinorPhotoMessage);
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512, imageQuality: 80);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() => customImage = base64Encode(bytes));
    } catch (e, s) {
      reportError(e, s, where: 'pick photo');
      if (mounted) toast(context, 'Could not open the photo picker.');
    }
  }

  Future<void> pickBanner() async {
    if (minor) {
      toast(context, kMinorPhotoMessage);
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 65);
      if (picked == null) return;
      final data = base64Encode(await picked.readAsBytes());
      if (data.length > 650000) {
        if (mounted) toast(context, 'That image is too large — please pick a smaller one.');
        return;
      }
      setState(() {
        bannerData = data;
        bannerChanged = true;
      });
    } catch (e, s) {
      reportError(e, s, where: 'pick banner');
      if (mounted) toast(context, 'Could not open the photo picker.');
    }
  }

  // ---------------- save ----------------
  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      showFailAlert(context, title: 'Name needed', message: 'Please enter your name.');
      return;
    }
    // every link must be real and safe (the website is checked only for verified accounts)
    if (!minor) {
      for (final p in kSocialPlatforms) {
        if (p.id == 'website' && !canWebsite) continue;
        final e = validateSocialUrl(p, links[p.id]!.text);
        if (e != null) {
          setState(() => linkErr[p.id] = e);
          showFailAlert(context, title: "Link can't be added", message: e);
          return;
        }
      }
    }
    // the new set of links, worked out BEFORE the profile is changed (none under 18)
    final entries = <MapEntry<String, String>>[];
    if (!minor) {
      for (final p in kSocialPlatforms) {
        if (p.id == 'website' && !canWebsite) {
          final old = (me.socialLinks['website'] ?? '').trim();
          if (old.isNotEmpty && !removeWebsite) entries.add(MapEntry('website', old)); // kept as it is, never changed
          continue;
        }
        final n = normalizeSocialUrl(links[p.id]!.text);
        if (n.isNotEmpty) entries.add(MapEntry(p.id, n));
      }
    }
    setState(() => saving = true);
    store.update(() {
      me.name = name.text.trim();
      me.bio = bio.text.trim();
      me.emoji = emoji;
      me.avatarImage = minor ? null : customImage;
      me.hobbies = hob.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      me.languages = langs.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      me.place = minor ? '' : place.text.trim();
      me.maritalStatus = minor ? 'Prefer Not to Say' : marital;
      me.socialLinks
        ..clear()
        ..addEntries(entries);
    });
    if (bannerChanged && !minor) {
      try {
        await store.saveBanner(bannerData);
      } catch (e, s) {
        reportError(e, s, where: 'save banner');
        if (mounted) toast(context, 'Your profile was saved, but the banner could not be saved.');
      }
    }
    if (!mounted) return;
    setState(() => saving = false);
    await showDoneAlert(context, title: 'Profile saved', message: 'Your changes are live on your profile.');
    if (mounted) Navigator.pop(context);
  }

  /// Shown instead of the Website field for accounts that are not verified.
  Widget _lockedWebsite() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.sub.withAlpha(22), borderRadius: BorderRadius.circular(18), border: Border.all(color: C.sub.withAlpha(90))),
          child: Row(children: [
            FaIcon(FontAwesomeIcons.globe, color: C.sub, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Official website', style: ts(14, w: FontWeight.w800, c: C.sub)),
                Text(
                  (hadWebsite && !removeWebsite) ? 'Only verified accounts can add or change a website link. You can remove yours: ${me.socialLinks['website']}' : 'Website links are only for verified accounts. You can add your social media links above.',
                  style: ts(11.5, c: C.sub, w: FontWeight.w600),
                ),
              ]),
            ),
            if (hadWebsite && !removeWebsite) TextButton(onPressed: () => setState(() => removeWebsite = true), child: const Text('Remove')) else const Icon(Icons.lock_rounded, color: C.sub, size: 20),
          ]),
        ),
      );

  // ---------------- page ----------------
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Edit Profile', Icons.edit_rounded)),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            decoration: BoxDecoration(color: Colors.white.withAlpha(240), boxShadow: [
              BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 12, offset: const Offset(0, -3))
            ]),
            child: GradBtn(saving ? 'SAVING…' : 'SAVE CHANGES', icon: Icons.check_circle_outline_rounded, height: 52, fontSize: 16, onTap: saving ? null : save),
          ),
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
          if (minor) const Padding(padding: EdgeInsets.only(bottom: 12), child: MinorLimitsCard()),
          // ---------- photos ----------
          _section(Icons.photo_camera_rounded, minor ? 'Avatar' : 'Photos', [
            if (!minor)
              Container(
                height: 130,
                decoration: BoxDecoration(
                  gradient: C.heroGrad,
                  borderRadius: BorderRadius.circular(22),
                  image: (bannerData == null || bannerData!.isEmpty) ? null : DecorationImage(image: MemoryImage(base64Decode(bannerData!)), fit: BoxFit.cover),
                ),
                child: Stack(children: [
                  if (bannerLoading) const Center(child: CircularProgressIndicator(color: Colors.white)),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Row(children: [
                      _smallBtn(Icons.photo_library_outlined, 'Banner', pickBanner),
                      if (bannerData != null && bannerData!.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _smallBtn(
                            Icons.delete_outline_rounded,
                            'Remove',
                            () => setState(() {
                                  bannerData = null;
                                  bannerChanged = true;
                                })),
                      ],
                    ]),
                  ),
                ]),
              ),
            if (!minor) const SizedBox(height: 16),
            Center(
              child: Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 104,
                  height: 104,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: C.heroGrad),
                  child: CircleAvatar(
                    backgroundColor: Color(me.color),
                    backgroundImage: customImage == null ? null : MemoryImage(base64Decode(customImage!)),
                    child: customImage != null ? null : Text(emoji, style: const TextStyle(fontSize: 42)),
                  ),
                ),
                if (!minor)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: InkWell(
                      onTap: pickPhoto,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: C.pink, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                        child: const Icon(Icons.add_a_photo_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
              ]),
            ),
            if (minor)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(kMinorPhotoMessage, textAlign: TextAlign.center, style: ts(12, c: C.sub, w: FontWeight.w600)),
              ),
            if (!minor && customImage != null) Center(child: TextButton(onPressed: () => setState(() => customImage = null), child: const Text('Remove photo · use an emoji instead'))),
            const SizedBox(height: 10),
            Text(minor ? 'Pick your emoji avatar' : 'Or pick an emoji avatar', style: ts(13, w: FontWeight.w800, c: C.sub)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in kAvatarEmojis)
                InkWell(
                  onTap: () => setState(() {
                    emoji = e;
                    customImage = null;
                  }),
                  borderRadius: BorderRadius.circular(30),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: (customImage == null && emoji == e) ? C.pink.withAlpha(80) : Colors.white,
                    child: Text(e, style: const TextStyle(fontSize: 22)),
                  ),
                ),
            ]),
          ]),
          // ---------- about you ----------
          _section(
              Icons.badge_rounded,
              'About you',
              [
                TextField(controller: name, maxLength: 30, decoration: _dec('Name', Icons.person_rounded).copyWith(counterText: '')),
                const SizedBox(height: 12),
                TextField(
                  controller: bio,
                  maxLines: 4,
                  maxLength: 200,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Bio', Icons.edit_note_rounded, hint: 'Tell people about yourself…', alignTop: true),
                ),
                const SizedBox(height: 6),
                TextField(controller: hob, onChanged: (_) => setState(() {}), decoration: _dec('Hobbies', Icons.interests_rounded, hint: 'Music, Cricket, Cooking…')),
                _chips(hob.text),
                const SizedBox(height: 12),
                TextField(controller: langs, onChanged: (_) => setState(() {}), decoration: _dec('Languages you speak', Icons.translate_rounded, hint: 'English, Hindi…')),
                _chips(langs.text),
                if (!minor) ...[
                  const SizedBox(height: 12),
                  TextField(controller: place, decoration: _dec('Place', Icons.place_rounded, hint: 'City, Country')),
                ],
              ],
              note: 'Shown on your public profile.'),
          // ---------- marital status (not for accounts under 18) ----------
          if (!minor)
            _section(Icons.favorite_border_rounded, 'Marital status', [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in kMaritalStatuses) _pill(m, marital == m, () => setState(() => marital = m)),
              ]),
            ]),
          // ---------- links (not for accounts under 18) ----------
          if (!minor)
            _section(Icons.link_rounded, canWebsite ? 'Social links & website' : 'Social links', [
              for (final p in kSocialPlatforms)
                if (p.id == 'website' && !canWebsite)
                  _lockedWebsite()
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: links[p.id],
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      onChanged: (v) => setState(() => linkErr[p.id] = validateSocialUrl(p, v)),
                      decoration: _dec(
                        p.id == 'website' ? 'Official website' : '${p.label} link',
                        Icons.link_rounded,
                        hint: p.hint,
                        error: linkErr[p.id],
                      ).copyWith(
                        prefixIcon: Padding(padding: const EdgeInsets.all(14), child: FaIcon(socialIcon(p.id), color: socialColor(p.id), size: 20)),
                        suffixIcon: (links[p.id]!.text.trim().isNotEmpty && linkErr[p.id] == null) ? const Icon(Icons.check_circle_rounded, color: C.green) : null,
                      ),
                    ),
                  ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: C.cyan.withAlpha(25), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.shield_outlined, size: 18, color: C.cyanDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Every link is checked for your safety. Links that look suspicious (scam pages, link shorteners, harmful files, fake look-alikes) cannot be added. Leave a field empty to hide it.', style: ts(12, c: C.cyanDark, w: FontWeight.w600)),
                  ),
                ]),
              ),
            ]),
          // ---------- locked ----------
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.pink.withAlpha(18), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.pink.withAlpha(60))),
            child: Row(children: [
              const Icon(Icons.lock_outline_rounded, size: 18, color: C.pinkDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Username, User ID, Date of Birth, Gender and Country cannot be changed. Your email and privacy options are in Settings.', style: ts(12, c: C.pinkDark, w: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      );
}
