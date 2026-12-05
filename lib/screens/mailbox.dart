import 'package:material_ui/material_ui.dart';
import '../mailbox_service.dart';
import '../models.dart';
import '../select_kit.dart';
import '../theme.dart';
import '../widgets.dart';

/// The Mailbox icon of the Home screen (with the number of unclaimed letters).
class MailboxButton extends StatelessWidget {
  const MailboxButton({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: mailbox,
        builder: (context, _) => IconButton(
          tooltip: 'Mailbox',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: () => push(context, const MailboxScreen()),
          icon: Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.mail_outline_rounded, size: 29, color: C.pink),
            if (mailbox.unclaimed > 0)
              Positioned(
                right: -5,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                  decoration: BoxDecoration(color: C.pink, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1.6)),
                  child: Text('${mailbox.unclaimed > 9 ? '9+' : mailbox.unclaimed}', style: ts(9.5, w: FontWeight.w900, c: Colors.white)),
                ),
              ),
          ]),
        ),
      );
}

(
  String,
  Color
) _look(String type) => switch (type) {
      'task' => (
          '✅',
          C.cyanDark
        ),
      'game' => (
          '🏆',
          const Color(0xFFE0A100)
        ),
      'season' => (
          '🥇',
          const Color(0xFF8E6BFF)
        ),
      'admin' => (
          '💌',
          C.pinkDark
        ),
      'birthday' => (
          '🎂',
          C.pinkDark
        ),
      'referral' || 'referral_bonus' => (
          '🤝',
          C.cyanDark
        ),
      _ => (
          '🎁',
          C.pinkDark
        ),
    };

class MailboxScreen extends StatefulWidget {
  const MailboxScreen({super.key});
  @override
  State<MailboxScreen> createState() => _MailboxScreenState();
}

class _MailboxScreenState extends State<MailboxScreen> {
  final Set<String> sel = {};
  bool get selecting => sel.isNotEmpty;

  void _toggle(MailItem m) {
    if (!m.claimed) {
      toast(context, 'Claim this reward first — then you can delete it.');
      return;
    }
    setState(() => sel.contains(m.id) ? sel.remove(m.id) : sel.add(m.id));
  }

  Future<void> _deleteSelected() async {
    final n = sel.length;
    final ok = await confirmDialog(context, title: 'Delete $n letter${n == 1 ? '' : 's'}?', message: 'Claimed letters are removed from your Mailbox. Your Coins stay.', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    await mailbox.hide(sel.toList());
    if (!mounted) return;
    setState(sel.clear);
    toast(context, 'Deleted.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: mailbox,
        builder: (context, _) {
          final open = mailbox.items.where((m) => !m.claimed).toList();
          final done = mailbox.items.where((m) => m.claimed && !m.hidden).toList();
          return PopScope(
            canPop: !selecting,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) setState(sel.clear);
            },
            child: Scaffold(
              appBar: selecting
                  ? selectionAppBar(
                      count: sel.length,
                      total: done.length,
                      onClose: () => setState(sel.clear),
                      onSelectAll: () => setState(() => sel.length == done.length ? sel.clear() : sel.addAll(done.map((m) => m.id))),
                      onDelete: _deleteSelected,
                    )
                  : AppBar(title: const Text('Mailbox')),
              body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFFF6BBA),
                      Color(0xFF8E8CFF),
                      Color(0xFF3FD0F0)
                    ]),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(color: C.pink.withAlpha(50), blurRadius: 16, offset: const Offset(0, 6))
                    ],
                  ),
                  child: Row(children: [
                    const Text('📬', style: TextStyle(fontSize: 38)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(open.isEmpty ? 'All caught up' : '${open.length} reward${open.length == 1 ? '' : 's'} waiting', style: ts(19, w: FontWeight.w900, c: Colors.white)),
                        const SizedBox(height: 2),
                        Row(children: [
                          const CoinDot(size: 16),
                          const SizedBox(width: 5),
                          Text('${formatK(mailbox.unclaimedCoins)} Coins to claim', style: ts(13, w: FontWeight.w800, c: Colors.white)),
                        ]),
                      ]),
                    ),
                    if (open.length > 1)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          final n = await mailbox.claimAll();
                          if (context.mounted && n > 0) showDoneAlert(context, title: 'Coins claimed!', message: '+$n Coins were added to your balance.');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                          child: Text('CLAIM ALL', style: ts(12, w: FontWeight.w900, c: C.pinkDark)),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                if (open.isEmpty && done.isEmpty) const EmptyNote('Your Mailbox is empty.\nTask rewards, game wins, season rewards, birthday gifts and messages arrive here.'),
                for (final m in open) _wrap(m),
                if (done.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 0, 8),
                    child: Text('Claimed · press and hold to delete', style: ts(13, w: FontWeight.w900, c: C.sub)),
                  ),
                  for (final m in done) _wrap(m),
                ],
              ]),
            ),
          );
        },
      );

  Widget _wrap(MailItem m) => Pickable(
        selecting: selecting,
        selected: sel.contains(m.id),
        onToggle: () => _toggle(m),
        child: _Letter(m),
      );
}

class _Letter extends StatelessWidget {
  final MailItem m;
  const _Letter(this.m);
  @override
  Widget build(BuildContext context) {
    final (
      emoji,
      color
    ) = _look(m.type);
    final busy = mailbox.isClaiming(m.id);
    final msgOnly = m.coins == 0;
    final special = !m.claimed && (m.type == 'admin' || m.type == 'birthday');
    return Opacity(
      opacity: m.claimed ? 0.62 : 1,
      child: GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        gradient: special
            ? const LinearGradient(colors: [
                Color(0xFFFFE3F2),
                Color(0xFFDDF6FF)
              ])
            : null,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withAlpha(28), shape: BoxShape.circle),
            child: Text(msgOnly ? '📢' : emoji, style: const TextStyle(fontSize: 23)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.title, style: ts(14.5, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(m.message, style: ts(12.5, c: C.sub)),
              const SizedBox(height: 6),
              Row(children: [
                if (!msgOnly) ...[
                  const CoinDot(size: 15),
                  const SizedBox(width: 4),
                  Text('+${m.coins}', style: ts(13, w: FontWeight.w900)),
                  const SizedBox(width: 10),
                ],
                Text(timeAgo(m.time), style: ts(11, c: C.sub, w: FontWeight.w600)),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          if (m.claimed)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(msgOnly ? 'Read ✓' : 'Claimed ✓', style: ts(11.5, w: FontWeight.w800, c: C.green)))
          else
            SizedBox(
              width: 92,
              child: GradBtn(busy ? '…' : (msgOnly ? 'GOT IT' : 'CLAIM'),
                  gradient: msgOnly ? C.cyanGrad : C.goldGrad,
                  height: 36,
                  fontSize: 12.5,
                  onTap: busy
                      ? null
                      : () async {
                          final n = await mailbox.claim(m);
                          if (!context.mounted) return;
                          if (msgOnly) {
                            toast(context, 'Message marked as read.');
                          } else if (n > 0) {
                            showDoneAlert(context, title: 'Coins claimed!', message: '+$n Coins were added to your balance.');
                          } else {
                            toast(context, 'Already claimed.');
                          }
                        }),
            ),
        ]),
      ),
    );
  }
}
