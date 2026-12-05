import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Records a problem instead of hiding it: it is always printed, and on
/// phones it is also sent to Crashlytics (not in debug mode).
void reportError(Object error, StackTrace? stack, {String where = '', bool fatal = false}) {
  debugPrint('[error] ${where.isEmpty ? '' : '$where: '}$error');
  if (kIsWeb) return;
  try {
    FirebaseCrashlytics.instance.recordError(error, stack ?? StackTrace.current, reason: where.isEmpty ? null : where, fatal: fatal);
  } catch (_) {
    // reporting must never break the app
  }
}

/// Tags crash reports with the account id (empty = logged out).
void setCrashUser(String? uid) {
  if (kIsWeb) return;
  try {
    FirebaseCrashlytics.instance.setUserIdentifier(uid ?? '');
  } catch (_) {}
}

Future<void> initCrashReporting() async {
  if (kIsWeb) return;
  try {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
  } catch (e) {
    debugPrint('crashlytics init failed: $e');
  }
}
