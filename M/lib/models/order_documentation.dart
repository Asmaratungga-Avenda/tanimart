/// Satu foto dokumentasi pesanan yang tersimpan di penyimpanan privat.
class OrderDocumentation {
  const OrderDocumentation({
    required this.id,
    required this.orderId,
    required this.userId,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSize,
    required this.description,
    required this.fileUrl,
    required this.createdAt,
  });

  static const int maxPerOrder = 5;

  final int id;
  final int orderId;
  final int userId;
  final String originalFilename;
  final String mimeType;
  final int fileSize;
  final String? description;
  final String? fileUrl;
  final String? createdAt;

  factory OrderDocumentation.fromJson(Map<String, dynamic> json) {
    return OrderDocumentation(
      id: int.tryParse('${json['id'] ?? ''}') ?? 0,
      orderId: int.tryParse('${json['order_id'] ?? ''}') ?? 0,
      userId: int.tryParse('${json['user_id'] ?? ''}') ?? 0,
      originalFilename:
          json['original_filename']?.toString().trim().isNotEmpty == true
          ? json['original_filename'].toString().trim()
          : 'Dokumentasi',
      mimeType: json['mime_type']?.toString() ?? '',
      fileSize: int.tryParse('${json['file_size'] ?? 0}') ?? 0,
      description: json['description']?.toString(),
      fileUrl: json['file_url']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}
