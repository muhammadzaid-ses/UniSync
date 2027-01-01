import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'catalog.dart';
import 'fast_sheet.dart';

const _cacheKey = 'pk.unisync.sheet.$sheetId';
Future<Catalog> _nativeDownload(String unused) async {
  final client = http.Client();
  try {
    return await downloadSheet(client);
  } finally {
    client.close();
  }
}

class SheetService {
  final CampusApi? api;
  SheetService([this.api]);
  bool get online => !kIsWeb || CampusApi.enabled;
  Future<Catalog?> cached() async {
    Catalog? latest;
    for (final read in <Future<String?> Function()>[
      () async {
        const path = 'assets/schedules/timetable.json';
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        if (!manifest.listAssets().contains(path)) return null;
        return rootBundle.loadString(path);
      },
      () => SharedPreferencesAsync().getString(_cacheKey),
    ]) {
      try {
        final text = await read();
        if (text == null || text == '{}' || text.trim() == '{}') continue;
        final data = Catalog.fromJson(jsonDecode(text));
        if (data.source == sheetId &&
            data.sections.isNotEmpty &&
            (latest == null || data.fetched.isAfter(latest.fetched))) {
          latest = data;
        }
      } catch (_) {
        /* Fall back to another copy or a fresh download. */
      }
    }
    return latest;
  }

  Future<Catalog> fetch() async {
    final Catalog data;
    if (!kIsWeb) {
      data = await compute(_nativeDownload, '');
    } else {
      if (!online) throw const FormatException('Offline build');
      final client = http.Client();
      try {
        data = await downloadSheet(client, authenticated: api!.timetable);
      } finally {
        client.close();
      }
    }
    return data;
  }

  // Cache only after the planner has checked the new sheet for missing days.
  Future<void> store(Catalog data) async {
    try {
      await SharedPreferencesAsync().setString(_cacheKey, jsonEncode(data));
    } catch (_) {
      /* The selected timetable is persisted with the planner too. */
    }
  }
}
