import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'editors.dart';
import 'importer.dart';
import 'pick_native.dart' if (dart.library.js_interop) 'pick_web.dart';
import 'planner.dart';
import 'widgets.dart';

class ImportDialog extends StatefulWidget {
  const ImportDialog(this.p, this.member, this.api, {super.key});
  final Planner p;
  final int member;
  final CampusApi api;
  @override
  State<ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<ImportDialog> {
  final input = TextEditingController();
  String? error;
  bool busy = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> scan() async {
    final ok = await confirm(
      context,
      'Read a screenshot?',
      'The selected image will go to the campus server for text recognition. Crop out names and IDs first. The server does not save the image. You can correct the text before adding classes.',
      'Choose image',
    );
    if (!ok || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final bytes = await pickScreenshot();
      if (bytes == null || !mounted) return;
      final response = await widget.api.send('scan', image: bytes);
      if (!mounted) return;
      input.text = [
        input.text.trim(),
        response['text'] as String,
      ].where((s) => s.isNotEmpty).join('\n');
    } on ApiError catch (e) {
      error = e.message;
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error =
          'Could not open the image. Try a smaller PNG or JPEG, or paste text.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = reviewClasses(input.text, widget.p, widget.member);
    final ready =
        rows.isNotEmpty &&
        rows.length <= 80 &&
        rows.every((r) => r.issue == null);
    return FormBox('Import classes', [
      Text(
        'Weekly classes for ${widget.p.names[widget.member]}',
        style: type(14, color: accent),
      ),
      gap(10),
      Text(
        'Paste one class per line. Keep the section with the course and put the room after |.',
        style: type(14, weight: 500),
      ),
      if (CampusApi.enabled)
        TextButton.icon(
          onPressed: busy ? null : scan,
          icon: const Icon(Icons.document_scanner_outlined),
          label: const Text('Read screenshot'),
        ),
      if (busy) const LinearProgressIndicator(),
      if (error != null) Text(error!, style: type(13, color: warning)),
      gap(12),
      TextField(
        controller: input,
        minLines: 3,
        maxLines: 7,
        maxLength: 12000,
        enabled: !busy,
        style: type(14, weight: 500),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Timetable text',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          hintText: 'Mon 08:30-10:00 DSA (SE-A) | C-301\nWed 13:00-14:30 Algebra | B-202',
          counterText: '',
        ),
      ),
      gap(12),
      if (rows.isEmpty)
        Text(
          'Use 24-hour times or include AM and PM on both times.',
          style: type(13, color: secondary),
        ),
      if (rows.length > 80)
        Text(
          'Import up to 80 classes at a time.',
          style: type(14, color: warning),
        ),
      if (rows.isNotEmpty)
        Text('Review before saving', style: type(15, weight: 800)),
      for (final (i, row) in rows.take(80).indexed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                row.issue == null
                    ? Icons.check_circle_outline
                    : Icons.error_outline,
                size: 18,
                color: row.issue == null ? accent : warning,
              ),
              space(8),
              if (row.booking case final b?)
                Expanded(
                  child: Text(
                    '${weekdays[b.day]} · ${b.label}\n${b.title}${b.room.isEmpty ? "" : " · ${b.room}"}',
                    style: type(13),
                  ),
                )
              else
                Expanded(
                  child: Text(
                    'Row ${i + 1} · ${row.issue}',
                    style: type(13, color: warning),
                  ),
                ),
            ],
          ),
        ),
      gap(16),
      FilledButton(
        onPressed: ready && !busy
            ? () =>
                  Navigator.pop(context, [for (final row in rows) row.booking!])
            : null,
        child: Text(
          rows.isEmpty
              ? 'Add classes'
              : 'Add ${rows.length} ${rows.length == 1 ? "class" : "classes"}',
        ),
      ),
    ]);
  }
}
