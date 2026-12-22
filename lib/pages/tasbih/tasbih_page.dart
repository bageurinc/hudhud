import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/dzikir/dzikir_sesi_page.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/pages/tasbih/tasbih_store.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/providers/content_providers.dart';

/// Tasbih digital (Stitch "Hudhud - Tasbih"): ketuk di mana saja,
/// 33 butir per putaran, target harian, dan riwayat.
class TasbihPage extends ConsumerStatefulWidget {
  const TasbihPage({super.key, this.initial});

  /// Untuk tes/screenshot.
  final TasbihSnapshot? initial;

  @override
  ConsumerState<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends ConsumerState<TasbihPage> {
  late TasbihSnapshot _s = widget.initial ?? TasbihStore.load();
  final _chips = ScrollController();

  static const _xpKey = 'tasbih';
  static const _xp = 10;

  int get _total => _s.rounds * TasbihSnapshot.perRound + _s.count;

  @override
  void dispose() {
    _chips.dispose();
    super.dispose();
  }

  void _update(TasbihSnapshot s) {
    setState(() => _s = s);
    TasbihStore.save(s);
  }

  void _tap() {
    var count = _s.count + 1;
    var rounds = _s.rounds;
    if (count > TasbihSnapshot.perRound) {
      count = 1;
    }
    if (count == TasbihSnapshot.perRound) {
      rounds += 1;
      if (_s.vibrate) HapticFeedback.heavyImpact();
    } else if (_s.vibrate) {
      HapticFeedback.selectionClick();
    }
    TasbihStore.addToday(1);
    // Putaran selesai: hitungan 33 tetap tampil, ketukan berikutnya mulai 1.
    _update(_s.copyWith(count: count, rounds: rounds));
  }

  void _reset() {
    _update(_s.copyWith(count: 0));
    showIbadahToast(context, i18n('amalan.hitungan_putaran_direset'));
  }

  void _finish() {
    final ok = ref.read(dailyProgressProvider.notifier).rewardOnce(_xpKey, _xp);
    if (_total == 0) {
      showIbadahToast(
          context, i18n('amalan.mulai_berdzikir_dulu_ketuk_lingkarannya'));
      return;
    }
    showIbadahToast(
        context,
        ok
            ? i18n('amalan.alhamdulillah_dzikir_hari_ini_xp',
                args: {'_total': '$_total', '_xp': '$_xp'})
            : i18n('amalan.tersimpan_dzikir_hari_ini',
                args: {'_total': '$_total'}));
    Navigator.of(context).maybePop();
  }

  Future<void> _history() async {
    final items = TasbihStore.history();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: HudhudPlay.background,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(i18n('amalan.riwayat_tasbih'), style: hHeadline(22)),
              const SizedBox(height: 4),
              Text(i18n('amalan.total_dzikir_per_hari_14'), style: hBody(14)),
              const SizedBox(height: 12),
              for (final (day, total) in items.take(7))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PlayCard(
                    radius: 12,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                              dayKey(day) == dayKey(DateTime.now())
                                  ? i18n('amalan.hari_ini')
                                  : '${day.day}/${day.month}/${day.year}',
                              style: hLabel(14, HudhudPlay.ink)),
                        ),
                        Text('$total',
                            style: hLabel(16,
                                total > 0 ? HC.secondary : HudhudPlay.hint)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickTarget() async {
    const options = [33, 99, 100, 300, 500, 1000];
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: HudhudPlay.background,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            for (final o in options)
              ListTile(
                title: Text(i18n('amalan.target', args: {'o': '$o'}),
                    style: hLabel(16, HudhudPlay.ink)),
                trailing: o == _s.target
                    ? Icon(Icons.check, color: HC.secondary)
                    : null,
                onTap: () => Navigator.of(ctx).pop(o),
              ),
          ],
        ),
      ),
    );
    if (picked != null) _update(_s.copyWith(target: picked));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(tasbihFrasaProvider); // memuat konten dari backend; bangun ulang saat tiba
    final phrase = TasbihPhrase.all[_s.phrase];
    final remaining = math.max(0, _s.target - _total);
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.zero,
              child: IbadahTopBar(
                title: i18n('amalan.tasbih'),
                actions: [
                  _roundToggle(
                    icon: Icons.vibration,
                    active: _s.vibrate,
                    label: _s.vibrate
                        ? i18n('amalan.matikan_getar')
                        : i18n('amalan.nyalakan_getar'),
                    onTap: () => _update(_s.copyWith(vibrate: !_s.vibrate)),
                  ),
                  const SizedBox(width: 12),
                  _roundToggle(
                    icon: Icons.refresh,
                    active: false,
                    label: i18n('amalan.reset_putaran'),
                    onTap: _reset,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 40,
              child: ListView.separated(
                controller: _chips,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: TasbihPhrase.all.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _chip(i),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: PlayCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      Text(phrase.arab,
                          textDirection: TextDirection.rtl,
                          style: arabicStyle(34, height: 1.7)),
                      Text(phrase.label,
                          style: HudhudPlay.text(20,
                              weight: FontWeight.w800,
                              color: HC.primary,
                              height: 1.3)),
                      Text(phrase.arti, style: hBody(15)),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: Semantics(
                  button: true,
                  label: i18n('amalan.ketuk_untuk_menghitung_dari', args: {
                    'count': '${_s.count}',
                    'perRound': '${TasbihSnapshot.perRound}'
                  }),
                  child: LayoutBuilder(builder: (context, c) {
                    final side = math
                        .min(c.maxWidth - 120, c.maxHeight - 48)
                        .clamp(160.0, 300.0)
                        .toDouble();
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox.square(
                          dimension: side,
                          child: CustomPaint(
                            painter: _BeadsPainter(_s.count),
                            child: Padding(
                              padding: EdgeInsets.all(side * 0.14),
                              child: _bigButton(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(i18n('amalan.ketuk_di_mana_saja'),
                            style: hBody(14)),
                      ],
                    );
                  }),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                      child: _stat(
                          i18n('amalan.putaran'), '${_s.rounds}', HC.primary)),
                  const SizedBox(width: 12),
                  Expanded(
                      child:
                          _stat(i18n('amalan.total'), '$_total', HC.secondary)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: _pickTarget,
                      child: _stat(i18n('amalan.target_2'), '${_s.target}',
                          HC.onTertiaryFixed,
                          gold: true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: HudhudPlay.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: HudhudPlay.outline, width: 2),
                      ),
                      child: Text(
                        remaining == 0
                            ? i18n('amalan.masya_allah_target_tercapai')
                            : i18n('amalan.masya_allah_lagi',
                                args: {'remaining': '$remaining'}),
                        style:
                            hLabel(16, HudhudPlay.ink, weight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: HC.surfaceLow,
                      border: Border.all(color: HC.tertiaryFixedDim, width: 2),
                    ),
                    child: ClipOval(
                      child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                          fit: BoxFit.cover),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: PlayButton(
                      label: i18n('amalan.riwayat'),
                      uppercase: false,
                      variant: PlayButtonVariant.secondary,
                      height: 56,
                      labelSize: 18,
                      padding: 12,
                      gap: 8,
                      leading: Icon(Icons.history,
                          size: 24, color: HudhudPlay.inkMuted),
                      onPressed: _history,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 8,
                    child: PlayButton(
                      label: i18n('amalan.selesai_2'),
                      height: 56,
                      labelSize: 18,
                      padding: 12,
                      fillColor: HC.secondaryStrong,
                      edgeColor: HC.secondaryEdgeStrong,
                      onPressed: _finish,
                      gap: 8,
                      trailing: HPill(
                        text: i18n('amalan.xp', args: {'_xp': '$_xp'}),
                        size: 14,
                        bg: HC.secondaryContainer,
                        fg: HC.onSecondaryFixedVariant,
                        padding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      ),
                      semanticLabel: i18n('amalan.selesai_tambah_xp',
                          args: {'_xp': '$_xp'}),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundToggle({
    required IconData icon,
    required bool active,
    required String label,
    required VoidCallback onTap,
  }) =>
      Semantics(
        button: true,
        toggled: active,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: active ? HC.primaryFixed : HudhudPlay.surface,
              shape: BoxShape.circle,
              border: Border.all(
                  color: active ? HC.primaryFixedDim : HudhudPlay.outline,
                  width: 2),
            ),
            child: Icon(icon,
                size: 22, color: active ? HC.primary : HudhudPlay.inkMuted),
          ),
        ),
      );

  Widget _chip(int i) {
    final on = i == _s.phrase;
    return GestureDetector(
      onTap: () {
        if (on) return;
        HapticFeedback.selectionClick();
        _update(_s.copyWith(phrase: i, count: 0));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? HC.primaryContainer : HudhudPlay.surface,
          borderRadius: BorderRadius.circular(999),
          border:
              Border.all(color: on ? HC.primary : HudhudPlay.outline, width: 2),
        ),
        child: Text(TasbihPhrase.all[i].label,
            style: hLabel(16, on ? Colors.white : HudhudPlay.ink)),
      ),
    );
  }

  Widget _bigButton() => Container(
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: HC.primaryStrong,
          shape: BoxShape.circle,
        ),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: HC.primaryContainer,
            shape: BoxShape.circle,
            border: Border.all(color: HC.primary, width: 2),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${_s.count}',
                    style: HudhudPlay.text(64,
                        weight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.1)),
                Text('/ ${TasbihSnapshot.perRound}',
                    style: HudhudPlay.text(18,
                        weight: FontWeight.w800, color: HC.primaryFixed)),
              ],
            ),
          ),
        ),
      );

  Widget _stat(String label, String value, Color valueColor,
          {bool gold = false}) =>
      Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: gold ? HC.tertiaryFixed : HudhudPlay.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: gold ? HC.tertiaryFixedDim : HudhudPlay.outline, width: 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: '$label ',
                  style: hLabel(
                      14, gold ? HC.onTertiaryFixed : HudhudPlay.inkMuted)),
              TextSpan(
                  text: value,
                  style: HudhudPlay.text(16,
                      weight: FontWeight.w800, color: valueColor)),
            ])),
          ),
        ),
      );
}

/// 33 butir tasbih mengelilingi tombol; yang sudah terhitung berwarna emas.
class _BeadsPainter extends CustomPainter {
  _BeadsPainter(this.count);
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    const n = TasbihSnapshot.perRound;
    final c = size.center(Offset.zero);
    final bead = size.width * 0.026;
    final r = size.width / 2 - bead - 2;
    final fill = Paint()..color = HC.tertiaryFixedDim;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = HC.tertiary;
    final empty = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = HudhudPlay.outline;
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      if (i < count) {
        canvas.drawCircle(p, bead, fill);
        canvas.drawCircle(p, bead, ring);
      } else {
        canvas.drawCircle(p, bead, Paint()..color = Colors.white);
        canvas.drawCircle(p, bead, empty);
      }
    }
  }

  @override
  bool shouldRepaint(_BeadsPainter old) => old.count != count;
}
