import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';

/// Tab Ibadah: pintu masuk fitur ibadah harian. Tampilan lengkap
/// (Stitch "Hudhud - Ibadah") menyusul.
class IbadahPage extends StatelessWidget {
  const IbadahPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        'Doa Harian',
        Icons.volunteer_activism_outlined,
        AppRoutes.doa,
        BerandaColors.primaryFixed,
        BerandaColors.primaryFixedDim,
        BerandaColors.onPrimaryFixedVariant
      ),
      (
        'Dzikir & Tasbih',
        Icons.spa_outlined,
        AppRoutes.dzikir,
        BerandaColors.secondaryContainer,
        BerandaColors.secondaryFixedDim,
        BerandaColors.onSecondaryContainer
      ),
      (
        'Hadits',
        Icons.auto_stories_outlined,
        AppRoutes.hadits,
        BerandaColors.tertiaryFixedDim,
        BerandaColors.tertiary,
        BerandaColors.onTertiaryFixed
      ),
      (
        'Arah Kiblat',
        Icons.explore_outlined,
        AppRoutes.kiblat,
        BerandaColors.secondary,
        BerandaColors.onSecondaryFixedVariant,
        Colors.white
      ),
      (
        'Jadwal Imsakiah',
        Icons.calendar_month_outlined,
        AppRoutes.jadwalImsakiah,
        BerandaColors.tertiaryFixed,
        BerandaColors.tertiaryFixedDim,
        BerandaColors.onTertiaryFixed
      ),
      (
        'Masjid Terdekat',
        Icons.mosque_outlined,
        AppRoutes.cariMasjid,
        BerandaColors.surfaceHigh,
        HudhudPlay.outline,
        HudhudPlay.ink
      ),
      (
        'Kisah',
        Icons.menu_book_outlined,
        AppRoutes.kisah,
        BerandaColors.primaryContainer,
        BerandaColors.primary,
        Colors.white
      ),
    ];
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('Ibadah',
                style: HudhudPlay.text(28,
                    weight: FontWeight.w800, height: 34 / 28)),
            const SizedBox(height: 16),
            for (final it in items) ...[
              GestureDetector(
                onTap: () => context.push(it.$3),
                child: PlayCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Raised(
                          size: 48,
                          radius: 16,
                          fill: it.$4,
                          edge: it.$5,
                          child: Icon(it.$2, size: 24, color: it.$6)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(it.$1,
                            style:
                                HudhudPlay.text(16, weight: FontWeight.w700)),
                      ),
                      const Icon(Icons.chevron_right,
                          color: HudhudPlay.inkMuted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}
