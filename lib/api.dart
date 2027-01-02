import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiError implements Exception {
  final String message;
  final int? status;
  const ApiError(this.message, [this.status]);
  @override
  String toString() => message;
}

/// One client per login. Tokens are held in memory and never written to disk.
class CampusApi {
  static const pilotOrigin =
      'https://unisync-production-c5b564a6.up.railway.app';
  static const root = String.fromEnvironment(
    'UNISYNC_API',
    defaultValue: kIsWeb ? '/api' : '$pilotOrigin/api',
  );
  static const enabled = root != '';
  final http.Client client;
  final VoidCallback? onExpired;
  String? _session;
  String? handle;
  Timer? _expiry;
  bool get signedIn => _session != null;
  bool _closed = false;
  CampusApi({http.Client? client, this.onExpired})
    : client = client ?? http.Client();

  void close() {
    _closed = true;
    _expiry?.cancel();
    _session = null;
    handle = null;
    client.close();
  }

  void expire() {
    if (!signedIn) return;
    _expiry?.cancel();
    _session = null;
    handle = null;
    onExpired?.call();
  }

  Uri endpoint(String path) {
    if (!enabled) {
      throw const ApiError(
        'Set UNISYNC_API to the HTTPS address of your UniSync server.',
      );
    }
    final uri = Uri.base.resolve('$root/$path');
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            ['localhost', '127.0.0.1', '::1'].contains(uri.host))) {
      throw const ApiError('Open UniSync on its secure server to continue.');
    }
    return uri;
  }

  Future<http.Response> _request(http.Request request) async {
    if (_closed) throw const ApiError('Sign in again.');
    request.followRedirects = false;
    if (signedIn) request.headers['Authorization'] = 'Bearer $_session';
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 35));
    if (response.statusCode == 401) expire();
    return response;
  }

  // Only the same configured API can receive session credentials.
  Future<http.Response> timetable(String tab) =>
      _request(http.Request('GET', endpoint('timetable/$tab')));

  Future<Map<String, dynamic>> send(
    String path, {
    Object? data,
    Uint8List? image,
  }) async {
    final request = http.Request(
      data == null && image == null ? 'GET' : 'POST',
      endpoint(path),
    );
    if (image != null) {
      request.headers['Content-Type'] = 'application/octet-stream';
      request.bodyBytes = image;
    } else if (data != null) {
      request.headers['Content-Type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(data));
    }
    try {
      final response = await _request(request);
      final result =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode >= 300) {
        throw ApiError(
          result['detail'] is String
              ? result['detail']
              : 'Check the details and try again.',
          response.statusCode,
        );
      }
      return result;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw const ApiError(
        'Could not reach UniSync. Check your connection and try again.',
      );
    }
  }

  Future<Map<String, dynamic>> requestCode(String phone) async {
    // Keep the number on the phone until the server has SMS configured.
    final status = await send('auth/status');
    if (status['configured'] != true) {
      throw const ApiError(
        'SMS sign-in has not been set up on this server yet.',
      );
    }
    return send('auth/send', data: {'phone': phone});
  }

  /// A new account returns a short-lived, single-use profile setup ticket.
  Future<String?> verifyCode(String challenge, String code) async {
    final data = await send(
      'auth/verify',
      data: {'challenge': challenge, 'code': code},
    );
    if (data['ticket'] != null) return data['ticket'] as String;
    _accept(data);
    return null;
  }

  Future<void> chooseName(String ticket, String nickname) async {
    _accept(
      await send(
        'auth/profile',
        data: {'ticket': ticket, 'nickname': nickname},
      ),
    );
  }

  void _accept(Map<String, dynamic> data) {
    if (_closed) return;
    _session = data['token'] as String;
    handle = data['handle'] as String;
    _expiry?.cancel();
    _expiry = Timer(Duration(seconds: data['expires_in'] as int), expire);
  }

  Future<void> signOut() async {
    try {
      if (signedIn) {
        await send('logout', data: {}).timeout(const Duration(seconds: 6));
      }
    } catch (_) {
      // A disconnected phone must still be able to clear its session.
    } finally {
      expire();
    }
  }
}
