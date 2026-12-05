import 'clock.dart';
import 'widgets.dart';

/// "Nov 22, 14:05" — or "Nov 22 2025, 14:05" when the year is not the current one.
/// Date and time are in the player's in-app (country) time.
String dateTimeText(DateTime t) {
  final l = clock.local(t);
  final y = l.year != clock.now.year ? ' ${l.year}' : '';
  return '${shortDate(l)}$y, ${hm(t)}';
}