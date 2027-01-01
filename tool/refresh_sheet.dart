import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:unisync/fast_sheet.dart';

Future<void> main(List<String> args) async {
  final client = http.Client();
  try {
    final catalog = await downloadSheet(
      client,
      proxy: args.isEmpty ? null : Uri.parse(args.first),
    );
    final out = File('assets/schedules/timetable.json');
    await File('${out.path}.tmp').writeAsString(jsonEncode(catalog));
    await File('${out.path}.tmp').rename(out.path);
    stdout.writeln(
      '${catalog.term} · ${catalog.sections.length} sections · ${catalog.rows.length} meetings',
    );
  } finally {
    client.close();
  }
}
