/// The section is a cohort, not a student's identity. For example 2025 SE-A.
class Lecture {
  final String section, title, room, kind;
  final int day, start, end;
  const Lecture(
    this.section,
    this.title,
    this.room,
    this.day,
    this.start,
    this.end, {
    this.kind = '',
  });
  String get course => '$section|${title.trim().toLowerCase()}|$kind';
  bool get optional => kind.isNotEmpty;
  bool belongsTo(String selected) =>
      !optional &&
      (selected == section ||
          (RegExp(r'-[A-Z][12]$').hasMatch(selected) &&
              selected.substring(0, selected.length - 1) == section));
  List<Object> toJson() => [section, title, room, day, start, end, kind];
  factory Lecture.fromJson(List<dynamic> x) {
    final row = Lecture(x[0], x[1], x[2], x[3], x[4], x[5], kind: x[6]);
    if (row.day < 0 ||
        row.day > 6 ||
        row.start < 0 ||
        row.start >= row.end ||
        row.end >= 1440 ||
        row.title.isEmpty ||
        row.section.isEmpty ||
        row.room.isEmpty) {
      throw const FormatException('Invalid class in timetable');
    }
    return row;
  }
}

class Catalog {
  final String source, term;
  final DateTime fetched;
  final List<Lecture> rows;
  Catalog(this.source, this.term, this.fetched, this.rows) {
    rows.sort((a, b) {
      final day = a.day.compareTo(b.day);
      if (day != 0) return day;
      final time = a.start.compareTo(b.start);
      if (time != 0) return time;
      return a.course.compareTo(b.course);
    });
  }
  late final List<String> sections = _sections();
  late final Map<String, List<Lecture>> courses = _courses();
  Map<String, List<Lecture>> _courses() {
    final result = <String, List<Lecture>>{};
    for (final row in rows) {
      (result[row.course] ??= []).add(row);
    }
    return result;
  }

  List<String> _sections() {
    final names = rows.where((r) => !r.optional).map((r) => r.section).toSet();
    // Split labs (A1/A2) share their parent section's lectures.
    final parents = names
        .where((s) => RegExp(r'-[A-Z][12]$').hasMatch(s))
        .map((s) => s.substring(0, s.length - 1))
        .toSet();
    return names.difference(parents).toList()..sort((a, b) {
      final year = b.split(' ').first.compareTo(a.split(' ').first);
      return year != 0 ? year : a.compareTo(b);
    });
  }

  Map<String, dynamic> toJson() => {
    'source': source,
    'term': term,
    'fetched': fetched.toUtc().toIso8601String(),
    'rows': rows,
  };
  factory Catalog.fromJson(Map<String, dynamic> j) => Catalog(
    j['source'],
    j['term'],
    DateTime.parse(j['fetched']),
    [for (final r in j['rows']) Lecture.fromJson(r)],
  );
}

/// The sheet stays read-only. Per-person choices are saved in the account planner.
class SectionLink {
  final String source, section;
  final Set<String> dropped, added, customized;
  DateTime checked;
  String term;
  SectionLink(
    this.source,
    this.section,
    this.term,
    this.checked, {
    Set<String>? dropped,
    Set<String>? added,
    Set<String>? customized,
  }) : dropped = dropped ?? {},
       added = added ?? {},
       customized = customized ?? {};
  SectionLink copy() => SectionLink(
    source,
    section,
    term,
    checked,
    dropped: {...dropped},
    added: {...added},
    customized: {...customized},
  );
  bool takes(Lecture row) =>
      (row.belongsTo(section) && !dropped.contains(row.course)) ||
      added.contains(row.course);
  Map<String, dynamic> toJson() => {
    'source': source,
    'section': section,
    'term': term,
    'checked': checked.toIso8601String(),
    'dropped': dropped.toList(),
    'added': added.toList(),
    'customized': customized.toList(),
  };
  factory SectionLink.fromJson(Map<String, dynamic> j) => SectionLink(
    j['source'],
    j['section'],
    j['term'],
    DateTime.parse(j['checked']),
    dropped: Set<String>.from(j['dropped']),
    added: Set<String>.from(j['added']),
    customized: Set<String>.from(j['customized']),
  );
}
