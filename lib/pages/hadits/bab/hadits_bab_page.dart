import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/worship/worship_reader_scaffold.dart';
import 'package:masjid_app/components/worship/worship_state_views.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/pages/hadits/component/hadits_tactile.dart';
import 'package:masjid_app/pages/hadits/hadits_hari_ini.dart';
import 'package:masjid_app/models/hadist_data.dart';
import 'package:masjid_app/providers/hadits_providers.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/components/hudhud_play.dart';

class HaditsBabPage extends ConsumerWidget {
  const HaditsBabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final namaTabel = GoRouterState.of(context).pathParameters['id'] ?? '';
    final books =
        ref.watch(haditsBooksProvider).valueOrNull ?? const <ImamData>[];
    final asyncBab = ref.watch(haditsBabProvider(namaTabel));

    ImamData? book;
    for (final b in books) {
      if (b.namaTabel == namaTabel) {
        book = b;
        break;
      }
    }
    final longNama = book?.longNama ??
        i18n('hadits.hadits',
            args: {'namaTabel': '${namaTabel.toUpperCase()}'});

    return WorshipReaderScaffold(
      title: kitabNama(namaTabel, longNama),
      subtitle: i18n('hadits.list_bab_subtitle', args: {
        'hadits': formatRibuan(book?.hadits ?? 0),
        'bab': asyncBab.valueOrNull?.length.toString() ??
            '${book?.babCount ?? 0}'
      }),
      actions: [
        HaditsTactile(
          size: 40,
          radius: 12,
          tooltip: i18n('hadits.list_cari_bab'),
          onTap: () => context.push(AppRoutes.haditsSearch),
          child: Icon(Icons.search, size: 20, color: HudhudPlay.ink),
        ),
      ],
      body: asyncBab.when(
        data: (babs) => _buildBody(
          context,
          namaTabel,
          longNama,
          babs,
          book?.hadits ?? 0,
          isLoading: false,
        ),
        loading: () => _buildBody(
          context,
          namaTabel,
          longNama,
          List.generate(
            8,
            (i) => HaditsBab(
              id: i,
              nama: i18n('hadits.nama_bab_sedang_dimuat'),
              urutan: i + 1,
              noAwal: 1,
              noAkhir: 10,
            ),
          ),
          book?.hadits ?? 0,
          isLoading: true,
        ),
        error: (_, __) => WorshipErrorView(
          title: i18n('hadits.gagal_memuat_bab_hadits'),
          message: i18n('hadits.silakan_periksa_koneksi_dan_coba'),
          onRetry: () => ref.invalidate(haditsBabProvider(namaTabel)),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    String namaTabel,
    String longNama,
    List<HaditsBab> babs,
    int totalHadits, {
    required bool isLoading,
  }) {
    return Skeletonizer(
      enabled: isLoading,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: babs.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, i) {
          if (i == 0) {
            return _buildAllHaditsTile(
                context, namaTabel, longNama, totalHadits);
          }
          return _buildBabTile(context, babs[i - 1], i - 1, namaTabel);
        },
      ),
    );
  }

  Widget _buildAllHaditsTile(
    BuildContext context,
    String namaTabel,
    String longNama,
    int totalHadits,
  ) {
    final edge = BorderSide(color: const Color(0xFF80290E), width: 2);
    return GestureDetector(
      onTap: () => context.push(
        AppRoutes.haditsListRoute.replaceFirst(':id', namaTabel),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: HudhudPlay.dark ? HudhudPlay.primary : const Color(0xFF9D3E21),
          borderRadius: BorderRadius.circular(16),
          border: Border(
              top: edge,
              left: edge,
              right: edge,
              bottom: const BorderSide(color: Color(0xFF80290E), width: 4)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25), width: 1),
              ),
              child: const Icon(Icons.menu_book, size: 24, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('hadits.semua_hadits'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(20,
                          weight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25)),
                  Text(
                      totalHadits > 0
                          ? i18n('hadits.hadits_lengkap',
                              args: {'totalHadits': formatRibuan(totalHadits)})
                          : i18n('hadits.seluruh_kitab'),
                      style: HudhudPlay.text(12,
                          weight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.85),
                          height: 16 / 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                size: 22, color: Colors.white.withValues(alpha: 0.9)),
          ],
        ),
      ),
    );
  }

  Widget _buildBabTile(
    BuildContext context,
    HaditsBab bab,
    int index,
    String namaTabel,
  ) {
    // Warna lencana bergilir: emas, terakota, teal (seperti Stitch).
    final dark = HudhudPlay.dark;
    final (Color bg, Color fg, Color border) = switch (index % 3) {
      0 => (
          HudhudPlay.goldSoft,
          dark ? HudhudPlay.goldInk : const Color(0xFF5D4200),
          const Color(0xFF7B5800)
        ),
      1 => (
          HudhudPlay.primaryFixed,
          dark ? const Color(0xFFFFDBD1) : const Color(0xFF80290E),
          HudhudPlay.primary
        ),
      _ => (
          dark ? HudhudPlay.tealSoft : const Color(0xFF90F4E1),
          dark ? HudhudPlay.teal : const Color(0xFF005046),
          const Color(0xFF00685B)
        ),
    };
    final edge = BorderSide(color: HudhudPlay.outline, width: 2);
    return GestureDetector(
      onTap: () => context.push(
        '${AppRoutes.haditsListRoute.replaceFirst(':id', namaTabel)}?bab=${bab.id}',
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border(
              top: edge,
              left: edge,
              right: edge,
              bottom: BorderSide(color: HudhudPlay.outline, width: 4)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: border.withValues(alpha: 0.3), width: 2),
              ),
              child: Text('${bab.urutan}',
                  style: HudhudPlay.text(14,
                      weight: FontWeight.w800, color: fg, height: 20 / 14)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(bab.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(16,
                          weight: FontWeight.w800, height: 1.375)),
                  Text(
                      bab.noAwal == bab.noAkhir
                          ? i18n('hadits.hadits_3',
                              args: {'noAwal': '${bab.noAwal}'})
                          : i18n('hadits.hadits_4', args: {
                              'noAwal': '${bab.noAwal}',
                              'noAkhir': '${bab.noAkhir}'
                            }),
                      style: HudhudPlay.text(12,
                          weight: FontWeight.w600,
                          color: HudhudPlay.inkMuted,
                          height: 16 / 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: HudhudPlay.inkMuted),
          ],
        ),
      ),
    );
  }
}
