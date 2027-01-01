import 'dart:convert';

import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import 'catalog.dart';

const sheetId = String.fromEnvironment(
  'UNISYNC_SHEET_ID',
  defaultValue: '1vlTuotLw34fedME3gNQj09cZw-todVomxAiu5P1wZ6Q',
);
const sheetPage = 'https://docs.google.com/spreadsheets/d/$sheetId/htmlview';
const teachingDays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

final _slot = RegExp(
  r'(\d{1,2}):(\d\d)\s*(?:-|–|—|to)\s*(\d{1,2}):(\d\d)',
  caseSensitive: false,
);
final _label = RegExp(r'^BS\s+([A-Z]+)\s*\((20\d\d)\)', caseSensitive: false);
final _section = RegExp(
  r'\(([A-Z]{2,4})\s*-\s*([A-Z][12]?(?:\s*[&/,]\s*[A-Z][12]?)*)\)',
  caseSensitive: false,
);
final _venue = RegExp(
  r'\b(?:[A-D]-\d{3}|LRC|Audi,? Block-[A-D]|CY Lab|Mehran Lab-\d)\b',
  caseSensitive: false,
);

int _minutes(String h, String m, {bool evening = false}) {
  var hour = int.parse(h);
  final minute = int.parse(m);
  if (hour > 23 || minute > 59) {
    throw const FormatException('Unexpected class time');
  }
  if (hour < 8 || (evening && hour < 12)) hour += 12;
  return hour * 60 + minute;
}

(int, int)? _times(String value, {int? anchor}) {
  final m = _slot.firstMatch(value);
  if (m == null) return null;
  final start = _minutes(m[1]!, m[2]!, evening: (anchor ?? 0) >= 17 * 60);
  var end = _minutes(m[3]!, m[4]!, evening: start >= 12 * 60);
  final extended = RegExp(
    r'extended till\s*(\d+):(\d\d)',
    caseSensitive: false,
  ).firstMatch(value);
  if (extended != null) {
    end = _minutes(extended[1]!, extended[2]!, evening: start >= 12 * 60);
  }
  if (end <= start || end - start > 360) return null;
  return (start, end);
}

String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
Map<int, String> dailyTabs(String index) {
  final tabs = <int, String>{};
  final entry = RegExp(
    r'items\.push\(\{name:\s*"([^"]+)",\s*pageUrl:\s*"[^"]+",\s*gid:\s*"(\d+)"',
  );
  for (final m in entry.allMatches(index)) {
    final day = teachingDays.indexWhere(
      (s) => s.toLowerCase() == m[1]!.trim().toLowerCase(),
    );
    if (day >= 0) tabs[day] = m[2]!;
  }
  if (![0, 1, 2, 3, 4].every(tabs.containsKey)) {
    throw const FormatException(
      'Missing weekday tabs. Check the university sheet.',
    );
  }
  return tabs;
}

List<Lecture> parseDay(String page, int day) {
  final doc = html.parse(page);
  final styles = doc.querySelectorAll('style').map((n) => n.text).join();
  final colors = <String, String>{
    for (final rule in RegExp(
      r'\.(s\d+)\s*\{[^}]*?background-color:\s*(#[a-fA-F\d]{6})',
    ).allMatches(styles))
      rule[1]!: rule[2]!.toLowerCase(),
  };
  final legend = <String, (String, String)>{};
  final repeats = <String>{};
  final slots = <int, (int, int)>{};
  final roomColumns = <int>{};
  final result = <Lecture>[];
  final seen = <String>{};
  bool hasDay = false;
  // A merged prayer break on Friday occupies three columns across many rows.
  final blockedUntil = <int, int>{};
  for (final (row, tr) in doc.querySelectorAll('tr').indexed) {
    var col = 0;
    final cells = <(int, int, String, String)>[];
    for (final td in tr.children) {
      if (td.localName != 'td' || td.classes.contains('freezebar-cell')) {
        continue;
      }
      final width = int.tryParse(td.attributes['colspan'] ?? '') ?? 1;
      while ((blockedUntil[col] ?? 0) > row) {
        col++;
      }
      final height = int.tryParse(td.attributes['rowspan'] ?? '') ?? 1;
      if (width < 1 || width > 1000 || height < 1 || height > 10000) {
        throw const FormatException('Invalid merged cell');
      }
      if (height > 1) {
        for (int i = col; i < col + width; i++) {
          blockedUntil[i] = row + height;
        }
      }
      final text = _clean(td.text);
      final color =
          colors[td.classes.where(colors.containsKey).firstOrNull] ?? '';
      if (text.isNotEmpty) cells.add((col, width, text, color));
      col += width;
    }
    if (cells.isEmpty) continue;
    final heading = cells.first.$3;
    if (heading.toLowerCase().startsWith(teachingDays[day].toLowerCase())) {
      hasDay = true;
    }
    if (RegExp(
          r'^(Room(\s*/\s*Time)?|Lab)$',
          caseSensitive: false,
        ).hasMatch(heading) &&
        cells.any((c) => _slot.hasMatch(c.$3))) {
      slots.clear();
      roomColumns.clear();
      for (final (column, width, text, _) in cells) {
        if (RegExp(r'^(Room|Lab)', caseSensitive: false).hasMatch(text)) {
          roomColumns.add(column);
        }
        final slot = _times(text, anchor: slots.values.lastOrNull?.$2);
        if (slot != null) {
          for (int i = column; i < column + width; i++) {
            slots[i] = slot;
          }
        }
      }
      continue;
    }
    if (slots.isEmpty) {
      for (final (_, _, text, color) in cells) {
        if (color.isEmpty) continue;
        final m = _label.firstMatch(text);
        if (m != null) legend[color] = (m[2]!, m[1]!.toUpperCase());
        if (text.toLowerCase().contains('repeat courses')) repeats.add(color);
      }
      continue;
    }
    String room = '';
    for (final (column, width, text, color) in cells) {
      if (roomColumns.contains(column)) {
        room = RegExp(r'\([A-D]-\d{3}$').hasMatch(text) ? '$text)' : text;
        continue;
      }
      final cohort = legend[color];
      final repeat = repeats.contains(color);
      if (room.isEmpty ||
          (cohort == null && !repeat) ||
          RegExp(
            r'\b(completed|cancelled|canceled)\b|^rese(?:r)?ved',
            caseSensitive: false,
          ).hasMatch(text)) {
        continue;
      }
      final base = slots[column];
      final custom = _times(text, anchor: base?.$1);
      if (custom == null && base == null) continue;
      final start = custom?.$1 ?? base!.$1;
      final end = custom?.$2 ?? slots[column + width - 1]?.$2 ?? base!.$2;
      if (start >= end) continue;
      final match = _section.firstMatch(text.toUpperCase());
      final paren = RegExp(r'\(([^)]+)\)').firstMatch(text);
      final title = _clean(
        text.substring(
          0,
          match?.start ??
              paren?.start ??
              _slot.firstMatch(text)?.start ??
              text.length,
        ),
      );
      if (title.isEmpty ||
          title.length > 60 ||
          title.startsWith('Extended till')) {
        continue;
      }
      final note = text.substring(match?.end ?? paren?.end ?? text.length);
      final actualRoom = _venue.firstMatch(note)?[0] ?? room;
      final rescheduled = RegExp(
        r'\bReSch\b',
        caseSensitive: false,
      ).hasMatch(text);
      final tutorial = RegExp(
        r'\btutorial\b',
        caseSensitive: false,
      ).hasMatch(text);
      void add(String section, String kind) {
        final id = '$section|$title|$start|$end|$actualRoom|$kind';
        if (seen.add(id)) {
          result.add(
            Lecture(section, title, actualRoom, day, start, end, kind: kind),
          );
        }
      }

      if (repeat) {
        final tag = paren?[1] ?? 'Open';
        final normalized = tag.replaceFirstMapped(
          RegExp(r'^(.+),\s*(\d\d)$'),
          (m) => '20${m[2]} ${m[1]}',
        );
        add(normalized, rescheduled ? 'Repeat · check date' : 'Repeat');
      } else if (match != null && match[1] == cohort!.$2) {
        final kind = rescheduled
            ? 'Check date'
            : tutorial
            ? 'Tutorial'
            : '';
        for (final section in match[2]!.split(RegExp(r'\s*[&/,]\s*'))) {
          add('${cohort.$1} ${cohort.$2}-$section', kind);
        }
      } else if (cohort != null &&
          (paren?[1] == cohort.$2 || paren == null) &&
          !RegExp(r'^[A-D]-\d{3}$').hasMatch(title)) {
        add('${cohort.$1} ${cohort.$2}', 'Optional');
      }
    }
  }
  if (!hasDay || legend.isEmpty || result.isEmpty) {
    throw FormatException('Cannot read ${teachingDays[day]} timetable');
  }
  return result;
}

Catalog parseSheet(String index, Map<int, String> pages) {
  final tabs = dailyTabs(index);
  final term = RegExp(
    r'(Spring|Fall|Summer)[\s-]*(20\d\d)',
    caseSensitive: false,
  ).firstMatch(index);
  if (term == null) throw const FormatException('Missing timetable term');
  final rows = <Lecture>[];
  for (final day in tabs.keys) {
    if (!pages.containsKey(day)) {
      throw const FormatException('Incomplete timetable');
    }
    rows.addAll(parseDay(pages[day]!, day));
  }
  return Catalog(
    sheetId,
    '${term[1]} ${term[2]}',
    DateTime.now().toUtc(),
    rows,
  );
}

/// Phones fetch public view-only tabs directly. Web uses a same-origin proxy.
Future<Catalog> downloadSheet(
  http.Client client, {
  Future<http.Response> Function(String)? authenticated,
}) async {
  Future<String> fetch(String? gid) async {
    final uri = Uri.parse(
      gid == null ? sheetPage : '$sheetPage/sheet?headers=true&gid=$gid',
    );
    final r =
        await (authenticated != null
                ? authenticated(gid ?? "index")
                : client.get(uri))
            .timeout(const Duration(seconds: 25));
    if (r.statusCode != 200 || r.bodyBytes.length > 2000000) {
      throw const FormatException('University sheet unavailable');
    }
    return utf8.decode(r.bodyBytes);
  }

  final index = await fetch(null);
  final tabs = dailyTabs(index);
  final pages = <int, String>{};
  // Leave browser connections free for chats, saves and sign-out.
  final remaining = tabs.entries.iterator;
  Future<void> worker() async {
    while (remaining.moveNext()) {
      final day = remaining.current;
      pages[day.key] = await fetch(day.value);
    }
  }

  await Future.wait(List.generate(3, (_) => worker()));
  return parseSheet(index, pages);
}
