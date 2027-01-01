import 'package:material_ui/material_ui.dart';

import 'planner.dart';
import 'widgets.dart';

Future<bool> confirm(
  BuildContext context,
  String title,
  String text,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title, style: type(21, weight: 800)),
        content: Text(text, style: type(14, color: secondary, weight: 500)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class FormBox extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const FormBox(this.title, this.children, {super.key});
  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: curve(24)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: type(21, weight: 800, spacing: -.5),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            gap(10),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class NameEditor extends StatefulWidget {
  final Planner p;
  final int? id;
  const NameEditor(this.p, this.id, {super.key});
  @override
  State<NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends State<NameEditor> {
  late String name = widget.p.names[widget.id] ?? '';
  String? error;
  void submit() {
    final v = name.trim();
    if (v.isEmpty) {
      setState(() => error = 'Enter a name.');
      return;
    }
    if (widget.p.names.entries.any(
      (e) => e.key != widget.id && e.value.toLowerCase() == v.toLowerCase(),
    )) {
      setState(() => error = 'Choose a different name to tell people apart.');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) =>
      FormBox(widget.id == null ? 'Add a classmate' : 'Edit name', [
        TextFormField(
          initialValue: name,
          autofocus: true,
          maxLength: 26,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'First name or nickname',
            errorText: error,
          ),
          onChanged: (v) => name = v,
          onFieldSubmitted: (_) => submit(),
        ),
        gap(12),
        FilledButton(
          onPressed: submit,
          child: Text(widget.id == null ? 'Save classmate' : 'Save name'),
        ),
      ]);
}

class BookingEditor extends StatefulWidget {
  final Planner p;
  final Booking? previous;
  final Span? slot;
  final int member;
  const BookingEditor(
    this.p,
    this.member, {
    super.key,
    this.previous,
    this.slot,
  });
  @override
  State<BookingEditor> createState() => _BookingEditorState();
}

class _BookingEditorState extends State<BookingEditor> {
  late final Planner p = widget.p;
  late final Booking? old = widget.previous;
  late final bool session = old?.session ?? (widget.slot != null);
  late final List<int> members =
      old?.members ?? (session ? p.selected.toList() : [widget.member]);
  late int start = old?.start ?? widget.slot?.start ?? 540;
  late int end = old?.end ?? start + (session ? p.minimum : 60);
  late int day = old?.day ?? p.day;
  late String title = old?.title ?? (session ? 'Study session' : '');
  late String room = old?.room ?? '';
  String? error;

  void submit() {
    final b = Booking(
      title.trim(),
      room.trim(),
      day,
      start,
      end,
      members,
      session: session,
    );
    final conflict = p.conflict(b, editing: old);
    String? problem;
    if (b.title.isEmpty) {
      problem = 'Enter a title.';
    } else if (end <= start) {
      problem = 'End time must be later on the same day.';
    } else if (conflict != null) {
      final id = members.firstWhere(conflict.members.contains);
      problem =
          '${p.names[id]} is busy from ${conflict.label}. Choose another time.';
    }
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    Navigator.pop(context, b);
  }

  Widget timeField(bool first) {
    final m = first ? start : end;
    return Expanded(
      child: InkWell(
        borderRadius: curve(12),
        onTap: () async {
          final time = await showTimePicker(
            context: context,
            initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
            helpText: first ? 'Start time' : 'End time',
            initialEntryMode: TimePickerEntryMode.input,
          );
          if (time == null || !mounted) return;
          setState(() {
            final minutes = time.hour * 60 + time.minute;
            if (first) {
              final shift = minutes - start;
              if (end + shift < 1440 && end + shift > minutes) end += shift;
              start = minutes;
            } else {
              end = minutes;
            }
            error = null;
          });
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: first ? 'From' : 'Until'),
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(clock(m), style: type(15)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final what = session ? 'session' : 'class';
    return FormBox(
      old != null
          ? 'Edit $what'
          : session
          ? 'Plan session'
          : 'Add class',
      [
        Text(
          'Weekly  ·  ${members.map((id) => p.names[id]!).join(", ")}',
          style: type(13, color: accent),
        ),
        gap(17),
        TextFormField(
          initialValue: title,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: session ? 'Session name' : 'Class or commitment',
            counterText: '',
          ),
          onChanged: (v) => title = v,
        ),
        gap(14),
        TextFormField(
          initialValue: room,
          maxLength: 70,
          decoration: const InputDecoration(
            labelText: 'Location (optional)',
            counterText: '',
          ),
          onChanged: (v) => room = v,
        ),
        gap(14),
        DropdownButtonFormField<int>(
          initialValue: day,
          decoration: const InputDecoration(labelText: 'Repeat every'),
          items: [
            for (int i = 0; i < 7; i++)
              DropdownMenuItem(value: i, child: Text(weekdays[i])),
          ],
          onChanged: (v) => setState(() {
            day = v!;
            error = null;
          }),
        ),
        gap(14),
        Row(children: [timeField(true), space(10), timeField(false)]),
        gap(15),
        if (error != null)
          Text(error!, style: type(14, color: warning))
        else if (session)
          Text(
            'Saves to this device. You can copy an invite after saving.',
            style: type(13, weight: 500, color: secondary),
          )
        else
          Text(
            old?.course == null
                ? 'Find time checks availability from 8 AM to 6 PM.'
                : 'Editing this course keeps your version during refresh. Restore it under Courses.',
            style: type(13, weight: 500, color: secondary),
          ),
        gap(18),
        FilledButton(
          onPressed: submit,
          child: Text(old != null ? 'Save changes' : 'Save $what'),
        ),
        if (old != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: warning),
            onPressed: () async {
              final remove = await confirm(
                context,
                'Delete $what?',
                'This removes “${old!.title}” from every week.',
                'Delete',
              );
              if (context.mounted && remove) Navigator.pop(context, 'delete');
            },
            child: Text('Delete $what'),
          ),
      ],
    );
  }
}
