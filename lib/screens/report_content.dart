import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../error_reporter.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

final ContentReportService contentReports = ContentReportService();

/// A report about one story, one chat message or one room message.
class ContentReport {
  final String id, by, against, kind, refId, preview, reason;
  final DateTime time;
  const ContentReport({required this.id, required this.by, required this.against, required this.kind, required this.refId, required this.preview, required this.reason, required this.time});

  String get kindLabel => kind == 'story' ? 'Story' : (kind == 'room' ? 'Room message' : 'Message');

  static ContentReport fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    return ContentReport(
      id: d.id,
      by: '${j['by'] ?? ''}',
      against: '${j['against'] ?? ''}',
      kind: '${j['kind'] ?? 'message'}',
      refId: '${j['refId'] ?? ''}',
      preview: '${j['preview'] ?? ''}',
      reason: '${j['reason'] ?? ''}',
      time: msToLocal(j['at'] is num ? (j['at'] as num).toInt() : clock.nowUtc.millisecondsSinceEpoch),
    );
  }
}

class ContentReportService {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('contentReports');

  /// One report per person and item (the id says which). Returns an error text, or null when it was sent.
  Future<String?> submit({required String kind, required String against, required String refId, required String preview, required String reason}) async {
    if (store.user == null) return 'Please log in again.';
    if (refId.isEmpty) return 'This item cannot be reported yet. Please try again in a moment.';
    if (!await clock.ensure()) return 'Please check your internet connection.';
    final me = store.me.username;
    final text = preview.length > 200 ? preview.substring(0, 200) : preview;
    try {
      await _col.doc('${me}_${kind}_$refId').set({
        'by': me,
        'against': against,
        'kind': kind,
        'refId': refId,
        'preview': text,
        'reason': reason,
        'at': clock.nowUtc.millisecondsSinceEpoch,
      });
      return null;
    } on FirebaseException catch (e, s) {
      if (e.code == 'permission-denied') return 'You already reported this.';
      reportError(e, s, where: 'content report');
      return 'Could not send the report. Please try again.';
    } catch (e, s) {
      reportError(e, s, where: 'content report');
      return 'Could not send the report. Please try again.';
    }
  }

  /// Admin only.
  Future<List<ContentReport>> listAll() async {
    try {
      final snap = await _col.limit(200).get();
      final l = snap.docs.map(ContentReport.fromDoc).toList();
      l.sort((a, b) => b.time.compareTo(a.time));
      return l;
    } catch (e, s) {
      reportError(e, s, where: 'content reports list');
      return const [];
    }
  }

  Future<void> dismiss(String id) async {
    try {
      await _col.doc(id).delete();
    } catch (e, s) {
      reportError(e, s, where: 'content report dismiss');
    }
  }
}

const List<String> _reasons = [
  'Hate speech or bullying',
  'Harassment or threats',
  'Spam or scam',
  'Inappropriate content',
  'Other'
];

/// Opens the reason box and sends the report. The result is shown in an alert with an OK button.
Future<void> reportContent(BuildContext context, {required String kind, required String against, required String refId, String preview = ''}) async {
  if (against == store.me.username) return;
  final reason = await showDialog<String>(context: context, barrierColor: Colors.black.withAlpha(110), builder: (d) => _ReasonDialog(kind: kind, against: against));
  if (reason == null || !context.mounted) return;
  final e = await contentReports.submit(kind: kind, against: against, refId: refId, preview: preview, reason: reason);
  if (!context.mounted) return;
  if (e != null) {
    showFailAlert(context, title: 'Could not report', message: e);
  } else {
    showDoneAlert(context, emoji: '🚩', title: 'Report sent', message: 'Thank you. The Support Team will look at your report.');
  }
}

class _ReasonDialog extends StatefulWidget {
  final String kind, against;
  const _ReasonDialog({required this.kind, required this.against});
  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  String reason = _reasons.first;

  @override
  Widget build(BuildContext context) {
    final what = widget.kind == 'story' ? 'story' : 'message';
    return AlertDialog(
      title: Text('Report this $what'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('From @${widget.against}. The Support Team sees the text you report, not your other chats.', style: ts(12.5, c: C.sub, w: FontWeight.w600)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in _reasons) ChoiceChip(label: Text(r), selected: reason == r, selectedColor: C.pink.withAlpha(60), onSelected: (_) => setState(() => reason = r)),
        ]),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, reason), child: const Text('REPORT')),
      ],
    );
  }
}
