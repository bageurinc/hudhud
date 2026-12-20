import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// Tab Liga: papan peringkat pekanan (Stitch "Hudhud - Liga") menyusul;
/// sementara menampilkan XP milik pengguna.
class LigaPage extends ConsumerWidget {
  const LigaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(dailyProgressProvider);
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('Liga',
                style: HudhudPlay.text(28,
                    weight: FontWeight.w800, height: 34 / 28)),
            const SizedBox(height: 16),
            PlayCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Raised(
                    size: 72,
                    radius: 20,
                    fill: BerandaColors.tertiaryFixedDim,
                    edge: BerandaColors.tertiary,
                    child: Icon(Icons.emoji_events_outlined,
                        size: 36, color: BerandaColors.onTertiaryFixed),
                  ),
                  const SizedBox(height: 16),
                  Text('Liga pekanan segera hadir',
                      textAlign: TextAlign.center,
                      style: HudhudPlay.text(18, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    'XP-mu sekarang ${progress.totalXp}. Terus kumpulkan XP '
                    'dari target harian dan sholat untuk bersaing di liga.',
                    textAlign: TextAlign.center,
                    style: HudhudPlay.text(14,
                        color: HudhudPlay.inkMuted, height: 20 / 14),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
