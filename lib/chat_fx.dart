import 'package:material_ui/material_ui.dart';
import 'models.dart';
import 'shop_look.dart';
import 'theme.dart';

/// The gradient of a chat bubble: the sender's chosen colour, otherwise pink (mine) or null (white, theirs).
Gradient? bubbleGradientOf(AppUser? sender, bool mine) {
  final skin = sender == null ? null : bubbleSkinGradient(sender.bubbleSkin);
  if (skin != null) return skin;
  return mine ? C.pinkGrad : null;
}

/// Plays the sender's message animation around a bubble.
/// pop, slide and bounce play once, and only for fresh messages (younger than about 20 seconds),
/// so old messages never replay when you scroll. glow and sparkle are static looks.
class ChatFxWrap extends StatefulWidget {
  final String fx;
  final bool mine, fresh;
  final Widget child;
  const ChatFxWrap({super.key, required this.fx, required this.mine, required this.fresh, required this.child});
  @override
  State<ChatFxWrap> createState() => _ChatFxWrapState();
}

class _ChatFxWrapState extends State<ChatFxWrap> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  bool get _oneShot => widget.fresh && (widget.fx == 'pop' || widget.fx == 'slide' || widget.fx == 'bounce');

  @override
  void initState() {
    super.initState();
    if (_oneShot) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final align = widget.mine ? Alignment.centerRight : Alignment.centerLeft;
    final c = _c;
    switch (widget.fx) {
      case 'pop':
        if (c == null) return widget.child;
        return ScaleTransition(scale: CurvedAnimation(parent: c, curve: Curves.elasticOut), alignment: align, child: widget.child);
      case 'slide':
        if (c == null) return widget.child;
        final a = CurvedAnimation(parent: c, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween<Offset>(begin: Offset(widget.mine ? 0.5 : -0.5, 0), end: Offset.zero).animate(a), child: widget.child),
        );
      case 'bounce':
        if (c == null) return widget.child;
        final a = CurvedAnimation(parent: c, curve: Curves.bounceOut);
        return SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.9), end: Offset.zero).animate(a), child: widget.child);
      case 'glow':
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(color: (widget.mine ? C.pink : C.cyan).withAlpha(110), blurRadius: 14, spreadRadius: 1)
            ],
          ),
          child: widget.child,
        );
      case 'sparkle':
        return Stack(clipBehavior: Clip.none, children: [
          widget.child,
          Positioned(top: -4, right: widget.mine ? 4 : null, left: widget.mine ? null : 4, child: const Text('✨', style: TextStyle(fontSize: 13))),
          Positioned(bottom: -2, left: widget.mine ? 6 : null, right: widget.mine ? null : 6, child: const Text('✨', style: TextStyle(fontSize: 10))),
        ]);
      default:
        return widget.child;
    }
  }
}
