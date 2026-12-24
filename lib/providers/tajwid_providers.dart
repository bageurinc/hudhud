import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/quran/tajwid.dart';
import 'package:masjid_app/providers/api_providers.dart';

/// Hukum tajwid dari server (`GET /quran/tajwid/hukum`): warna dan teks legenda yang
/// diedit di CMS. Hasilnya langsung diterapkan ke [Tajwid]; kalau gagal (offline)
/// dipakai bawaan di kode. Widget yang mewarnai tajwid harus `watch` provider ini
/// supaya terbangun ulang saat konfigurasi sampai.
final tajwidHukumProvider = FutureProvider<List<TajwidHukum>>((ref) async {
  final api = ref.watch(apiClientProvider);
  try {
    final r = await api.get<List<TajwidHukum>>(
      '/quran/tajwid/hukum',
      fromJson: (j) => j is List
          ? j.map(TajwidHukum.fromJson).whereType<TajwidHukum>().toList()
          : <TajwidHukum>[],
    );
    final list = r.data ?? <TajwidHukum>[];
    Tajwid.configure(list);
    return list;
  } catch (_) {
    return <TajwidHukum>[];
  }
});

/// Anotasi tajwid satu surah dari server, kunci = nomor ayat. Kosong bila gagal:
/// pemanggil memakai mesin lokal.
final tajwidSurahProvider =
    FutureProvider.family<Map<int, TajwidAyat>, int>((ref, surah) async {
  final api = ref.watch(apiClientProvider);
  try {
    final r = await api.get<Map<int, TajwidAyat>>(
      '/quran/tajwid/surah/$surah',
      fromJson: (j) {
        final out = <int, TajwidAyat>{};
        final list = j is Map ? j['ayat'] : null;
        if (list is List) {
          for (final x in list) {
            if (x is! Map) continue;
            final a = TajwidAyat.parse(x['panjang'], x['anotasi']);
            final n = x['ayah'];
            if (a != null && n is int) out[n] = a;
          }
        }
        return out;
      },
    );
    return r.data ?? <int, TajwidAyat>{};
  } catch (_) {
    return <int, TajwidAyat>{};
  }
});
