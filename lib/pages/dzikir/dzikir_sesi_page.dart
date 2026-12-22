import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/models/dzikir_data.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/providers/content_providers.dart';

/// Teks Arab memakai Amiri yang dibundel (bisa dibaca tanpa internet).
TextStyle arabicStyle(double size, {Color? color, double height = 1.9}) =>
    TextStyle(
        fontFamily: 'Amiri',
        fontSize: size,
        height: height,
        color: color ?? HudhudPlay.ink);

/// Sesi dzikir pagi/petang langkah demi langkah (Stitch "Hudhud - Dzikir
/// Petang"): satu bacaan per layar, penghitung ketuk, lalu lanjut.
class DzikirSesiPage extends ConsumerStatefulWidget {
  const DzikirSesiPage(
      {super.key,
      required this.waktu,
      this.initialIndex = 0,
      this.initialCounts});

  /// 'pagi' atau 'petang'.
  final String waktu;
  final int initialIndex;

  /// Untuk tes/screenshot.
  final Map<int, int>? initialCounts;

  /// Pagi sebelum jam 15, petang sesudahnya.
  static String defaultWaktu(DateTime now) =>
      (now.hour >= 15 || now.hour < 3) ? 'petang' : 'pagi';

  @override
  ConsumerState<DzikirSesiPage> createState() => _DzikirSesiPageState();
}

class _DzikirSesiPageState extends ConsumerState<DzikirSesiPage> {
  late int _index = widget.initialIndex;
  late final Map<int, int> _counts = {...?widget.initialCounts};
  bool _sound = true;
  bool _showVirtue = true;

  bool get _petang => widget.waktu == 'petang';
  List<DzikirItem> get _items => _petang
      ? DzikirRepository.dzikirPetangList
      : DzikirRepository.dzikirPagiList;
  DzikirItem get _item => _items[_index];
  int get _count => _counts[_item.id] ?? 0;
  bool get _last => _index == _items.length - 1;

  void _tap() {
    final item = _item;
    if (_count >= item.targetCount) return;
    setState(() => _counts[item.id] = _count + 1);
    if (_sound) SystemSound.play(SystemSoundType.click);
    if (_count >= item.targetCount) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0) return;
    if (next >= _items.length) {
      _finish();
      return;
    }
    setState(() => _index = next);
  }

  Future<void> _finish() async {
    final notifier = ref.read(dailyProgressProvider.notifier);
    final id = _petang ? 'dzikir_petang' : 'dzikir_pagi';
    final already = ref.read(dailyProgressProvider).isMissionDone(id);
    if (!already) notifier.completeMission(id);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: HudhudPlay.background,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/img/hudhud/mascot_avatar.png',
                width: 96, height: 96),
            const SizedBox(height: 12),
            Text(i18n('amalan.masya_allah_selesai'), style: hHeadline(22)),
            const SizedBox(height: 4),
            Text(
                already
                    ? i18n(_petang
                        ? 'amalan.dzikir_petang_sudah_tercatat'
                        : 'amalan.dzikir_pagi_sudah_tercatat')
                    : i18n(_petang
                        ? 'amalan.dzikir_petang_tercatat_xp'
                        : 'amalan.dzikir_pagi_tercatat_xp'),
                textAlign: TextAlign.center,
                style: hBody(16)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: PlayButton(
                label: i18n('amalan.kembali'),
                height: 52,
                fillColor: HC.secondaryStrong,
                edgeColor: HC.secondaryEdgeStrong,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dzikirSesiProvider); // memuat konten dari backend; bangun ulang saat tiba
    final progress = ref.watch(dailyProgressProvider);
    final item = _item;
    final done = _count >= item.targetCount;
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _topBar(progress),
            ),
            const SizedBox(height: 8),
            HPill(
              text: _petang
                  ? i18n('amalan.dzikir_petang_setelah_ashar')
                  : i18n('amalan.dzikir_pagi_setelah_subuh'),
              icon: _petang ? Icons.wb_twilight : Icons.wb_sunny_outlined,
              iconColor: HC.onTertiaryFixed,
              bg: HC.tertiaryFixed,
              fg: HC.onTertiaryFixed,
              border: HC.tertiaryFixedDim,
              size: 14,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  _readingCard(item),
                  const SizedBox(height: 16),
                  if (item.faedah.isNotEmpty) _virtueCard(item),
                  const SizedBox(height: 32),
                  _counter(item, done),
                ],
              ),
            ),
            _bottomBar(done),
          ],
        ),
      ),
    );
  }

  Widget _topBar(DailyProgress progress) {
    final total = _items.length;
    return Row(
      children: [
        PlayButton.circle(
          icon: Icon(Icons.close, color: HudhudPlay.inkMuted, size: 24),
          onPressed: () => Navigator.of(context).maybePop(),
          height: 40,
          semanticLabel: i18n('amalan.tutup'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: [
              Container(
                height: 14,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: HC.surfaceHigh,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: HudhudPlay.outline),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < total; i++)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= _index ? HC.secondaryStrong : HudhudPlay.surface,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                  i18n('amalan.dzikir_dari',
                      args: {'_index': '${_index + 1}', 'total': '$total'}),
                  style: hLabel(12, HudhudPlay.inkMuted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _statChip(Icons.favorite_border, HC.error, '${progress.hearts}'),
        const SizedBox(width: 8),
        _statChip(
            Icons.diamond_outlined, HC.tertiaryFixedDim, '${progress.gems}'),
      ],
    );
  }

  Widget _statChip(IconData icon, Color color, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: HudhudPlay.outline, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 4),
            Text(text, style: hLabel(14, HudhudPlay.ink)),
          ],
        ),
      );

  Widget _readingCard(DzikirItem item) {
    final longText = item.arab.length > 160;
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        children: [
          HPill(
            text: i18n('amalan.dibaca_x',
                args: {'targetCount': '${item.targetCount}'}),
            bg: HC.secondaryContainer,
            fg: HC.onSecondaryContainer,
            size: 14,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          const SizedBox(height: 16),
          Text(item.arab,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: arabicStyle(longText ? 24 : 32)),
          const SizedBox(height: 12),
          Text(item.transliterasi,
              textAlign: TextAlign.center,
              style: HudhudPlay.text(longText ? 15 : 17,
                      weight: FontWeight.w700, color: HC.primary, height: 1.45)
                  .copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 12),
          Text(item.arti, textAlign: TextAlign.center, style: hBody(15)),
        ],
      ),
    );
  }

  Widget _virtueCard(DzikirItem item) => Container(
        decoration: BoxDecoration(
          color: HC.surfaceLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HudhudPlay.outline, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _showVirtue = !_showVirtue),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  children: [
                    Icon(Icons.menu_book_outlined,
                        size: 22, color: HC.tertiaryFixedDim),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(i18n('amalan.keutamaan'),
                            style: hLabel(16, HudhudPlay.ink))),
                    Icon(
                        _showVirtue
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: HudhudPlay.inkMuted),
                  ],
                ),
              ),
            ),
            if (_showVirtue)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(item.faedah,
                    style: HudhudPlay.text(15,
                        color: HudhudPlay.inkMuted, height: 1.55)),
              ),
          ],
        ),
      );

  Widget _counter(DzikirItem item, bool done) {
    final ratio = item.targetCount == 0 ? 0.0 : _count / item.targetCount;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 72),
            Semantics(
              button: true,
              label: i18n('amalan.hitung_dari', args: {
                '_count': '$_count',
                'targetCount': '${item.targetCount}'
              }),
              child: GestureDetector(
                onTap: _tap,
                child: SizedBox(
                  width: 156,
                  height: 156,
                  child: CustomPaint(
                    painter: _RingPainter(ratio.clamp(0, 1).toDouble()),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Container(
                        padding: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: done ? HC.onSecondaryFixedVariant : HC.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: done ? HC.secondary : HC.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: done
                                  ? const Icon(Icons.check,
                                      size: 56, color: Colors.white)
                                  : Text('$_count / ${item.targetCount}',
                                      style: HudhudPlay.text(
                                          item.targetCount >= 100 ? 30 : 36,
                                          weight: FontWeight.w800,
                                          color: Colors.white)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 24),
            PlayButton.circle(
              icon: Icon(
                  _sound ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                  color: HC.primary,
                  size: 24),
              onPressed: () => setState(() => _sound = !_sound),
              height: 48,
              semanticLabel: _sound
                  ? i18n('amalan.matikan_suara_ketuk')
                  : i18n('amalan.nyalakan_suara_ketuk'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
            done
                ? i18n('amalan.selesai_lanjut_ke_bacaan_berikutnya')
                : i18n('amalan.ketuk_untuk_menghitung'),
            style: hLabel(14, HudhudPlay.inkMuted)),
      ],
    );
  }

  Widget _bottomBar(bool done) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: HudhudPlay.background,
          border: Border(top: BorderSide(color: HudhudPlay.outline, width: 2)),
        ),
        child: Row(
          children: [
            Expanded(
              child: PlayButton(
                label: i18n('amalan.sebelumnya'),
                uppercase: false,
                variant: PlayButtonVariant.secondary,
                height: 52,
                onPressed: _index == 0 ? null : () => _go(-1),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: PlayButton(
                label: _last ? i18n('amalan.selesai_2') : i18n('amalan.lanjut'),
                height: 52,
                fillColor: HC.secondaryStrong,
                edgeColor: HC.secondaryEdgeStrong,
                onPressed: () => _go(1),
              ),
            ),
          ],
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.ratio);
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    final track = Paint()
      ..color = HC.surfaceHigh
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    canvas.drawCircle(c, r, track);
    if (ratio <= 0) return;
    final arc = Paint()
      ..color = HC.tertiaryFixedDim
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
        2 * math.pi * ratio, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.ratio != ratio;
}
