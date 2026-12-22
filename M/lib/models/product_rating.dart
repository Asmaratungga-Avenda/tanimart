class ProductRating {
  final int id;
  final int productId;
  final int? userId;
  final String nama;
  final int rating;
  final String? ulasan;
  final String? balasanAdmin;
  final String? dibalasAt;
  final String? createdAt;
  final String? updatedAt;

  const ProductRating({
    required this.id,
    required this.productId,
    this.userId,
    required this.nama,
    required this.rating,
    this.ulasan,
    this.balasanAdmin,
    this.dibalasAt,
    this.createdAt,
    this.updatedAt,
  });

  factory ProductRating.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final nama =
        '${json['nama'] ?? json['nama_pelanggan'] ?? (rawUser is Map ? rawUser['name'] : null) ?? 'Pelanggan'}'
            .trim();
    final rawRating = int.tryParse('${json['rating'] ?? 0}') ?? 0;
    final rawUlasan = json['ulasan']?.toString().trim();
    final rawBalasan = json['balasan_admin']?.toString().trim();
    return ProductRating(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      productId: int.tryParse('${json['product_id'] ?? 0}') ?? 0,
      userId: int.tryParse('${json['user_id'] ?? ''}'),
      nama: nama.isEmpty ? 'Pelanggan' : nama,
      rating: rawRating.clamp(1, 5),
      ulasan: rawUlasan == null || rawUlasan.isEmpty ? null : rawUlasan,
      balasanAdmin: rawBalasan == null || rawBalasan.isEmpty
          ? null
          : rawBalasan,
      dibalasAt: json['dibalas_at']?.toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }
}

class ProductRatingSummary {
  final double rataRata;
  final int jumlah;
  final ProductRating? ratingSaya;
  final List<ProductRating> ulasan;

  const ProductRatingSummary({
    this.rataRata = 0,
    this.jumlah = 0,
    this.ratingSaya,
    this.ulasan = const [],
  });

  factory ProductRatingSummary.fromJson(Map<String, dynamic> json) {
    final rawAverage =
        double.tryParse('${json['rating_rata_rata'] ?? json['average'] ?? 0}') ??
        0;
    final rawCount =
        int.tryParse('${json['jumlah_rating'] ?? json['count'] ?? 0}') ?? 0;
    final rawMine = json['rating_saya'] ?? json['my_rating'];
    final rawReviews = json['ulasan'] ?? json['reviews'] ?? const [];
    final reviews = rawReviews is List
        ? rawReviews
              .whereType<Map>()
              .map(
                (item) => ProductRating.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(growable: false)
        : const <ProductRating>[];

    return ProductRatingSummary(
      rataRata: rawAverage.clamp(0, 5).toDouble(),
      jumlah: rawCount < 0 ? 0 : rawCount,
      ratingSaya: rawMine is Map
          ? ProductRating.fromJson(Map<String, dynamic>.from(rawMine))
          : null,
      ulasan: reviews,
    );
  }
}
