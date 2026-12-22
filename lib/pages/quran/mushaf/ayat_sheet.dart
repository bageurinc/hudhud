import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/worship/worship_share_helper.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/tafsir/tafsir_page.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';

/// Lembar detail satu ayat yang diketuk di gambar mushaf: teks Arab, arti
/// (bahasa aktif), lalu salin, bagikan, simpan, dan tafsir.
Future<void> showMushafAyatSheet(
    BuildContext context, int surah, int ayat) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HudhudPlay.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _MushafAyatSheet(surah: surah, ayat: ayat),
  );
}

class _MushafAyatSheet extends ConsumerWidget {
  const _MushafAyatSheet({required this.surah, required this.ayat});

  final int surah;
  final int ayat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(surahReadingProvider(surah)).valueOrNull;
    final v = (d != null && ayat >= 1 && ayat <= d.verses.length)
        ? d.verses[ayat - 1]
        : null;
    final name = d?.name ?? i18n('quran.surah_2', args: {'surah': '$surah'});
    final bookmarked = ref.watch(tilawahProvider).isBookmarked(surah, ayat);
    final shareText = v == null
        ? null
        : i18n('quran.qs_dibagikan_dari_hudhud_2', args: {
            'arab': v.arab,
            'arti': v.arti,
            'v': name,
            '_ayat': '$ayat',
            'n': '',
          });

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(i18n('quran.qs', args: {'d': name, 'ayat': '$ayat'}),
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: HudhudPlay.ink)),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: v == null
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Text(v.arab,
                                textAlign: TextAlign.right,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                    fontFamily: 'LPMQ',
                                    fontSize: 26,
                                    height: 2,
                                    color: HudhudPlay.ink)),
                          ),
                          const SizedBox(height: 10),
                          Text(v.arti,
                              style: TextStyle(
                                  fontSize: 15,
                                  height: 1.5,
                                  color: HudhudPlay.ink)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: PlayButton(
                  label: i18n('quran.salin'),
                  variant: PlayButtonVariant.secondary,
                  uppercase: false,
                  onPressed: shareText == null
                      ? null
                      : () => WorshipShareHelper.copy(text: shareText),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PlayButton(
                  label: i18n('quran.bagikan'),
                  uppercase: false,
                  onPressed: shareText == null
                      ? null
                      : () => WorshipShareHelper.share(text: shareText),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: PlayButton(
                  label: bookmarked
                      ? i18n('quran.hapus_dari_tersimpan')
                      : i18n('quran.simpan_ayat_2'),
                  variant: PlayButtonVariant.secondary,
                  uppercase: false,
                  onPressed: () => ref
                      .read(tilawahProvider.notifier)
                      .toggleBookmark(surah, ayat),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PlayButton(
                  label: i18n('quran.tafsir'),
                  variant: PlayButtonVariant.secondary,
                  uppercase: false,
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.push(tafsirRoute(surah, ayat));
                  },
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
