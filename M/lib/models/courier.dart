class Courier {
  final int id;
  final String nama;
  final String? kode;
  final String? tipe;
  final int tarif;
  final bool aktif;

  const Courier({
    required this.id,
    required this.nama,
    this.kode,
    this.tipe,
    required this.tarif,
    this.aktif = true,
  });

  bool get hasRajaOngkirCode => (kode ?? '').trim().isNotEmpty;

  bool get isExternal => tipe == 'external' || hasRajaOngkirCode;

  /// Memeriksa apakah kurir bebas biaya / gratis ongkir.
  /// Kurir eksternal (tarif 0) tidak dianggap gratis karena ongkir dihitung RajaOngkir.
  bool get isGratisOngkir => !isExternal && tarif == 0;

  factory Courier.fromJson(Map<String, dynamic> json) {
    final rawAktif = json['aktif'];
    final isAktif =
        rawAktif == true ||
        rawAktif == 1 ||
        '$rawAktif' == '1' ||
        '$rawAktif'.toLowerCase() == 'true';

    final nama = '${json['nama'] ?? ''}'.trim();
    final tarif = (int.tryParse('${json['tarif'] ?? 0}') ?? 0).clamp(
      0,
      2147483647,
    );

    final kode = '${json['kode'] ?? ''}'.trim();
    final tipe = '${json['tipe'] ?? ''}'.trim();

    return Courier(
      id: int.tryParse('${json['id']}') ?? 0,
      nama: nama,
      kode: kode.isEmpty ? null : kode.toLowerCase(),
      tipe: tipe.isEmpty ? null : tipe.toLowerCase(),
      tarif: tarif,
      aktif: isAktif,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'kode': kode,
    'tipe': tipe,
    'tarif': tarif,
    'aktif': aktif ? 1 : 0,
  };
}
