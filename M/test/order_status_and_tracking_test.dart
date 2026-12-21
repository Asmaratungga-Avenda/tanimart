import 'package:flutter_test/flutter_test.dart';
import 'package:tokotani/core/utils/order_status.dart';

void main() {
  test('cancellation_requested is pending and cannot be cancelled again', () {
    expect(OrderStatus.isPendingCancellation('cancellation_requested'), isTrue);
    expect(OrderStatus.canCancel('cancellation_requested'), isFalse);
    expect(OrderStatus.label('cancellation_requested'), 'Menunggu Pembatalan');
  });

  test('only finished or cancelled orders can be deleted', () {
    expect(OrderStatus.canDeleteHistory('selesai'), isTrue);
    expect(OrderStatus.canDeleteHistory('dibatalkan'), isTrue);
    expect(OrderStatus.canDeleteHistory('diproses'), isFalse);
    expect(OrderStatus.canDeleteHistory('dikirim'), isFalse);
  });
}
