import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../storage/private_storage.dart';

class SyncReport {
  final int pendingCount;
  final int syncedCount;
  final int failedCount;
  final bool isOffline;
  final bool requiresSignIn;

  const SyncReport({
    this.pendingCount = 0,
    this.syncedCount = 0,
    this.failedCount = 0,
    this.isOffline = false,
    this.requiresSignIn = false,
  });
}

class SyncQueue {
  SyncQueue._();

  static final instance = SyncQueue._();
  static const _key = 'selah.sync.pending';
  static const _prayerTable = 'prayer_requests';
  static const _sessionTable = 'devotional_sessions';
  static const _responseTable = 'session_responses';

  final status = ValueNotifier(const SyncReport());
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Future<SyncReport>? _flushFuture;
  Future<void> _mutationChain = Future<void>.value();

  void start() {
    if (!SupabaseConfig.isConfigured || _subscription != null) return;
    _subscription = Connectivity().onConnectivityChanged.listen(
      (results) {
        if (results.any((result) => result != ConnectivityResult.none)) {
          unawaited(_flushFromConnectivity());
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Sync connectivity listener failed.');
      },
    );
    Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      if (state.session != null) unawaited(_flushFromConnectivity());
    });
    unawaited(_flushFromConnectivity());
  }

  static Future<bool> hasConnection() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }

  Future<void> enqueueUpsert({
    required String table,
    required Map<String, dynamic> row,
    required String onConflict,
  }) async {
    await _modifyOperations((operations) {
      operations.removeWhere((operation) {
        if (operation['type'] != 'upsert' ||
            operation['table'] != table ||
            onConflict != 'id') {
          return false;
        }
        final queuedRow = operation['row'];
        return queuedRow is Map && queuedRow['id'] == row['id'];
      });
      operations.add({
        'type': 'upsert',
        'table': table,
        'row': row,
        'on_conflict': onConflict,
      });
    });
  }

  Future<void> enqueueDelete({
    required String table,
    required String id,
    required String ownerId,
  }) async {
    await _modifyOperations((operations) {
      operations.removeWhere((operation) {
        if (operation['type'] != 'upsert' || operation['table'] != table) {
          return false;
        }
        final row = operation['row'];
        return row is Map && row['id'] == id;
      });
      operations.add({
        'type': 'delete',
        'table': table,
        'id': id,
        'owner_id': ownerId,
      });
    });
  }

  Future<void> enqueueSessionBundle({
    required String ownerId,
    required String type,
    required String sessionDate,
    required Map<String, String> responses,
    String? devotionalId,
    String? completedAt,
  }) async {
    await _modifyOperations((operations) {
      operations.removeWhere(
        (operation) =>
            operation['type'] == 'session_bundle' &&
            operation['owner_id'] == ownerId &&
            operation['session_type'] == type &&
            operation['session_date'] == sessionDate,
      );
      operations.add({
        'type': 'session_bundle',
        'owner_id': ownerId,
        'session_type': type,
        'session_date': sessionDate,
        'responses': responses,
        'devotional_id': ?devotionalId,
        'completed_at': ?completedAt,
      });
    });
  }

  Future<int> pendingCount() async => (await _readOperations()).length;

  Future<SyncReport> flush() {
    return _flushFuture ??= _flushAndRelease();
  }

  Future<SyncReport> _flushAndRelease() async {
    try {
      return await _flush();
    } finally {
      _flushFuture = null;
    }
  }

  Future<SyncReport> _flush() async {
    if (!SupabaseConfig.isConfigured) {
      return _setStatus(const SyncReport());
    }

    final operations = await _readOperations();
    if (operations.isEmpty) return _setStatus(const SyncReport());

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return _setStatus(
        SyncReport(pendingCount: operations.length, requiresSignIn: true),
      );
    }

    if (!await hasConnection()) {
      return _setStatus(
        SyncReport(pendingCount: operations.length, isOffline: true),
      );
    }

    final remaining = <Map<String, dynamic>>[];
    final syncedOperations = <String>{};
    var syncedCount = 0;
    var failedCount = 0;

    for (final operation in operations) {
      try {
        await _apply(operation, user.id);
        syncedCount++;
        syncedOperations.add(jsonEncode(operation));
      } on Object {
        failedCount++;
      }
    }

    if (Supabase.instance.client.auth.currentUser?.id != user.id) {
      return _setStatus(
        SyncReport(pendingCount: operations.length, requiresSignIn: true),
      );
    }

    await _modifyOperations((current) {
      current.removeWhere(
        (operation) => syncedOperations.contains(jsonEncode(operation)),
      );
      remaining.addAll(current);
    });
    return _setStatus(
      SyncReport(
        pendingCount: remaining.length,
        syncedCount: syncedCount,
        failedCount: failedCount,
      ),
    );
  }

  Future<void> _apply(Map<String, dynamic> operation, String userId) async {
    final client = Supabase.instance.client;
    final type = operation['type'] as String?;
    final table = operation['table'] as String?;

    if (type == 'session_bundle') {
      if (operation['owner_id'] != userId) {
        throw StateError('Queued session belongs to a different account.');
      }
      await _applySessionBundle(operation, userId);
      return;
    }

    if (type == 'delete') {
      if (table != _prayerTable ||
          operation['owner_id'] != userId ||
          operation['id'] is! String) {
        throw FormatException('Invalid queued delete operation.');
      }
      await client
          .from(_prayerTable)
          .delete()
          .eq('id', operation['id'] as String)
          .eq('owner_id', userId);
      return;
    }

    // Older queued operations used {table, row} without a type.
    final row = operation['row'];
    final isLegacyUpsert = type == null && row is Map;
    final conflict = operation['on_conflict'] as String? ?? 'id';
    final validUpsert =
        (type == 'upsert' || isLegacyUpsert) &&
        (table == _prayerTable || table == _sessionTable) &&
        row is Map &&
        row['owner_id'] == userId &&
        ((table == _prayerTable && conflict == 'id') ||
            (table == _sessionTable &&
                conflict == 'owner_id,session_type,session_date'));
    if (!validUpsert) {
      throw FormatException('Invalid queued upsert operation.');
    }

    await client
        .from(table!)
        .upsert(Map<String, dynamic>.from(row), onConflict: conflict);
  }

  Future<void> _applySessionBundle(
    Map<String, dynamic> operation,
    String userId,
  ) async {
    final client = Supabase.instance.client;
    final type = operation['session_type'];
    final date = operation['session_date'];
    final responses = operation['responses'];
    if (type is! String ||
        date is! String ||
        responses is! Map ||
        responses.keys.any(
          (key) => !const {'reflection', 'prayer', 'gratitude'}.contains(key),
        ) ||
        responses.values.any((value) => value is! String)) {
      throw FormatException('Invalid queued session operation.');
    }
    final devotionalId = operation['devotional_id'];
    if (devotionalId != null && devotionalId is! String) {
      throw FormatException('Invalid queued devotional reference.');
    }

    final session = await client
        .from(_sessionTable)
        .upsert({
          'owner_id': userId,
          'devotional_id': ?devotionalId,
          'session_type': type,
          'session_date': date,
          'status': operation['completed_at'] == null
              ? 'in_progress'
              : 'completed',
          'completed_at': operation['completed_at'],
        }, onConflict: 'owner_id,session_type,session_date')
        .select('id')
        .single();

    final sessionId = session['id'] as String;
    await client
        .from(_responseTable)
        .upsert(
          responses.entries
              .map(
                (entry) => {
                  'session_id': sessionId,
                  'owner_id': userId,
                  'prompt_key': entry.key,
                  'content': entry.value,
                },
              )
              .toList(),
          onConflict: 'session_id,prompt_key',
        );
  }

  Future<List<Map<String, dynamic>>> _readOperations() async {
    final raw = await PrivateStorage.instance.read(_key);
    if (raw == null) return [];
    final values = jsonDecode(raw) as List;
    return values
        .map((value) => jsonDecode(value as String) as Map<String, dynamic>)
        .toList();
  }

  Future<void> _modifyOperations(
    void Function(List<Map<String, dynamic>> operations) update,
  ) {
    final operation = _mutationChain.then((_) async {
      final operations = await _readOperations();
      update(operations);
      await PrivateStorage.instance.write(
        _key,
        jsonEncode(operations.map(jsonEncode).toList()),
      );
      _setStatus(SyncReport(pendingCount: operations.length));
    });
    _mutationChain = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return operation;
  }

  SyncReport _setStatus(SyncReport report) {
    status.value = report;
    return report;
  }

  Future<void> _flushFromConnectivity() async {
    try {
      final report = await flush();
      if (report.failedCount > 0) {
        debugPrint('Sync deferred for ${report.pendingCount} change(s).');
      }
    } on Object {
      final pending = status.value.pendingCount;
      if (pending > 0) {
        _setStatus(SyncReport(pendingCount: pending, failedCount: pending));
      }
    }
  }
}
