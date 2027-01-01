import 'planner.dart';

/// An import is provisional. Callers must resolve all issues before saving it.
class ImportedRow {
  final String source;
  final Booking? booking;
  final String? issue;
  ImportedRow(this.source, {this.booking, this.issue});
}

// Expect one day and one explicit time range, on either side of the course.
final _day = RegExp(
  r'\b(mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\b',
  caseSensitive: false,
);
final _range = RegExp(
  r'\b(\d{1,2}):(\d{2})\s*(am|pm)?\s*(?:[-–—]|to)\s*(\d{1,2}):(\d{2})\s*(am|pm)?\b',
  caseSensitive: false,
);

int? _minutes(RegExpMatch m, int index) {
  final hour = int.parse(m[index]!);
  final min = int.parse(m[index + 1]!);
  final marker = m[index + 2]?.toLowerCase();
  if (min > 59 || hour > 23) return null;
  if (marker == null) return hour * 60 + min;
  if (hour > 12 || hour == 0) return null;
  return (hour % 12 + (marker == 'pm' ? 12 : 0)) * 60 + min;
}

List<ImportedRow> reviewClasses(String input, Planner planner, int member) {
  final accepted = <Booking>[];
  ImportedRow parse(String raw) {
    ImportedRow issue(String problem) => ImportedRow(raw, issue: problem);
    final line = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final days = _day.allMatches(line).toList();
    final ranges = _range.allMatches(line).toList();
    if (days.length != 1 || ranges.length != 1) {
      return issue('Use one weekday and one time range per line.');
    }
    final dayName = days.single[0]!.substring(0, 3).toLowerCase();
    final day = weekdays.indexWhere((v) => v.toLowerCase().startsWith(dayName));
    final times = ranges.single;
    final start = _minutes(times, 1);
    final end = _minutes(times, 4);
    if ((times[3] == null) != (times[6] == null)) {
      return issue('Add AM or PM to both times, or use 24-hour times.');
    }
    if (start == null || end == null || start >= end) {
      return issue('Check the start and end times.');
    }
    final parts = line
        .replaceFirst(_day, '')
        .replaceFirst(_range, '')
        .replaceAll(RegExp(r'^[\s,|:;]+|[\s,|:;]+$'), '')
        .split('|')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty || parts.first.length > 60) {
      return issue('Add a course name up to 60 characters.');
    }
    if (parts.length > 2 || parts.last.length > 70) {
      return issue('Place one optional room after | (up to 70 characters).');
    }
    final booking = Booking(
      parts.first,
      parts.length == 2 ? parts.last : '',
      day,
      start,
      end,
      [member],
    );
    final conflict = planner.conflict(booking);
    if (conflict != null) {
      return issue('Clashes with ${conflict.title} at ${conflict.label}.');
    }
    for (final other in accepted) {
      if (other.day == day && other.overlaps(booking)) {
        return issue('Clashes with ${other.title} in this import.');
      }
    }
    accepted.add(booking);
    return ImportedRow(raw, booking: booking);
  }

  return input
      .split(RegExp(r'[\r\n]+'))
      .where((s) => s.trim().isNotEmpty)
      .map(parse)
      .toList();
}
