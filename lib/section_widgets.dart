import 'package:material_ui/material_ui.dart';

import 'academics.dart';
import 'catalog.dart';
import 'editors.dart';
import 'planner.dart';
import 'widgets.dart';

class ClassChoice {
  final String name;
  final String? section;
  const ClassChoice(this.name, this.section);
}

class PickSection extends StatefulWidget {
  const PickSection(this.plan, this.data, this.id, {super.key});
  final Planner plan;
  final Catalog data;
  final int? id;
  @override
  State<PickSection> createState() => _PickSectionState();
}

class _PickSectionState extends State<PickSection> {
  late final sections = widget.data.sections;
  late final old = widget.plan.links[widget.id];
  late final years = sections.map((e) => e.split(' ').first).toSet();
  late String? selected = sections.contains(old?.section) ? old!.section : null;
  late String year =
      selected?.split(' ').first ??
      (years.contains('2025') ? '2025' : years.first);
  late String program =
      selected?.split(' ').last.split('-').first ??
      (programs.contains('SE') ? 'SE' : programs.first);
  Set<String> get programs => sections
      .where((s) => s.startsWith('$year '))
      .map((s) => s.split(' ').last.split('-').first)
      .toSet();
  String name = '';
  String? error;

  void submit(String? section) async {
    final nickname = name.trim().isEmpty ? (section ?? '') : name.trim();
    if (widget.id == null &&
        (nickname.isEmpty ||
            widget.plan.names.values.any(
              (v) => v.toLowerCase() == nickname.toLowerCase(),
            ))) {
      setState(
        () => error = nickname.isEmpty
            ? 'Enter a nickname first.'
            : 'Enter a different nickname for this classmate.',
      );
      return;
    }
    if (old != null &&
        (old!.section != section ||
            old!.term != widget.data.term ||
            old!.source != widget.data.source)) {
      final proceed = await confirm(
        context,
        'Switch section?',
        'This replaces the imported courses and their edits for ${widget.plan.names[widget.id]}. Manual classes and sessions stay in place.',
        'Switch',
      );
      if (!proceed || !mounted) return;
    }
    Navigator.pop(context, ClassChoice(nickname, section));
  }

  @override
  Widget build(BuildContext context) {
    final rows = selected == null
        ? <Lecture>[]
        : widget.data.rows.where((r) => r.belongsTo(selected!)).toList();
    return FormBox(widget.id == null ? 'Add classmate' : 'Choose section', [
      Text(
        'FAST Islamabad  ·  ${widget.data.term}',
        style: type(14, color: accent),
      ),
      gap(8),
      Text(
        widget.id == null
            ? 'Pick their class to see scheduled hours. They won’t be notified.'
            : 'Courses, rooms and times come from the Computing sheet.',
        style: type(13, weight: 500, color: secondary),
      ),
      if (widget.id == null) ...[
        gap(16),
        TextFormField(
          maxLength: 26,
          decoration: InputDecoration(
            labelText: 'Nickname (optional)',
            counterText: '',
            errorMaxLines: 2,
            errorText: error,
          ),
          onChanged: (v) => name = v,
        ),
      ],
      gap(14),
      Text('Batch', style: type(14)),
      gap(6),
      Wrap(
        spacing: 6,
        runSpacing: 3,
        children: [
          for (final y in years)
            PlannerChoice(
              selected: year == y,
              label: y,
              onSelected: (_) => setState(() {
                year = y;
                if (!programs.contains(program)) program = programs.first;
                selected = null;
              }),
            ),
        ],
      ),
      gap(12),
      Text('Programme', style: type(14)),
      gap(6),
      Wrap(
        spacing: 6,
        runSpacing: 3,
        children: [
          for (final v in programs)
            PlannerChoice(
              selected: program == v,
              label: v,
              onSelected: (_) => setState(() {
                program = v;
                selected = null;
              }),
            ),
        ],
      ),
      gap(12),
      Text('Section', style: type(14)),
      gap(6),
      Wrap(
        spacing: 6,
        runSpacing: 3,
        children: [
          for (final v in sections.where(
            (s) => s.startsWith('$year $program-'),
          ))
            PlannerChoice(
              selected: v == selected,
              label: v.split(' ').last,
              onSelected: (_) => setState(() {
                selected = v;
                error = null;
              }),
            ),
        ],
      ),
      if (selected != null) ...[
        gap(12),
        Text(
          '${rows.length} weekly classes · ${rows.map((r) => r.title).toSet().length} courses',
          style: type(14, color: brown),
        ),
        gap(4),
        Text(
          'Adjust repeats, labs and electives under Courses.',
          style: type(13, color: secondary, weight: 500),
        ),
      ],
      gap(14),
      FilledButton(
        onPressed: rows.isEmpty ? null : () => submit(selected),
        child: Text(selected == null ? 'Select a section' : 'Use $selected'),
      ),
      if (widget.id == null)
        TextButton(
          onPressed: () => submit(null),
          child: const Text('Enter classes manually'),
        ),
    ]);
  }
}

class CoursePicker extends StatefulWidget {
  const CoursePicker(this.data, this.link, {super.key});
  final Catalog data;
  final SectionLink link;
  @override
  State<CoursePicker> createState() => _CoursePickerState();
}

class _CoursePickerState extends State<CoursePicker> {
  late final draft = widget.link.copy();
  late final missing = draft.added
      .where(
        (key) =>
            !draft.customized.contains(key) &&
            !widget.data.courses.containsKey(key),
      )
      .toList();
  String query = '';
  bool searching = false;
  bool repeats = true;
  List<Lecture> get matches {
    final keys = query.trim().toLowerCase().split(RegExp(r'\s+'));
    final rows = widget.data.courses.values.map((r) => r.first).where((r) {
      if (!searching) {
        return r.belongsTo(draft.section) || draft.added.contains(r.course);
      }
      if (r.belongsTo(draft.section)) return false;
      if (repeats && !r.kind.startsWith('Repeat')) return false;
      return keys.every((s) => r.course.toLowerCase().contains(s));
    }).toList();
    int priority(Lecture l) => l.section == draft.section
        ? 0
        : l.section.startsWith(draft.section.split(' ').first)
        ? 1
        : 2;
    rows.sort((a, b) {
      final result = priority(a).compareTo(priority(b));
      return result != 0 ? result : a.title.compareTo(b.title);
    });
    return rows;
  }

  void toggle(Lecture row, bool value) {
    setState(() {
      if (row.belongsTo(draft.section)) {
        if (value) {
          draft.dropped.remove(row.course);
        } else {
          draft.dropped.add(row.course);
        }
      } else {
        if (value) {
          draft.added.add(row.course);
        } else {
          draft.added.remove(row.course);
        }
      }
      if (!value) draft.customized.remove(row.course);
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = matches;
    return FormBox('Courses · ${draft.section}', [
      Text(
        'Uncheck courses you aren’t taking. Add repeats or a different section without changing anyone else’s week.',
        style: type(13, color: secondary, weight: 500),
      ),
      if (missing.isNotEmpty)
        Text(
          'Missing from this sheet. Saving will remove ${missing.map((s) => s.split("|").take(2).join(" · ")).join(", ")}.',
          style: type(13, color: warning),
        ),
      gap(10),
      Wrap(
        spacing: 8,
        children: [
          PlannerChoice(
            label: 'My list',
            selected: !searching,
            onSelected: (_) => setState(() => searching = false),
          ),
          PlannerChoice(
            label: 'Add courses',
            selected: searching,
            onSelected: (_) => setState(() => searching = true),
          ),
        ],
      ),
      if (searching) ...[
        gap(12),
        TextFormField(
          initialValue: query,
          decoration: const InputDecoration(
            hintText: 'Course or section',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text('Repeat courses only', style: type(14)),
          value: repeats,
          onChanged: (v) => setState(() => repeats = v!),
        ),
        Text(
          'Check dates before adding rescheduled classes. Selected entries repeat weekly.',
          style: type(12, color: secondary),
        ),
      ],
      gap(10),
      SizedBox(
        height: (MediaQuery.sizeOf(context).height * .38).clamp(150, 380),
        child: results.isEmpty
            ? const Center(child: Text('No courses found'))
            : ListView.separated(
                key: ValueKey((searching, query, repeats)),
                primary: false,
                itemCount: results.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: rule),
                itemBuilder: (ctx, index) {
                  final row = results[index];
                  final key = row.course;
                  final local = draft.customized.contains(key);
                  final details = widget.data.courses[key]!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CheckboxListTile(
                        value: draft.takes(row),
                        onChanged: (value) => toggle(row, value!),
                        contentPadding: EdgeInsets.zero,
                        title: Text(row.title, style: type(15, weight: 800)),
                        subtitle: Text(
                          [
                            if (row.section != draft.section || row.optional)
                              [
                                row.section,
                                if (row.optional) row.kind,
                              ].join(' · '),
                            if (local)
                              'Edited on this device'
                            else
                              for (final r in details)
                                '${weekdays[r.day].substring(0, 3)} · ${Span(r.start, r.end).label} · ${r.room}',
                          ].join('\n'),
                          style: type(12, color: secondary, weight: 500),
                        ),
                      ),
                      if (local)
                        TextButton(
                          onPressed: () =>
                              setState(() => draft.customized.remove(key)),
                          child: const Text('Restore from sheet'),
                        ),
                    ],
                  );
                },
              ),
      ),
      gap(10),
      FilledButton(
        onPressed: () {
          draft.added.removeAll(missing);
          Navigator.pop(context, draft);
        },
        child: const Text('Save courses'),
      ),
    ]);
  }
}

class ScheduleCard extends StatelessWidget {
  const ScheduleCard(
    this.plan,
    this.person,
    this.catalog, {
    super.key,
    required this.busy,
    required this.report,
    required this.onSection,
    required this.onCourses,
    required this.onRefresh,
  });
  final Planner plan;
  final int person;
  final Catalog? catalog;
  final bool busy;
  final String report;
  final VoidCallback onSection, onCourses;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final link = plan.links[person];
    final date = link?.checked.toUtc().add(const Duration(hours: 5));
    final week = plan.entries
        .where((b) => !b.session && b.members.contains(person))
        .toList();
    final overlaps = week
        .where((b) => plan.conflict(b, editing: b) != null)
        .length;
    final canEdit =
        link != null &&
        catalog != null &&
        catalog!.source == link.source &&
        catalog!.term == link.term &&
        catalog!.sections.contains(link.section);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 12, 12),
      decoration: BoxDecoration(
        gradient: coverGradient,
        borderRadius: curve(22),
        boxShadow: lift,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_outlined, size: 21, color: latte),
              space(8),
              Expanded(
                child: Text(
                  link == null
                      ? 'FAST Islamabad'
                      : '${link.section}  ·  ${week.length} classes',
                  style: heading(21, color: paper),
                ),
              ),
              if (onRefresh != null)
                IconButton(
                  onPressed: busy ? null : onRefresh,
                  tooltip: 'Refresh sheet',
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: latte,
                    size: 21,
                  ),
                ),
            ],
          ),
          gap(6),
          Text(
            link == null
                ? 'Choose a section to fill the week from the university sheet.'
                : '${link.term}  ·  Checked ${dateLabel(date!)} at ${clock(minuteOfDay(date))} PKT',
            style: type(12, color: paper, weight: 600),
          ),
          if (busy) ...[gap(8), const LinearProgressIndicator(color: latte)],
          if (report.isNotEmpty) ...[
            gap(5),
            Text(report, style: type(12, color: swatches[1])),
          ],
          if (overlaps > 0) ...[
            gap(6),
            Text(
              'Timetable clash. Check your selected courses.',
              style: type(13, color: swatches[1]),
            ),
          ],
          gap(9),
          Wrap(
            spacing: 6,
            runSpacing: 3,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: latte,
                  foregroundColor: brown,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: catalog == null && busy ? null : onSection,
                child: Text(link == null ? 'Choose section' : 'Change section'),
              ),
              if (canEdit)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: paper,
                    side: const BorderSide(color: tan),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: onCourses,
                  child: const Text('Courses'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class FreeTimes extends StatelessWidget {
  const FreeTimes(this.p, this.person, {super.key});
  final Planner p;
  final int person;
  @override
  Widget build(BuildContext context) {
    final available = p.available(person, p.day);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: pressed,
        borderRadius: curve(18),
        border: Border.all(color: rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 17, color: accent),
              space(7),
              Expanded(
                child: Text(
                  'Free on ${weekdays[p.day]}',
                  style: type(14, weight: 800),
                ),
              ),
              Text(
                '8 AM – 6 PM PKT',
                style: type(11, weight: 600, color: secondary),
              ),
            ],
          ),
          gap(10),
          if (available.isEmpty)
            Text('No gaps between 8 AM and 6 PM', style: type(13, color: brown))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in available)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: paper,
                      borderRadius: curve(9),
                    ),
                    child: Text(
                      b.label,
                      style: type(13, color: brown, weight: 700),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
