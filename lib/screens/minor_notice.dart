import 'package:material_ui/material_ui.dart';
import '../minor.dart';
import '../theme.dart';
import '../widgets.dart';

/// The list of limits of accounts under 18 (sign-up and other places).
class MinorLimitsCard extends StatelessWidget {
  const MinorLimitsCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFD27A)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.shield_outlined, color: Color(0xFFB26A00), size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Accounts under $kAdultAge have some limits', style: ts(13.5, w: FontWeight.w900, c: const Color(0xFF7A4A00)))),
          ]),
          const SizedBox(height: 8),
          for (final l in kMinorLimits)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.$1, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(child: Text(l.$2, style: ts(12.5, c: const Color(0xFF7A4A00), w: FontWeight.w600))),
              ]),
            ),
        ]),
      );
}

/// A calm "locked" note for screens a person under 18 cannot use.
class MinorLockedNote extends StatelessWidget {
  final String title, message;
  const MinorLockedNote({super.key, required this.title, required this.message});

  @override
  Widget build(BuildContext context) => GlassCard(
        margin: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: C.sub.withAlpha(28), shape: BoxShape.circle),
            child: const Icon(Icons.lock_rounded, color: C.sub),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ts(15, w: FontWeight.w900)),
              Text(message, style: ts(12.5, c: C.sub, w: FontWeight.w600)),
            ]),
          ),
        ]),
      );
}
