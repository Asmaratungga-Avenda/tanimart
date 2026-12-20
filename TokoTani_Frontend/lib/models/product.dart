class Product {
  final int id;
  final String nama;
  final int harga;
  final int hargaAkhir;
  final bool isPromo;
  final bool isKenaikanHarga;
  final String kategori;
  final int stok;
  final bool tersedia;
  final String? deskripsi;
  final String satuanJual;
  final bool mudahRusak;
  final String? foto;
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
    this.hargaAkhir = 0,
    this.isPromo = false,
    this.isKenaikanHarga = false,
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

    final nama = '${json['nama'] ?? ''}'.trim();
    final rawKategori = '${json['kategori'] ?? ''}'.trim();

    final harga = int.tryParse('${json['harga'] ?? 0}') ?? 0;
    final stok = int.tryParse('${json['stok'] ?? 0}') ?? 0;
    final hargaAkhirRaw = json['harga_akhir'] ?? json['harga_final'];
    final hargaAkhir = int.tryParse('$hargaAkhirRaw') ?? harga;

    final rawIsPromo = json['is_promo'];
    final promoAktif =
        rawIsPromo == true ||
        rawIsPromo == 1 ||
        '$rawIsPromo' == '1' ||
        '$rawIsPromo'.toLowerCase() == 'true';

    final rawKenaikan = json['is_kenaikan_harga'];
    final kenaikanAktif =
        rawKenaikan == true ||
        rawKenaikan == 1 ||
        '$rawKenaikan' == '1' ||
        '$rawKenaikan'.toLowerCase() == 'true';

    final ratingRata =
        double.tryParse('${json['rating_rata_rata'] ?? 0}') ?? 0;
    final jumlahRating =
        int.tryParse('${json['jumlah_rating'] ?? 0}') ?? 0;

    return Product(
      id: int.tryParse('${json['id']}') ?? 0,
      nama: nama,
      harga: harga.clamp(0, 2147483647),
      hargaAkhir: hargaAkhir.clamp(0, 2147483647),
      isPromo: promoAktif && hargaAkhir < harga,
      isKenaikanHarga: kenaikanAktif && !promoAktif,
      kategori: rawKategori.isEmpty ? 'Umum' : rawKategori,
      stok: stok.clamp(0, 2147483647),
      tersedia: isTersedia,
      deskripsi: json['deskripsi']?.toString(),
      satuanJual: '${json['satuan_jual'] ?? 'kg'}',
      mudahRusak: isMudahRusak,
      foto: foto,
      ratingRataRata: ratingRata.clamp(0, 5).toDouble(),
      jumlahRating: jumlahRating < 0 ? 0 : jumlahRating,
    );
  }

  Product copyWith({
    double? ratingRataRata,
    int? jumlahRating,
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
    hargaAkhir: hargaAkhir,
    isPromo: isPromo,
    isKenaikanHarga: isKenaikanHarga,
    ratingRataRata: ratingRataRata ?? this.ratingRataRata,
    jumlahRating: jumlahRating ?? this.jumlahRating,
  );

  /// Harga yang dipakai untuk tampilan. Backend tetap menjadi sumber
  /// kebenaran harga final saat checkout.
  int get hargaTampil => isPromo || isKenaikanHarga ? hargaAkhir : harga;

  /// Produk dapat dibeli jika tersedia dan stok masih ada.
  bool get isAvailable => tersedia && stok > 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'harga': harga,
    'harga_akhir': hargaAkhir,
    'is_promo': isPromo ? 1 : 0,
    'is_kenaikan_harga': isKenaikanHarga ? 1 : 0,
    'kategori': kategori,
    'stok': stok,
    'tersedia': tersedia ? 1 : 0,
    'deskripsi': deskripsi,
    'satuan_jual': satuanJual,
    'mudah_rusak': mudahRusak ? 1 : 0,
    'foto': foto,
    'gambar': foto,
    'gambar_url': foto,
    'image_url': foto,
    'rating_rata_rata': ratingRataRata,
    'jumlah_rating': jumlahRating,
  };
}
