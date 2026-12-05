import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../clock.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

const String _alnum = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

/// A unique 8-character uppercase alphanumeric ticket id for a conversation.
/// Uniqueness is guaranteed by creating `reportTokens/<id>` in a transaction.
Future<String> newTicketToken() async {
  final db = FirebaseFirestore.instance;
  final r = Random.secure();
  for (var i = 0; i < 10; i++) {
    final t = List.generate(8, (_) => _alnum[r.nextInt(_alnum.length)]).join();
    final ref = db.collection('reportTokens').doc(t);
    final ok = await db.runTransaction<bool>((tx) async {
      if ((await tx.get(ref)).exists) return false;
      tx.set(ref, {
        'uid': store.me.authUid,
        'time': clock.now.toIso8601String()
      });
      return true;
    });
    if (ok) return t;
  }
  throw Exception('no free ticket id');
}

class TicketChip extends StatelessWidget {
  final String? token;
  final bool light;
  const TicketChip(this.token, {super.key, this.light = true});
  @override
  Widget build(BuildContext context) {
    final fg = light ? Colors.white : C.cyanDark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: token == null
          ? null
          : () {
              Clipboard.setData(ClipboardData(text: token!));
              toast(context, 'Ticket ID copied');
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: light ? Colors.white.withAlpha(50) : C.cyan.withAlpha(30), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.confirmation_number_outlined, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(token == null ? 'No ticket ID' : 'Ticket ID  $token', style: ts(11.5, w: FontWeight.w900, c: fg).copyWith(letterSpacing: 0.6)),
          if (token != null) ...[
            const SizedBox(width: 5),
            Icon(Icons.copy_rounded, size: 12, color: fg)
          ],
        ]),
      ),
    );
  }
}

/// "Wish Finder Support Team" banner at the top of every support chat / list.
class SupportHeader extends StatelessWidget {
  final String? token;
  final String subtitle;
  final bool showToken;
  const SupportHeader({super.key, this.token, this.subtitle = 'We usually reply within 24 hours', this.showToken = true});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFF6BBA),
            Color(0xFF8E8CFF),
            Color(0xFF3FD0F0)
          ]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: C.pink.withAlpha(45), blurRadius: 14, offset: const Offset(0, 5))
          ],
        ),
        child: Row(children: [
          Container(
            width: 50,
            height: 50,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: const Icon(Icons.verified_user_rounded, color: C.pink, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Wish Finder Support Team', style: ts(18, w: FontWeight.w900, c: Colors.white)),
              const SizedBox(height: 1),
              Text(subtitle, style: ts(11.5, w: FontWeight.w600, c: Colors.white)),
              if (showToken) ...[
                const SizedBox(height: 6),
                TicketChip(token)
              ],
            ]),
          ),
        ]),
      );
}

class SupportNotice extends StatelessWidget {
  const SupportNotice({super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFF3D6),
            Color(0xFFFFE7F3)
          ]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFD27A)),
        ),
        child: Row(children: [
          const Text('🎁', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(child: Text('Genuine reports may receive special rewards from our team.', style: ts(12.5, w: FontWeight.w800, c: const Color(0xFF7A4B00)))),
        ]),
      );
}

/// One chat bubble. [team] = from the support team (left, white card with the
/// shield); otherwise it is the user's message (pink). [right] = aligned right.
class SupportBubble extends StatelessWidget {
  final String text, time;
  final bool team, right;
  final String? who;
  const SupportBubble({super.key, required this.text, required this.time, required this.team, required this.right, this.who});
  @override
  Widget build(BuildContext context) {
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: BoxDecoration(
        gradient: team ? null : C.pinkGrad,
        color: team ? Colors.white : null,
        border: team ? Border.all(color: C.cyan.withAlpha(110)) : null,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(right ? 20 : 5),
          bottomRight: Radius.circular(right ? 5 : 20),
        ),
        boxShadow: [
          BoxShadow(color: (team ? C.cyan : C.pink).withAlpha(35), blurRadius: 8, offset: const Offset(0, 3))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (who != null) Text(who!, style: ts(11, w: FontWeight.w900, c: team ? C.cyanDark : Colors.white70)),
        if (who != null) const SizedBox(height: 2),
        Text(text, style: ts(14.5, c: team ? C.ink : Colors.white)),
        const SizedBox(height: 3),
        Align(alignment: Alignment.centerRight, child: Text(timeAgo(DateTime.tryParse(time) ?? clock.now), style: ts(10, c: team ? C.sub : Colors.white70))),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (team && !right)
            Container(
              margin: const EdgeInsets.only(right: 6),
              width: 28,
              height: 28,
              decoration: const BoxDecoration(gradient: C.heroGrad, shape: BoxShape.circle),
              child: const Icon(Icons.verified_user_rounded, size: 16, color: Colors.white),
            ),
          bubble,
        ],
      ),
    );
  }
}

class SupportInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback? onSend;
  final String hint;
  const SupportInputBar({super.key, required this.controller, required this.onSend, this.hint = 'Write a message…'});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white, boxShadow: [
          BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 12, offset: const Offset(0, -3))
        ]),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLength: 2000,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: hint,
                    counterText: '',
                    filled: true,
                    fillColor: C.cyan.withAlpha(18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onSend,
                borderRadius: BorderRadius.circular(26),
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(gradient: onSend == null ? null : C.pinkGrad, color: onSend == null ? C.sub : null, shape: BoxShape.circle),
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                ),
              ),
            ]),
          ),
        ),
      );
}
