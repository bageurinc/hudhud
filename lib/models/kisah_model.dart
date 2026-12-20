class KisahKategori {
  const KisahKategori(
      {required this.id, required this.slug, required this.nama});
  final int id;
  final String slug;
  final String nama;

  factory KisahKategori.fromJson(Map<String, dynamic> json) => KisahKategori(
        id: (json['id'] as num).toInt(),
        slug: json['slug'] as String? ?? '',
        nama: json['nama'] as String? ?? '',
      );
}

class KisahModel {
  const KisahModel({
    required this.id,
    required this.slug,
    required this.judul,
    required this.ringkasan,
    required this.kategoriNama,
    this.isi = '',
    this.rujukan = '',
  });
  final int id;
  final String slug;
  final String judul;
  final String ringkasan;
  final String kategoriNama;
  final String isi;
  final String rujukan;

  factory KisahModel.fromJson(Map<String, dynamic> json) => KisahModel(
        id: (json['id'] as num).toInt(),
        slug: json['slug'] as String? ?? '',
        judul: json['judul'] as String? ?? '',
        ringkasan: json['ringkasan'] as String? ?? '',
        kategoriNama: json['kategori_nama'] as String? ?? '',
        isi: (json['isi'] as String? ?? '').replaceAll(r'\n', '\n'),
        rujukan: (json['rujukan'] as String? ?? '').replaceAll(r'\n', '\n'),
      );
}
