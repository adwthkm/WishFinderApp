import 'package:flutter/foundation.dart';

/// Disposes controllers a moment later, after a dialog or sheet has finished closing.
void disposeLater(List<ChangeNotifier> items) {
  Future<void>.delayed(const Duration(milliseconds: 700), () {
    for (final i in items) {
      i.dispose();
    }
  });
}
