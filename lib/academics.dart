import 'dart:math';

/// UTC fields represent the campus wall clock, independent of device timezone.
DateTime campusNow() => DateTime.now().toUtc().add(const Duration(hours: 5));
DateTime midnight(DateTime time) =>
    DateTime.utc(time.year, time.month, time.day);
int minuteOfDay(DateTime time) => time.hour * 60 + time.minute;

String dateLabel(DateTime day) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}

class Deadline {
  final String name;
  final DateTime due;
  final bool exam;
  bool done;
  Deadline(this.name, this.due, {this.exam = false, this.done = false});
  Map<String, dynamic> toJson() => {
    'name': name,
    'due': due.toIso8601String(),
    'exam': exam,
    'done': done,
  };
  factory Deadline.fromJson(Map<String, dynamic> j) => Deadline(
    j['name'],
    DateTime.parse(j['due']),
    exam: j['exam'],
    done: j['done'],
  );
}

class Course {
  final String name;
  final int credits, target;
  final double? points;
  int present, total;
  Course(
    this.name,
    this.credits,
    this.target,
    this.points,
    this.present,
    this.total,
  );

  /// Exact integer comparisons avoid rounding a borderline percentage up.
  int get needed {
    final deficit = target * total - 100 * present;
    return max(0, (deficit / (100 - target)).ceil());
  }

  int get buffer => max(0, (100 * present) ~/ target - total);
  double get attendance => total == 0 ? 0 : present / total;
  String get advice {
    if (total == 0) return 'No classes logged';
    if (needed > 0) return 'Attend the next $needed to reach $target%.';
    if (buffer == 0) return 'On target. Attend the next class.';
    return 'Up to $buffer more ${buffer == 1 ? "absence" : "absences"} at $target%.';
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'credits': credits,
    'target': target,
    'points': points,
    'present': present,
    'total': total,
  };
  factory Course.fromJson(Map<String, dynamic> j) {
    final c = Course(
      j['name'],
      j['credits'],
      j['target'],
      (j['points'] as num?)?.toDouble(),
      j['present'],
      j['total'],
    );
    if (c.name.trim().isEmpty ||
        c.target < 1 ||
        c.target >= 100 ||
        c.credits < 1 ||
        c.present < 0 ||
        c.present > c.total ||
        (c.points != null && (c.points! < 0 || !c.points!.isFinite))) {
      throw const FormatException('Invalid course');
    }
    return c;
  }
}

class Academics {
  final List<Deadline> deadlines = [];
  final List<Course> courses = [];
  double scale = 4;
  double? get gpa {
    double sum = 0;
    int credits = 0;
    for (final c in courses) {
      if (c.points == null) continue;
      sum += c.points! * c.credits;
      credits += c.credits;
    }
    return credits == 0 ? null : sum / credits;
  }

  Academics();
  factory Academics.example() {
    final a = Academics();
    a.courses.addAll([
      Course('Data Structures', 3, 80, 3.67, 18, 20),
      Course('Linear Algebra', 3, 80, 3.33, 15, 20),
      Course('Software Engineering', 2, 75, null, 13, 16),
    ]);
    final date = midnight(campusNow());
    a.deadlines.addAll([
      Deadline(
        'AVL tree implementation',
        date.add(const Duration(days: 2, hours: 17)),
      ),
      Deadline(
        'Linear Algebra midterm',
        date.add(const Duration(days: 5, hours: 9)),
        exam: true,
      ),
    ]);
    return a;
  }
  Map<String, dynamic> toJson() => {
    'courses': courses,
    'deadlines': deadlines,
    'scale': scale,
  };
  factory Academics.fromJson(Map<String, dynamic>? j) {
    final a = Academics();
    if (j == null) return a;
    a.scale = (j['scale'] as num).toDouble();
    a.deadlines.addAll([
      for (final row in j['deadlines']) Deadline.fromJson(row),
    ]);
    a.courses.addAll([for (final row in j['courses']) Course.fromJson(row)]);
    if (a.scale <= 0 ||
        !a.scale.isFinite ||
        a.courses.any((c) => (c.points ?? 0) > a.scale)) {
      throw const FormatException('Invalid grading scale');
    }
    return a;
  }
}
