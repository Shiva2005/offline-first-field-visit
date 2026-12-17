import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/visit.dart';

abstract interface class VisitSyncApi {
  Future<void> submit(Visit visit);
}

/// Local stand-in for the server. About one in four first attempts fail;
/// retrying that visit succeeds, making the retry flow easy to exercise.
class FakeVisitSyncApi implements VisitSyncApi {
  const FakeVisitSyncApi();

  @override
  Future<void> submit(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final shouldFailOnce = int.parse(visit.id[0], radix: 16) % 4 == 0;
    if (shouldFailOnce && visit.syncAttempts == 1) {
      throw const FakeSyncException('Temporary sync failure');
    }
  }
}

class FakeSyncException implements Exception {
  const FakeSyncException(this.message);
  final String message;
  @override
  String toString() => message;
}

enum SyncEventType { success, failure }

class VisitSyncEvent {
  const VisitSyncEvent({required this.visit, required this.type});

  final Visit visit;
  final SyncEventType type;
}

class VisitStore extends ChangeNotifier {
  VisitStore({
    VisitSyncApi syncApi = const FakeVisitSyncApi(),
    Connectivity? connectivity,
    Future<bool> Function()? connectionCheck,
  })  : _syncApi = syncApi,
        _connectivity = connectivity ?? Connectivity(),
        _connectionCheck = connectionCheck;

  static const _storageKey = 'field_visits_v1';
  final VisitSyncApi _syncApi;
  final Connectivity _connectivity;
  final Future<bool> Function()? _connectionCheck;
  final Set<String> _inFlight = {};
  final List<Visit> visits = [];
  final _syncEvents = StreamController<VisitSyncEvent>.broadcast();
  Stream<VisitSyncEvent> get syncEvents => _syncEvents.stream;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _syncing = false;
  bool _syncAgain = false;
  Future<void>? _syncTask;
  bool _disposed = false;
  bool get syncing => _syncing;

  int get syncedCount =>
      visits.where((v) => v.status == SyncStatus.synced).length;
  int get pendingCount =>
      visits.where((v) => v.status == SyncStatus.pending).length;
  int get failedCount =>
      visits.where((v) => v.status == SyncStatus.failed).length;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);
    if (saved != null) {
      final decoded = jsonDecode(saved) as List<dynamic>;
      visits
        ..clear()
        ..addAll(
            decoded.map((row) => Visit.fromJson(row as Map<String, dynamic>)));
    }
    visits.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _notify();

    _connectivitySubscription ??=
        _connectivity.onConnectivityChanged.listen((results) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        unawaited(syncPending());
      }
    });
    unawaited(syncPending());
  }

  Future<String> saveImageLocally(String sourcePath, String visitId) async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/visit_images');
    await directory.create(recursive: true);
    final extension = sourcePath.contains('.')
        ? sourcePath.substring(sourcePath.lastIndexOf('.'))
        : '.jpg';
    final destination = '${directory.path}/$visitId$extension';
    await File(sourcePath).copy(destination);
    return destination;
  }

  Future<void> add(Visit visit) async {
    // Persist before returning so a screen close or process kill cannot lose it.
    visits.insert(0, visit);
    await _save();
    _notify();
    unawaited(syncPending());
  }

  Future<bool> retrySync() async {
    final hasWork = visits.any((visit) =>
        visit.status == SyncStatus.pending ||
        visit.status == SyncStatus.failed);
    if (!hasWork) return false;

    for (var i = 0; i < visits.length; i++) {
      if (visits[i].status == SyncStatus.failed) {
        visits[i] = visits[i].copyWith(status: SyncStatus.pending);
      }
    }
    await _save();
    _notify();
    await syncPending();
    return true;
  }

  Future<void> retryFailed() async {
    await retrySync();
  }

  Future<void> syncPending() {
    final activeTask = _syncTask;
    if (activeTask != null) {
      _syncAgain = true;
      return activeTask;
    }
    final task = _drainSyncQueue();
    _syncTask = task;
    return task;
  }

  Future<void> _drainSyncQueue() async {
    _syncing = true;
    _notify();
    try {
      do {
        _syncAgain = false;
        if (await _hasConnection()) await _syncBatch();
      } while (_syncAgain);
    } finally {
      _syncing = false;
      _syncTask = null;
      _notify();
    }
  }

  Future<void> _syncBatch() async {
    final queue = visits.where((v) => v.status == SyncStatus.pending).toList();
    for (final queued in queue) {
      if (!_inFlight.add(queued.id)) continue;
      var current = _find(queued.id);
      if (current == null || current.status != SyncStatus.pending) {
        _inFlight.remove(queued.id);
        continue;
      }
      current = current.copyWith(syncAttempts: current.syncAttempts + 1);
      _replace(current);
      await _save();
      _notify();
      late final SyncEventType eventType;
      try {
        await _syncApi.submit(current);
        _replace(current.copyWith(status: SyncStatus.synced));
        eventType = SyncEventType.success;
      } catch (_) {
        _replace(current.copyWith(status: SyncStatus.failed));
        eventType = SyncEventType.failure;
      } finally {
        _inFlight.remove(queued.id);
      }
      await _save();
      _syncEvents.add(VisitSyncEvent(visit: current, type: eventType));
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> _hasConnection() async {
    if (_connectionCheck != null) return _connectionCheck();
    try {
      final results = await _connectivity.checkConnectivity();
      return results.any((result) => result != ConnectivityResult.none);
    } catch (_) {
      // Connectivity detection can fail; the endpoint will then mark a failure.
      return true;
    }
  }

  Visit? _find(String id) {
    for (final visit in visits) {
      if (visit.id == id) return visit;
    }
    return null;
  }

  void _replace(Visit updated) {
    final index = visits.indexWhere((visit) => visit.id == updated.id);
    if (index >= 0) visits[index] = updated;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(visits.map((visit) => visit.toJson()).toList()),
    );
  }

  static String newVisitId() {
    final random = Random.secure();
    final chars =
        List.generate(32, (_) => random.nextInt(16).toRadixString(16));
    chars[12] = '4';
    chars[16] =
        ((int.parse(chars[16], radix: 16) & 0x3) | 0x8).toRadixString(16);
    return '${chars.sublist(0, 8).join()}-${chars.sublist(8, 12).join()}-'
        '${chars.sublist(12, 16).join()}-${chars.sublist(16, 20).join()}-'
        '${chars.sublist(20).join()}';
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_connectivitySubscription?.cancel());
    unawaited(_syncEvents.close());
    super.dispose();
  }
}
