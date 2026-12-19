class BannerModel {
  final int id;
  final String judul;
  final String? gambar;
  final String? link;
  final int urutan;

  const BannerModel({
    required this.id,
    required this.judul,
    this.gambar,
    this.link,
    this.urutan = 0,
  });

  factory BannerModel.fromJson(Map<String, dynamic> json) {
    final rawGambar = json['url'] ??
        json['gambar_url'] ??
        json['gambar'] ??
        json['foto'];
    return BannerModel(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      judul: '${json['judul'] ?? json['title'] ?? ''}',
      gambar: rawGambar?.toString(),
      link: json['link']?.toString(),
      urutan: int.tryParse('${json['urutan'] ?? 0}') ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'judul': judul,
        'gambar': gambar,
        'link': link,
        'urutan': urutan,
      };
}
