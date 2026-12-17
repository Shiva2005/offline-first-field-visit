import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:field_visit/models/visit.dart';
import 'package:field_visit/services/visit_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('visit remains stored after reload when offline', () async {
    final store = VisitStore(connectionCheck: () async => false);
    await store.load();
    final imageDirectory = await Directory.systemTemp.createTemp();
    final imageFile = File('${imageDirectory.path}/visit-photo.jpg');
    await imageFile.writeAsBytes([0, 1, 2, 3]);
    await store.add(_visit('offline-1', imagePath: imageFile.path));

    final reloaded = VisitStore(connectionCheck: () async => false);
    await reloaded.load();

    expect(reloaded.visits, hasLength(1));
    expect(reloaded.visits.single.shopName, 'Corner Shop');
    expect(reloaded.visits.single.status, SyncStatus.pending);
    expect(reloaded.visits.single.note, 'Call next week');
    expect(reloaded.visits.single.imagePath, imageFile.path);
    expect(await File(reloaded.visits.single.imagePath!).exists(), isTrue);
    await imageDirectory.delete(recursive: true);
    store.dispose();
    reloaded.dispose();
  });

  test('a failed sync can be retried and becomes synced', () async {
    final api = _RetryOnceApi();
    var online = false;
    final store = VisitStore(syncApi: api, connectionCheck: () async => online);
    await store.load();
    final events = <VisitSyncEvent>[];
    final subscription = store.syncEvents.listen(events.add);
    await store.add(_visit('retry-1'));
    online = true;
    await store.syncPending();
    await Future<void>.delayed(Duration.zero);
    expect(store.visits.single.status, SyncStatus.failed);
    expect(events.single.type, SyncEventType.failure);
    expect(store.failedCount, 1);

    await store.retryFailed();
    await Future<void>.delayed(Duration.zero);
    expect(store.visits.single.status, SyncStatus.synced);
    expect(store.syncedCount, 1);
    expect(api.submissions, 2);
    expect(events.last.type, SyncEventType.success);
    await subscription.cancel();
    store.dispose();
  });

  test('concurrent sync requests submit a visit only once', () async {
    var online = false;
    final api = _CountingApi();
    final store = VisitStore(syncApi: api, connectionCheck: () async => online);
    await store.load();
    await store.add(_visit('dedupe-1'));

    online = true;
    await Future.wait([store.syncPending(), store.syncPending()]);

    expect(api.submissions, 1);
    expect(store.visits.single.status, SyncStatus.synced);
    store.dispose();
  });
}

Visit _visit(String id, {String? imagePath}) => Visit(
      id: id,
      shopName: 'Corner Shop',
      outcome: 'Follow Up',
      note: 'Call next week',
      createdAt: DateTime(2026, 12, 17, 10),
      status: SyncStatus.pending,
      syncAttempts: 0,
      imagePath: imagePath,
    );

class _RetryOnceApi implements VisitSyncApi {
  int submissions = 0;

  @override
  Future<void> submit(Visit visit) async {
    submissions++;
    if (submissions == 1) throw StateError('Temporary test failure');
  }
}

class _CountingApi implements VisitSyncApi {
  int submissions = 0;

  @override
  Future<void> submit(Visit visit) async {
    submissions++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
