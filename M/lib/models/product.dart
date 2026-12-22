class Product {
  final int id;
  final String nama;
  final int harga;
  final String kategori;
  final int stok;
  final bool tersedia;
  final String? deskripsi;
  final String satuanJual;
  final bool mudahRusak;
  final String? foto;
  final String? imagePath;
  final double ratingRataRata;
  final int jumlahRating;

  const Product({
    required this.id,
    required this.nama,
    required this.harga,
    required this.kategori,
    required this.stok,
    required this.tersedia,
    this.deskripsi,
    required this.satuanJual,
    required this.mudahRusak,
    this.foto,
    this.imagePath,
    this.ratingRataRata = 0,
    this.jumlahRating = 0,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawTersedia = json['tersedia'];
    final isTersedia = rawTersedia == null
        ? true
        : (rawTersedia == true ||
              rawTersedia == 1 ||
              '$rawTersedia' == '1' ||
              '$rawTersedia'.toLowerCase() == 'true');

    final rawMudahRusak = json['mudah_rusak'];
    final isMudahRusak =
        rawMudahRusak == true ||
        rawMudahRusak == 1 ||
        '$rawMudahRusak' == '1' ||
        '$rawMudahRusak'.toLowerCase() == 'true';

    final foto =
        (json['foto'] ??
                json['gambar_url'] ??
                json['image_url'] ??
                json['gambar'] ??
                json['foto_produk'] ??
                json['photo'])
            ?.toString();

    final rawImagePath =
        (json['image_path'] ??
                json['imagePath'] ??
                json['resolved_image_path'] ??
                foto)
            ?.toString()
            .trim();
    final imagePath = (rawImagePath == null || rawImagePath.isEmpty)
        ? null
        : rawImagePath;

    final nama = '${json['nama'] ?? ''}'.trim();
    final rawKategori = '${json['kategori'] ?? ''}'.trim();

    final harga = int.tryParse('${json['harga'] ?? 0}') ?? 0;
    final stok = int.tryParse('${json['stok'] ?? 0}') ?? 0;
    final ratingRata = double.tryParse('${json['rating_rata_rata'] ?? 0}') ?? 0;
    final jumlahRating = int.tryParse('${json['jumlah_rating'] ?? 0}') ?? 0;

    return Product(
      id: int.tryParse('${json['id']}') ?? 0,
      nama: nama,
      harga: harga.clamp(0, 2147483647),
      kategori: rawKategori.isEmpty ? 'Umum' : rawKategori,
      stok: stok.clamp(0, 2147483647),
      tersedia: isTersedia,
      deskripsi: json['deskripsi']?.toString(),
      satuanJual: '${json['satuan_jual'] ?? 'kg'}',
      mudahRusak: isMudahRusak,
      foto: foto,
      imagePath: imagePath,
      ratingRataRata: ratingRata.clamp(0, 5).toDouble(),
      jumlahRating: jumlahRating < 0 ? 0 : jumlahRating,
    );
  }

  Product copyWith({
    double? ratingRataRata,
    int? jumlahRating,
    String? imagePath,
  }) => Product(
    id: id,
    nama: nama,
    harga: harga,
    kategori: kategori,
    stok: stok,
    tersedia: tersedia,
    deskripsi: deskripsi,
    satuanJual: satuanJual,
    mudahRusak: mudahRusak,
    foto: foto,
    imagePath: imagePath ?? this.imagePath,
    ratingRataRata: ratingRataRata ?? this.ratingRataRata,
    jumlahRating: jumlahRating ?? this.jumlahRating,
  );

  /// Produk dapat dibeli jika tersedia dan stok masih ada.
  bool get isAvailable => tersedia && stok > 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'harga': harga,
    'kategori': kategori,
    'stok': stok,
    'tersedia': tersedia ? 1 : 0,
    'deskripsi': deskripsi,
    'satuan_jual': satuanJual,
    'mudah_rusak': mudahRusak ? 1 : 0,
    'foto': foto,
    'image_path': imagePath,
    'gambar': foto,
    'gambar_url': foto,
    'image_url': foto,
    'rating_rata_rata': ratingRataRata,
    'jumlah_rating': jumlahRating,
  };
}
