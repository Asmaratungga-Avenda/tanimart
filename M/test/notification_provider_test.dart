import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokotani/providers/notification_provider.dart';
import 'package:tokotani/services/api_service.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _notif(int id, {required bool isRead, String title = 'Notif'}) => {
  'id': id,
  'title': '$title $id',
  'message': 'Pesan $id',
  'type': 'order',
  'reference_id': id,
  'is_read': isRead,
  'created_at': '2026-12-22T08:00:00Z',
};

void main() {
  setUp(() {
    ApiService.authTokenReader = () async => 'test-token';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  test('markAsRead memperbarui status lokal dan mengirim satu PATCH', () async {
    final calls = <String>[];
    ApiService.httpClient = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.method == 'GET' && req.url.path.endsWith('/notifications')) {
        return _json({
          'status': 'sukses',
          'data': [_notif(1, isRead: false), _notif(2, isRead: false)],
          'unread_count': 2,
        });
      }
      return _json({
        'status': 'sukses',
        'data': _notif(1, isRead: true),
      });
    });

    final provider = NotificationProvider();
    await provider.loadNotifications();
    expect(provider.unreadCount, 2);

    final err = await provider.markAsRead(1);
    expect(err, isNull);
    expect(provider.items.firstWhere((n) => n.id == 1).isRead, isTrue);
    expect(provider.unreadCount, 1);

    // Panggilan ulang pada item yang sudah dibaca tidak mengirim request baru.
    await provider.markAsRead(1);
    expect(
      calls.where((c) => c == 'PATCH /api/notifications/1/read').length,
      1,
    );
  });

  test('markAsRead melakukan rollback saat API gagal atau timeout', () async {
    ApiService.httpClient = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/notifications')) {
        return _json({
          'status': 'sukses',
          'data': [_notif(1, isRead: false)],
          'unread_count': 1,
        });
      }
      throw TimeoutException('Server timeout');
    });

    final provider = NotificationProvider();
    await provider.loadNotifications();

    final err = await provider.markAsRead(1);
    expect(err, isNotNull);
    expect(provider.items.first.isRead, isFalse);
    expect(provider.unreadCount, 1);
  });

  test('markAsRead mencegah request ganda saat ditekan bersamaan', () async {
    final completer = Completer<http.Response>();
    var patchCount = 0;

    ApiService.httpClient = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/notifications')) {
        return _json({
          'status': 'sukses',
          'data': [_notif(1, isRead: false)],
          'unread_count': 1,
        });
      }
      patchCount++;
      return completer.future;
    });

    final provider = NotificationProvider();
    await provider.loadNotifications();

    final f1 = provider.markAsRead(1);
    final f2 = provider.markAsRead(1);
    completer.complete(_json({'status': 'sukses', 'data': _notif(1, isRead: true)}));
    await Future.wait([f1, f2]);

    expect(patchCount, 1);
    expect(provider.items.first.isRead, isTrue);
  });

  test('markAllAsRead memanggil endpoint bulk dan mencegah request ganda', () async {
    final completer = Completer<http.Response>();
    var patchCount = 0;

    ApiService.httpClient = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/notifications')) {
        return _json({
          'status': 'sukses',
          'data': [_notif(1, isRead: false), _notif(2, isRead: false)],
          'unread_count': 2,
        });
      }
      if (req.method == 'PATCH' && req.url.path.endsWith('/notifications/read-all')) {
        patchCount++;
        return completer.future;
      }
      return _json({'status': 'sukses', 'data': {}});
    });

    final provider = NotificationProvider();
    await provider.loadNotifications();

    final f1 = provider.markAllAsRead();
    final f2 = provider.markAllAsRead();
    completer.complete(_json({'status': 'sukses', 'data': {'updated_count': 2}, 'unread_count': 0}));
    await Future.wait([f1, f2]);

    expect(patchCount, 1);
    expect(provider.unreadCount, 0);

    // Tidak mengirim request jika semua sudah dibaca.
    await provider.markAllAsRead();
    expect(patchCount, 1);
  });

  test('markAllAsRead melakukan rollback saat request gagal', () async {
    ApiService.httpClient = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/notifications')) {
        return _json({
          'status': 'sukses',
          'data': [_notif(1, isRead: true), _notif(2, isRead: false)],
          'unread_count': 1,
        });
      }
      return _json({'status': 'gagal', 'message': 'Server sibuk.'}, 500);
    });

    final provider = NotificationProvider();
    await provider.loadNotifications();

    final err = await provider.markAllAsRead();
    expect(err, isNotNull);
    expect(provider.items.firstWhere((n) => n.id == 1).isRead, isTrue);
    expect(provider.items.firstWhere((n) => n.id == 2).isRead, isFalse);
    expect(provider.unreadCount, 1);
  });
}
