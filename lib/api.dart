import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class ApiError implements Exception {
  final String message;
  const ApiError(this.message);
  @override
  String toString() => message;
}

/// Optional server. Standalone builds make no API calls.
class CampusApi {
  static const root = String.fromEnvironment('UNISYNC_API');
  static const enabled = root != '';
  final http.Client client;
  String? _session;
  bool get signedIn => _session != null;
  CampusApi({http.Client? client}) : client = client ?? http.Client();
  void close() => client.close();

  Future<Map<String, dynamic>> send(
    String path, {
    Object? data,
    Uint8List? image,
  }) async {
    if (!enabled) throw const ApiError('This build runs offline.');
    final uri = Uri.base.resolve('$root/$path');
    if (uri.scheme != 'https' &&
        !['localhost', '127.0.0.1', '::1'].contains(uri.host)) {
      throw const ApiError(
        'Configure an HTTPS server or a local development server.',
      );
    }
    final request = http.Request(
      data == null && image == null ? 'GET' : 'POST',
      uri,
    )..followRedirects = false;
    if (_session != null) request.headers['Authorization'] = 'Bearer $_session';
    if (image != null) {
      request.headers['Content-Type'] = 'application/octet-stream';
      request.bodyBytes = image;
    } else if (data != null) {
      request.headers['Content-Type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(data));
    }
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 40));
      final result =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode == 401) _session = null;
      if (response.statusCode >= 300) {
        throw ApiError(
          result['detail'] is String
              ? result['detail']
              : 'Check the details and try again.',
        );
      }
      return result;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw const ApiError(
        'Could not reach the campus server. Check your connection and try again.',
      );
    }
  }

  Future<void> signIn(String handle, String password, bool create) async {
    final result = await send(
      create ? 'register' : 'login',
      data: {'handle': handle, 'password': password},
    );
    _session = result['token'] as String;
  }

  Future<void> signOut() async {
    try {
      await send('logout', data: {});
    } finally {
      _session = null;
    }
  }
}
