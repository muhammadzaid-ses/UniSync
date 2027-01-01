import 'dart:convert';

import 'academics.dart';
import 'catalog.dart';

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const morning = 8 * 60;
const evening = 18 * 60;

String clock(int mins, {bool suffix = true}) {
  final hour = (mins ~/ 60) % 12;
  final minute = (mins % 60).toString().padLeft(2, '0');
  return '${hour == 0 ? 12 : hour}:$minute${suffix ? (mins < 720 ? " AM" : " PM") : ""}';
}

String lengthLabel(int mins) {
  if (mins < 60) return '$mins min';
  final hours = mins ~/ 60;
  return '${hours}h${mins % 60 > 0 ? " ${mins % 60}m" : ""}';
}

class Span {
  final int start, end;
  const Span(this.start, this.end);
  int get minutes => end - start;
  bool overlaps(Span other) => start < other.end && end > other.start;
  String get label =>
      '${clock(start, suffix: start < 720 && end >= 720)} – ${clock(end)}';
}

class Booking extends Span {
  final String title, room;
  final int day;
  final List<int> members;
  final bool session;
  final String? course;
  const Booking(
    this.title,
    this.room,
    this.day,
    int start,
    int end,
    this.members, {
    this.session = false,
    this.course,
  }) : super(start, end);
  Map<String, dynamic> toJson() => {
    'title': title,
    'room': room,
    'day': day,
    'start': start,
    'end': end,
    'members': members,
    'session': session,
    if (course != null) 'course': course,
  };
  factory Booking.fromJson(Map<String, dynamic> j) => Booking(
    j['title'],
    j['room'],
    j['day'],
    j['start'],
    j['end'],
    List<int>.from(j['members']),
    session: j['session'],
    course: j['course'],
  );
}

/// All times are local wall-clock minutes. Intervals are half-open, so a
/// class ending at noon and a meeting starting at noon do not conflict.
List<Span> openings(
  Iterable<Span> busy,
  int minimum, {
  int from = morning,
  int until = evening,
}) {
  if (minimum <= 0 || from >= until) {
    throw ArgumentError('Invalid search range');
  }
  final sorted =
      busy
          .where((b) => b.end > from && b.start < until && b.end > b.start)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  final free = <Span>[];
  var cursor = from;
  for (final block in sorted) {
    if (block.start - cursor >= minimum) free.add(Span(cursor, block.start));
    if (block.end > cursor) cursor = block.end;
    if (cursor >= until) break;
  }
  if (until - cursor >= minimum) free.add(Span(cursor, until));
  return free;
}

class Planner {
  final Map<int, String> names;
  final List<Booking> entries;
  final Set<int> selected;
  final links = <int, SectionLink>{};
  final bool demo;
  final Academics study;
  int day, minimum;
  Planner(
    this.names,
    this.entries,
    this.selected, {
    this.day = 0,
    this.minimum = 60,
    this.demo = false,
    Academics? study,
  }) : study = study ?? Academics();

  factory Planner.empty(String name) => Planner({0: name}, [], {0});
  factory Planner.example() {
    final p = Planner(
      {0: 'Zaid', 1: 'Hira', 2: 'Ali', 3: 'Noor'},
      [],
      {0, 1, 2, 3},
      demo: true,
      study: Academics.example(),
    );
    void add(
      int id,
      int day,
      int start,
      int duration,
      String subject,
      String room,
    ) {
      p.entries.add(Booking(subject, room, day, start, start + duration, [id]));
    }

    for (final day in [0, 2]) {
      add(0, day, 480, 90, 'Data Structures', 'C-301');
      add(0, day, 780, 90, 'Linear Algebra', 'A-203');
      add(1, day, 540, 90, 'Database Systems', 'B-204');
      add(1, day, 960, 90, 'Networks', 'A-102');
      add(2, day, 600, 90, 'Software Design', 'A-205');
      add(2, day, 840, 60, 'Statistics', 'C-205');
      add(3, day, 510, 90, 'Operating Systems', 'C-302');
      add(3, day, 990, 90, 'Programming Lab', 'Lab 4');
    }
    add(0, 2, 900, 90, 'DSA Lab', 'Lab 3');
    for (final day in [1, 3]) {
      add(0, day, 570, 90, 'Computer Architecture', 'B-104');
      add(0, day, 840, 90, 'Software Engineering', 'A-302');
      add(1, day, 480, 90, 'Probability', 'B-101');
      add(1, day, 780, 90, 'Web Development', 'C-201');
      add(2, day, 600, 120, 'Systems Lab', 'Lab 2');
      add(3, day, 480, 60, 'Technical Writing', 'A-103');
      add(3, day, 930, 60, 'Discrete Maths', 'B-203');
    }
    add(1, 1, 990, 90, 'Society meeting', 'Auditorium');
    add(0, 4, 540, 120, 'Architecture Lab', 'Lab 5');
    add(1, 4, 660, 60, 'English', 'C-203');
    add(2, 4, 840, 90, 'Algorithms', 'A-105');
    add(3, 4, 900, 120, 'Networks Lab', 'Lab 1');
    return p;
  }

  List<Booking> forMember(int id, int day) =>
      entries.where((b) => b.day == day && b.members.contains(id)).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  List<Span> free(int day) => openings(
    entries.where((b) => b.day == day && b.members.any(selected.contains)),
    minimum,
  );
  Booking? conflict(Booking candidate, {Booking? editing}) {
    for (final b in entries) {
      if (b != editing &&
          b.day == candidate.day &&
          b.members.any(candidate.members.contains) &&
          b.overlaps(candidate)) {
        return b;
      }
    }
    return null;
  }

  /// Allocate distinct personal study suggestions in deadline order.
  /// These are previews only and never block the recurring timetable.
  Map<Deadline, DateTime> suggestions(DateTime now) {
    final dates =
        study.deadlines.where((d) => !d.done && d.due.isAfter(now)).toList()
          ..sort((a, b) => a.due.compareTo(b.due));
    final suggestions = <Deadline, DateTime>{};
    for (int offset = 0; offset < 7 && dates.isNotEmpty; offset++) {
      final date = midnight(now).add(Duration(days: offset));
      final from = offset == 0
          ? ((minuteOfDay(now) +
                        (now.second > 0 || now.millisecond > 0 ? 1 : 0) +
                        14) ~/
                    15 *
                    15)
                .clamp(morning, evening)
          : morning;
      if (from >= evening) continue;
      final gaps = openings(forMember(0, date.weekday - 1), 45, from: from);
      for (final gap in gaps) {
        for (
          int start = gap.start;
          start + 45 <= gap.end && dates.isNotEmpty;
          start += 45
        ) {
          final time = date.add(Duration(minutes: start));
          final end = time.add(const Duration(minutes: 45));
          dates.removeWhere((item) => item.due.isBefore(end));
          if (dates.isNotEmpty) suggestions[dates.removeAt(0)] = time;
        }
      }
    }
    return suggestions;
  }

  /// Personal availability never includes another person's private entries.
  List<Span> available(int id, int weekday) =>
      openings(forMember(id, weekday), 1);
  bool hasClasses(int id) =>
      entries.any((b) => !b.session && b.members.contains(id));
  bool hasWeek(int id) => links.containsKey(id) || hasClasses(id);

  // Editing a course creates a local version. Only that course stops following
  // the sheet. This avoids duplicate meetings when its day or room changes.
  void revise(Booking old, Booking? replacement) {
    if (!entries.remove(old)) return;
    if (old.course != null) {
      links[old.members.single]?.customized.add(old.course!);
    }
    if (replacement != null) {
      entries.add(
        Booking(
          replacement.title,
          replacement.room,
          replacement.day,
          replacement.start,
          replacement.end,
          replacement.members,
          session: replacement.session,
          course: old.course,
        ),
      );
    }
  }

  /// Swap only this person's imported classes, retaining personal entries,
  /// edited courses, and meetings with other people. Validate before writing.
  bool applySection(int id, SectionLink link, Catalog catalog) {
    if (!names.containsKey(id) ||
        link.source != catalog.source ||
        link.term != catalog.term ||
        !catalog.sections.contains(link.section)) {
      return false;
    }
    final keep = link.customized;
    final incoming = [
      for (final row in catalog.rows)
        if (link.takes(row) && !keep.contains(row.course))
          Booking(row.title, row.room, row.day, row.start, row.end, [
            id,
          ], course: row.course),
    ];
    entries.removeWhere(
      (b) =>
          b.course != null &&
          b.members.contains(id) &&
          !keep.contains(b.course),
    );
    entries.addAll(incoming);
    link.checked = catalog.fetched;
    links[id] = link;
    return true;
  }

  List<int> syncCatalog(Catalog catalog) {
    final stale = <int>[];
    for (final id in links.keys.toList()) {
      final link = links[id]!;
      if (catalog.fetched.isBefore(link.checked)) continue;
      if (link.added.any(
            (key) =>
                !catalog.courses.containsKey(key) &&
                !link.customized.contains(key),
          ) ||
          !applySection(id, link, catalog)) {
        stale.add(id);
      }
    }
    return stale;
  }

  void compareWith(int id) {
    selected
      ..clear()
      ..add(0)
      ..add(id);
  }

  int addPerson(String name) {
    final id = names.keys.reduce((a, b) => a > b ? a : b) + 1;
    names[id] = name;
    selected.add(id);
    return id;
  }

  void removePerson(int id) {
    if (id == 0) return;
    names.remove(id);
    links.remove(id);
    selected.remove(id);
    // Retain group sessions for the remaining participants.
    for (final b in List.of(entries)) {
      if (!b.members.contains(id)) continue;
      entries.remove(b);
      final others = b.members.where((m) => m != id).toList();
      if (others.isNotEmpty) {
        entries.add(
          Booking(
            b.title,
            b.room,
            b.day,
            b.start,
            b.end,
            others,
            session: b.session,
          ),
        );
      }
    }
  }

  String invite(Booking b) => [
    b.title,
    'Every ${weekdays[b.day]} · ${b.label} (Pakistan time)',
    if (b.room.isNotEmpty) b.room,
    'Planned with UniSync',
  ].join('\n');

  String encode() => jsonEncode({
    'names': names.map((k, v) => MapEntry(k.toString(), v)),
    'entries': entries,
    'selected': selected.toList(),
    'day': day,
    'minimum': minimum,
    'demo': demo,
    'study': study,
    'links': links.map((k, v) => MapEntry(k.toString(), v)),
  });
  factory Planner.decode(String data) {
    final j = jsonDecode(data) as Map<String, dynamic>;
    final names = Map<String, String>.from(j['names'])
        .map((k, v) => MapEntry(int.parse(k), v));
    final plan = Planner(
      names,
      [for (final b in j['entries']) Booking.fromJson(b)],
      Set<int>.from(j['selected']),
      day: j['day'],
      minimum: j['minimum'],
      demo: j['demo'],
      study: Academics.fromJson(j['study']),
    );
    for (final entry in (j['links'] as Map<String, dynamic>? ?? {}).entries) {
      plan.links[int.parse(entry.key)] = SectionLink.fromJson(entry.value);
    }
    if (!names.keys.toSet().containsAll(plan.links.keys) ||
        !names.containsKey(0) ||
        !plan.selected.contains(0) ||
        !names.keys.toSet().containsAll(plan.selected) ||
        plan.day < 0 ||
        plan.day > 6 ||
        ![30, 45, 60, 90, 120].contains(plan.minimum) ||
        plan.entries.any(
          (b) =>
              b.day < 0 ||
              b.day > 6 ||
              b.start >= b.end ||
              b.start < 0 ||
              b.end > 1440 ||
              b.members.isEmpty ||
              (b.course != null &&
                  (b.session ||
                      b.members.length != 1 ||
                      !plan.links.containsKey(b.members.first))) ||
              !names.keys.toSet().containsAll(b.members),
        )) {
      throw const FormatException('Invalid planner data');
    }
    return plan;
  }
}
