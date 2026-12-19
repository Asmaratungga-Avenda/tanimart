import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tokotani/core/queue/offline_queue_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('OfflineQueueItem.fromJson aman untuk payload dan tipe lama', () {
    final item = OfflineQueueItem.fromJson({
      'id': 7,
      'endpoint': '/produk',
      'method': 'POST',
      'payload': 'bukan-map',
      'is_multipart': 'true',
      'retry_count': '2',
      'max_retries': 'rusak',
      'created_at': 'tidak-valid',
      'last_error': null,
    });

    expect(item.id, '7');
    expect(item.endpoint, '/produk');
    expect(item.payload, isEmpty);
    expect(item.isMultipart, isTrue);
    expect(item.retryCount, 2);
    expect(item.maxRetries, 5);
    expect(item.lastError, isNull);
  });

  test('antrean offline mendukung enqueue dedupe, fail, remove, dan clearExpired', () async {
    final dir = await Directory.systemTemp.createTemp('tokotani-queue-test-');
    Hive.init(dir.path);
    final service = OfflineQueueService.instance;
    await service.init();
    await service.clearAll();

    final now = DateTime.now();
    await service.enqueue(
      OfflineQueueItem(
        id: 'a',
        endpoint: '/produk',
        method: 'POST',
        payload: {'nama': 'Tomat'},
        createdAt: now,
      ),
    );
    await service.enqueue(
      OfflineQueueItem(
        id: 'duplikat',
        endpoint: '/produk',
        method: 'POST',
        payload: {'nama': 'Tomat'},
        createdAt: now,
      ),
    );
    await service.enqueue(
      OfflineQueueItem(
        id: 'b',
        endpoint: '/produk',
        method: 'POST',
        payload: {'nama': 'Wortel'},
        createdAt: now,
        maxRetries: 1,
      ),
    );

    expect(await service.getPending(), hasLength(2));

    await service.fail('a', 'Koneksi terputus');
    final failed = await service.getPending();
    final a = failed.firstWhere((item) => item.id == 'a');
    expect(a.retryCount, 1);
    expect(a.lastError, 'Koneksi terputus');

    await service.remove('a');
    expect((await service.getPending()).map((item) => item.id), ['b']);

    await service.fail('b', 'Gagal permanen');
    expect(await service.getPending(), isEmpty);
    await service.clearExpired();
    expect(service.length, 0);

    await service.fail('tidak-ada', 'error');
    await service.remove('tidak-ada');

    await service.clearAll();
    await Hive.close();
    await dir.delete(recursive: true);
  });
}
