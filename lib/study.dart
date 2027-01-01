import 'package:material_ui/material_ui.dart';

import 'academics.dart';
import 'planner.dart';
import 'study_editors.dart';
import 'widgets.dart';

class StudyPage extends StatefulWidget {
  const StudyPage(this.plan, this.update, {super.key});
  final Planner plan;
  final void Function(VoidCallback mutate) update;
  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  Academics get a => widget.plan.study;
  bool showCourses = false;

  Future<void> course([Course? old]) async {
    final result = await editCourse(context, a, old);
    if (!mounted || result == null) return;
    widget.update(() {
      if (result is Course) {
        if (old == null) {
          a.courses.add(result);
        } else {
          a.courses[a.courses.indexOf(old)] = result;
        }
      } else if (result == 'delete') {
        a.courses.remove(old);
      }
    });
  }

  Future<void> deadline([Deadline? old]) async {
    final result = await editDeadline(context, old);
    if (!mounted || result == null) return;
    widget.update(() {
      a.deadlines.remove(old);
      if (result is Deadline) a.deadlines.add(result);
    });
  }

  Widget courseCard(Course c, int i) {
    final color = c.needed > 0 ? warning : accent;
    void mark(bool present) {
      widget.update(() {
        c.total++;
        if (present) c.present++;
      });
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: swatches[i % swatches.length],
                child: const Icon(Icons.school_outlined, color: ink, size: 21),
              ),
              space(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: type(16, weight: 800)),
                    Text(
                      '${c.credits} credits  ·  ${c.points == null ? "Ungraded" : "${c.points} points"}',
                      style: type(12, color: secondary, weight: 600),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => course(c),
                tooltip: 'Edit ${c.name}',
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
            ],
          ),
          gap(16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${c.present} of ${c.total} attended',
                  style: type(13),
                ),
              ),
              Text(
                c.total == 0
                    ? '—'
                    : '${(100 * c.attendance).toStringAsFixed(1)}%',
                style: type(15, color: color, weight: 800),
              ),
            ],
          ),
          gap(8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: c.attendance),
            duration: motion(context, 420),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => LinearProgressIndicator(
              value: v,
              color: color,
              backgroundColor: rule,
              borderRadius: curve(8),
              minHeight: 8,
            ),
          ),
          gap(8),
          Text(c.advice, style: type(13, color: color)),
          gap(10),
          Wrap(
            spacing: 12,
            children: [
              TextButton.icon(
                onPressed: () => mark(true),
                icon: const Icon(Icons.check_rounded, size: 17),
                label: const Text('Present'),
              ),
              TextButton.icon(
                onPressed: () => mark(false),
                icon: const Icon(Icons.close_rounded, size: 17),
                label: const Text('Absent'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget taskCard(Deadline d, DateTime now, DateTime? slot) {
    final late = !d.done && now.isAfter(d.due);
    final color = late ? warning : (d.exam ? const Color(0xff635592) : accent);
    return Panel(
      pad: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                value: d.done,
                onChanged: (v) => widget.update(() => d.done = v!),
                semanticLabel: 'Complete ${d.name}',
                shape: RoundedRectangleBorder(borderRadius: curve(6)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d.exam ? "Exam" : "Assignment"}${late ? "  ·  Overdue" : ""}',
                      style: type(12, color: color, weight: 800),
                    ),
                    gap(3),
                    Text(
                      d.name,
                      style: type(16, weight: 800).copyWith(
                        decoration: d.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    gap(4),
                    Text(
                      '${dateLabel(d.due)} · ${clock(minuteOfDay(d.due))}',
                      style: type(12, weight: 600, color: secondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => deadline(d),
                tooltip: 'Edit ${d.name}',
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
            ],
          ),
          if (!d.done && !late) ...[
            gap(12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xffecf7f1),
                borderRadius: curve(13),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_outlined,
                    size: 18,
                    color: pine,
                  ),
                  space(10),
                  Expanded(
                    child: Text(
                      slot == null
                          ? 'No 45-minute break before this deadline in the next week.'
                          : 'Study ${weekdays[slot.weekday - 1].substring(0, 3)} ${slot.day} · ${Span(minuteOfDay(slot), minuteOfDay(slot) + 45).label}',
                      style: type(13, color: pine),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = campusNow();
    final suggestions = widget.plan.suggestions(now);
    final sorted = [...a.deadlines]
      ..sort(
        (x, y) => x.done == y.done ? x.due.compareTo(y.due) : (x.done ? 1 : -1),
      );
    final count = sorted.where((d) => !d.done).length;
    final risk = a.courses.where((c) => c.needed > 0).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Study', style: type(30, weight: 800, spacing: -1)),
            ),
            FilledButton.icon(
              onPressed: () => showCourses ? course() : deadline(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(showCourses ? 'Add course' : 'Add deadline'),
            ),
          ],
        ),
        gap(18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff073f3d), Color(0xff106b5b)],
            ),
            borderRadius: curve(24),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Semester GPA', style: type(13, color: mint)),
                    gap(4),
                    FittedBox(
                      child: Text(
                        '${a.gpa?.toStringAsFixed(2) ?? "—"} / ${a.scale}',
                        style: type(26, color: white, weight: 800),
                      ),
                    ),
                    gap(4),
                    InkWell(
                      onTap: () async {
                        final scale = await editScale(context, a);
                        if (mounted && scale != null) {
                          widget.update(() => a.scale = scale);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Text(
                          'Edit scale',
                          style: type(13, color: mint).copyWith(
                            decoration: TextDecoration.underline,
                            decorationColor: mint,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              space(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Icon(Icons.school_outlined, color: swatches[1], size: 30),
                    gap(10),
                    Text(
                      '$count pending',
                      textAlign: TextAlign.right,
                      style: type(14, color: white),
                    ),
                    gap(4),
                    Text(
                      '$risk below target',
                      textAlign: TextAlign.right,
                      style: type(13, color: risk == 0 ? mint : swatches[1]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        gap(16),
        Row(
          children: [
            for (final courses in [false, true])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: TextButton(
                    onPressed: () => setState(() => showCourses = courses),
                    style: TextButton.styleFrom(
                      backgroundColor: showCourses == courses ? mint : white,
                      foregroundColor: pine,
                      minimumSize: const Size(0, 44),
                    ),
                    child: Text(courses ? 'Courses' : 'Deadlines'),
                  ),
                ),
              ),
          ],
        ),
        gap(14),
        if (showCourses && a.courses.isEmpty || !showCourses && sorted.isEmpty)
          Panel(
            child: Text(
              showCourses
                  ? 'Add your first course to track attendance and estimate your GPA.'
                  : 'Add an assignment or exam to find time to study.',
              style: type(14, color: secondary),
            ),
          ),
        if (showCourses)
          for (final (i, c) in a.courses.indexed) ...[courseCard(c, i), gap(12)]
        else
          for (final d in sorted) ...[
            taskCard(d, now, suggestions[d]),
            gap(12),
          ],
        gap(6),
        Text(
          showCourses
              ? 'Estimates use your entries and course targets. Check official records for final results.'
              : 'Times are in Pakistan time. Suggestions use your own timetable for the next seven days. They don’t reserve a session.',
          textAlign: TextAlign.center,
          style: type(12, color: secondary, weight: 500),
        ),
      ],
    );
  }
}
