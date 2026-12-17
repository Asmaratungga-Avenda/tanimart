/// Model notifikasi in-app sesuai PRD Second Section 4.4.
///
/// Jenis notifikasi: order, payment, promo.
/// reference_id nullable mengacu pada order/payment yang terkait.
class NotificationItem {
  final int id;
  final String title;
  final String message;
  final String type;
  final int? referenceId;
  final bool isRead;
  final DateTime createdAt;

  const NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.referenceId,
    required this.isRead,
    required this.createdAt,
  });

  /// Membaca tipe notifikasi untuk label ditampilkan.
  String get typeLabel {
    switch (type) {
      case 'order':
        return 'Pesanan';
      case 'payment':
        return 'Pembayaran';
      case 'promo':
        return 'Promo';
      default:
        return 'Notifikasi';
    }
  }

  /// Warna aksen sesuai jenis notifikasi.
  int get typeColor {
    switch (type) {
      case 'order':
        return 0xFF176B45;
      case 'payment':
        return 0xFFE76F51;
      case 'promo':
        return 0xFFF2B544;
      default:
        return 0xFF5C6A5F;
    }
  }

  /// Format waktu relatif singkat (misalnya "2 jam yang lalu").
  String get timeAgo {
    final now = DateTime.now();
    final diff = now.difference(createdAt);
    if (diff.inDays > 0) return '${diff.inDays} hari yang lalu';
    if (diff.inHours > 0) return '${diff.inHours} jam yang lalu';
    if (diff.inMinutes > 0) return '${diff.inMinutes} menit yang lalu';
    return 'Baru saja';
  }

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: int.tryParse('${json['id']}') ?? 0,
      title: '${json['title'] ?? ''}'.trim(),
      message: '${json['message'] ?? ''}'.trim(),
      type: '${json['type'] ?? 'order'}',
      referenceId: int.tryParse('${json['reference_id'] ?? json['referenceId'] ?? 0}'),
      isRead: json['is_read'] == true || json['isRead'] == true,
      createdAt: DateTime.tryParse('${json['created_at'] ?? json['createdAt']}') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'type': type,
    'reference_id': referenceId,
    'is_read': isRead,
    'created_at': createdAt.toIso8601String(),
  };
}
