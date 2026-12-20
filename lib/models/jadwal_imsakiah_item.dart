class JadwalImsakiahItem {
  final int no;
  final String tanggal;
  final String hari;
  final String imsak;
  final String berbuka;
  final bool isToday;

  const JadwalImsakiahItem({
    required this.no,
    required this.tanggal,
    required this.hari,
    required this.imsak,
    required this.berbuka,
    this.isToday = false,
  });

  JadwalImsakiahItem copyWith({
    int? no,
    String? tanggal,
    String? hari,
    String? imsak,
    String? berbuka,
    bool? isToday,
  }) {
    return JadwalImsakiahItem(
      no: no ?? this.no,
      tanggal: tanggal ?? this.tanggal,
      hari: hari ?? this.hari,
      imsak: imsak ?? this.imsak,
      berbuka: berbuka ?? this.berbuka,
      isToday: isToday ?? this.isToday,
    );
  }
}
