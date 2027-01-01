import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'planner.dart';

/// A revision belongs to one verified account. Serial writes keep the newest
/// snapshot in memory while the server is saving an earlier edit.
class AccountPlanner extends ChangeNotifier {
  final CampusApi api;
  final Planner initial;
  int revision;
  String? _pending, _saved;
  Future<void>? _saving;
  bool _closed = false;
  bool conflict = false;
  String? problem;
  Timer? _timer;
  AccountPlanner._(this.api, this.initial, this.revision) {
    _saved = initial.encode();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => check());
  }

  static Future<AccountPlanner> load(CampusApi api) async {
    final result = await api.send('planner');
    if (result['handle'] != api.handle || !api.signedIn) {
      throw const ApiError('Sign in again.');
    }
    final plan = result['snapshot'] == null
        ? Planner.empty(api.handle!)
        : Planner.decode(result['snapshot']);
    if (plan.names[0] != api.handle) {
      throw const ApiError('Incorrect account for this planner.');
    }
    return AccountPlanner._(api, plan, result['revision']);
  }

  Future<void> check() async {
    if (_closed || !api.signedIn || _saving != null || conflict) return;
    if (_pending != null) {
      await flush();
      return;
    }
    final current = revision;
    try {
      final data = await api.send('planner?since=$current');
      if (_closed ||
          revision != current ||
          _saving != null ||
          _pending != null) {
        return;
      }
      if (data['revision'] != revision) {
        conflict = true;
        problem = 'Your week changed on another device.';
      } else {
        problem = null;
      }
    } on ApiError catch (e) {
      problem = e.message;
    }
    if (!_closed) notifyListeners();
  }

  bool get unsaved => _pending != null || _saving != null;

  void save(String encoded) {
    if (_closed || (!unsaved && encoded == _saved)) return;
    _pending = encoded;
    unawaited(flush());
  }

  Future<void> flush() => _saving ??= _write().whenComplete(() {
    _saving = null;
  });

  Future<void> _write() async {
    while (!_closed && !conflict && _pending != null) {
      final snapshot = _pending!;
      try {
        final result = await api.send(
          'planner',
          data: {'revision': revision, 'snapshot': snapshot},
        );
        revision = result['revision'];
        _saved = snapshot;
        if (_pending == snapshot) _pending = null;
        if (problem != null && !_closed) {
          problem = null;
          notifyListeners();
        }
      } on ApiError catch (e) {
        conflict = e.status == 409;
        problem = conflict
            ? 'Another device changed your week. Your edits are unsaved.'
            : 'Your latest edits have not synced. Retry before leaving.';
        if (!_closed) notifyListeners();
        return;
      }
    }
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }
}
