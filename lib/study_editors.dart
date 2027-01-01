import 'package:material_ui/material_ui.dart';

import 'academics.dart';
import 'editors.dart';
import 'planner.dart';
import 'widgets.dart';

Future<Object?> editCourse(
  BuildContext context,
  Academics study, [
  Course? old,
]) {
  String name = old?.name ?? '',
      credits = '${old?.credits ?? 3}',
      target = '${old?.target ?? 75}';
  String points = old?.points?.toString() ?? '',
      present = '${old?.present ?? 0}',
      total = '${old?.total ?? 0}';
  String? error;
  return showDialog<Object>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, change) {
        Widget field(
          String label,
          String text,
          ValueChanged<String> write, {
          bool numeric = true,
        }) => TextFormField(
          initialValue: text,
          onChanged: write,
          maxLength: numeric ? 6 : 60,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(labelText: label, counterText: ''),
        );
        void save() {
          final credit = int.tryParse(credits), goal = int.tryParse(target);
          final attended = int.tryParse(present), held = int.tryParse(total);
          final grade = double.tryParse(points);
          String? problem;
          if (name.trim().isEmpty) {
            problem = 'Enter a course name.';
          } else if (credit == null || credit < 1 || credit > 99) {
            problem = 'Use 1 to 99 credit hours.';
          } else if (goal == null || goal < 1 || goal > 99) {
            problem = 'Choose an attendance target of 1 to 99%.';
          } else if (attended == null ||
              held == null ||
              attended < 0 ||
              attended > held) {
            problem = 'Attended must be between zero and classes held.';
          } else if (points.trim().isNotEmpty &&
              (grade == null ||
                  !grade.isFinite ||
                  grade < 0 ||
                  grade > study.scale)) {
            problem =
                'Enter points between 0 and ${study.scale} or leave blank.';
          } else {
            Navigator.pop(
              context,
              Course(name.trim(), credit, goal, grade, attended, held),
            );
            return;
          }
          change(() => error = problem);
        }

        return FormBox(old == null ? 'Add course' : 'Edit course', [
          field('Course name', name, (v) => name = v, numeric: false),
          gap(14),
          Row(
            children: [
              Expanded(child: field('Credits', credits, (v) => credits = v)),
              space(8),
              Expanded(
                child: field(
                  'Points / ${study.scale}',
                  points,
                  (v) => points = v,
                ),
              ),
            ],
          ),
          gap(8),
          Text(
            'Leave points blank until graded. GPA is weighted by credit hours.',
            style: type(12, color: secondary, weight: 500),
          ),
          gap(18),
          Text('Attendance', style: type(16)),
          gap(12),
          Row(
            children: [
              Expanded(child: field('Attended', present, (v) => present = v)),
              space(8),
              Expanded(child: field('Held', total, (v) => total = v)),
            ],
          ),
          gap(14),
          field('Attendance target (%)', target, (v) => target = v),
          if (error != null) ...[
            gap(12),
            Text(error!, style: type(13, color: warning)),
          ],
          gap(16),
          FilledButton(onPressed: save, child: const Text('Save course')),
          if (old != null) removeButton(context, 'course', old.name),
        ]);
      },
    ),
  );
}

Widget removeButton(BuildContext context, String kind, String name) =>
    TextButton(
      onPressed: () async {
        final ok = await confirm(
          context,
          'Delete $kind?',
          'Remove “$name” from Study?',
          'Delete',
        );
        if (context.mounted && ok) Navigator.pop(context, 'delete');
      },
      child: Text('Delete $kind', style: type(14, color: warning)),
    );

Future<Object?> editDeadline(BuildContext context, [Deadline? old]) {
  String name = old?.name ?? '';
  bool exam = old?.exam ?? false;
  final now = campusNow();
  DateTime due =
      old?.due ?? midnight(now).add(const Duration(days: 1, hours: 17));
  String? error;
  return showDialog<Object>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, change) =>
          FormBox(old == null ? 'Add deadline' : 'Edit deadline', [
            Wrap(
              spacing: 8,
              children: [
                for (final e in [false, true])
                  ChoiceChip(
                    label: Text(e ? 'Exam' : 'Assignment'),
                    selected: exam == e,
                    showCheckmark: false,
                    onSelected: (_) => change(() => exam = e),
                  ),
              ],
            ),
            gap(12),
            TextFormField(
              initialValue: name,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: exam ? 'Exam name' : 'Assignment name',
                counterText: '',
                errorText: error,
              ),
              onChanged: (v) => name = v,
            ),
            gap(12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_outlined),
              title: Text(dateLabel(due)),
              trailing: const Icon(Icons.expand_more),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: due,
                  currentDate: now,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100, 12, 31),
                );
                if (date != null && context.mounted) {
                  change(
                    () => due = DateTime.utc(
                      date.year,
                      date.month,
                      date.day,
                      due.hour,
                      due.minute,
                    ),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: Text('${clock(minuteOfDay(due))} PKT'),
              trailing: const Icon(Icons.expand_more),
              onTap: () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: due.hour, minute: due.minute),
                );
                if (time != null && context.mounted) {
                  change(
                    () => due = DateTime.utc(
                      due.year,
                      due.month,
                      due.day,
                      time.hour,
                      time.minute,
                    ),
                  );
                }
              },
            ),
            gap(12),
            FilledButton(
              onPressed: () {
                if (name.trim().isEmpty) {
                  change(() => error = 'Enter a name.');
                  return;
                }
                Navigator.pop(
                  context,
                  Deadline(
                    name.trim(),
                    due,
                    exam: exam,
                    done: old?.done ?? false,
                  ),
                );
              },
              child: const Text('Save deadline'),
            ),
            if (old != null) removeButton(context, 'deadline', old.name),
          ]),
    ),
  );
}

Future<double?> editScale(BuildContext context, Academics a) {
  String input = a.scale.toString();
  String? error;
  return showDialog<double>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, change) => FormBox('Grading scale', [
        Text(
          'Enter the highest grade point for a course. Existing points stay unchanged.',
          style: type(14, weight: 500),
        ),
        gap(16),
        TextFormField(
          initialValue: input,
          onChanged: (v) => input = v,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Maximum points',
            errorText: error,
            errorMaxLines: 3,
          ),
        ),
        gap(16),
        FilledButton(
          onPressed: () {
            final scale = double.tryParse(input);
            if (scale == null || !scale.isFinite || scale < 1 || scale > 100) {
              change(() => error = 'Choose a scale from 1 to 100.');
            } else if (a.courses.any((c) => (c.points ?? 0) > scale)) {
              change(
                () => error =
                    'A saved grade exceeds this scale. Edit that course first.',
              );
            } else {
              Navigator.pop(context, scale);
            }
          },
          child: const Text('Save scale'),
        ),
      ]),
    ),
  );
}
