import 'package:material_ui/material_ui.dart';
import 'theme.dart';

/// The top bar shown while items are selected (with SELECT ALL and DELETE).
PreferredSizeWidget selectionAppBar({
  required int count,
  required int total,
  required VoidCallback onClose,
  required VoidCallback onSelectAll,
  required VoidCallback onDelete,
}) {
  final all = total > 0 && count >= total;
  return AppBar(
    leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: onClose),
    title: Text('$count selected'),
    actions: [
      TextButton.icon(
        onPressed: onSelectAll,
        icon: Icon(all ? Icons.deselect_rounded : Icons.select_all_rounded, size: 19),
        label: Text(all ? 'Unselect all' : 'Select all'),
      ),
      IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded, color: Colors.red), onPressed: onDelete),
    ],
  );
}

/// Long-press selects the item; while selecting, a tap toggles it.
class Pickable extends StatelessWidget {
  final bool selecting, selected;
  final VoidCallback onToggle;
  final Widget child;
  const Pickable({super.key, required this.selecting, required this.selected, required this.onToggle, required this.child});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: onToggle,
        onTap: selecting ? onToggle : null,
        child: Stack(children: [
          IgnorePointer(ignoring: selecting, child: child),
          if (selected)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: C.cyan.withAlpha(40), borderRadius: BorderRadius.circular(22), border: Border.all(color: C.pink, width: 2)),
                  alignment: Alignment.topRight,
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.check_circle, color: C.pink, size: 22),
                ),
              ),
            ),
        ]),
      );
}