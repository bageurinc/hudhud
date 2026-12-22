import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/doa_harian_data.dart';
import 'package:masjid_app/pages/dzikir/dzikir_sesi_page.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/providers/content_providers.dart';

const _bookmarkKey = 'hh_doa_bookmark';

/// Doa Harian (Stitch "Hudhud - Doa Harian"): doa pilihan hari ini dengan
/// tombol hafalkan, chip kategori, daftar doa, dan progres hafalan.
class DoaHarianPage extends ConsumerStatefulWidget {
  const DoaHarianPage({super.key, this.today});

  /// Untuk tes/screenshot.
  final DateTime? today;

  @override
  ConsumerState<DoaHarianPage> createState() => _DoaHarianPageState();
}

class _DoaHarianPageState extends ConsumerState<DoaHarianPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  DoaHarianKategori _kategori = DoaHarianKategori.semua;
  late Map<String, int> _hafalan = DoaHafalanStore.load();
  late Set<String> _bookmarks = _loadBookmarks();

  static Set<String> _loadBookmarks() =>
      (PreferencesService.getString(_bookmarkKey) ?? '')
          .split(',')
          .where((e) => e.isNotEmpty)
          .toSet();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<DoaHarian> get _filtered {
    final q = _search.text.trim().toLowerCase();
    return DoaHarianData.all.where((d) {
      if (_kategori != DoaHarianKategori.semua && d.kategori != _kategori) {
        return false;
      }
      if (q.isEmpty) return true;
      return d.judul.toLowerCase().contains(q) ||
          d.latin.toLowerCase().contains(q) ||
          d.arti.toLowerCase().contains(q);
    }).toList();
  }

  void _hafalkan(DoaHarian d) {
    final step = (_hafalan[d.id] ?? 0);
    if (step >= DoaHafalanStore.steps) {
      showIbadahToast(context,
          i18n('amalan.sudah_kamu_hafal', args: {'judul': '${d.judul}'}));
      return;
    }
    final next = step + 1;
    setState(() => _hafalan = {..._hafalan, d.id: next});
    DoaHafalanStore.save(_hafalan);
    HapticFeedback.mediumImpact();
    if (next >= DoaHafalanStore.steps) {
      final ok =
          ref.read(dailyProgressProvider.notifier).rewardOnce('doa_${d.id}', 5);
      if (d.id == 'sebelum_makan') {
        ref.read(dailyProgressProvider.notifier).completeMission('doa_makan');
      }
      showIbadahToast(
          context,
          ok
              ? i18n('amalan.masya_allah_hafal_5_xp')
              : i18n('amalan.masya_allah_hafal'));
    } else {
      showIbadahToast(
          context,
          i18n('amalan.ulangi_lagi_baca_tanpa_melihat',
              args: {'next': '$next', 'steps': '${DoaHafalanStore.steps}'}));
    }
  }

  void _toggleBookmark(DoaHarian d) {
    setState(() {
      _bookmarks = {..._bookmarks};
      if (!_bookmarks.remove(d.id)) _bookmarks.add(d.id);
    });
    PreferencesService.setString(_bookmarkKey, _bookmarks.join(','));
  }

  Future<void> _copy(DoaHarian d) async {
    await Clipboard.setData(ClipboardData(
        text:
            '${d.judul}\n\n${d.arab}\n\n${d.latin}\n\n${d.arti}\n(${d.sumber})'));
    if (mounted) showIbadahToast(context, i18n('amalan.doa_disalin'));
  }

  void _share(DoaHarian d) => SharePlus.instance.share(ShareParams(
          text: i18n('amalan.via_hudhud', args: {
        'judul': '${d.judul}',
        'arab': '${d.arab}',
        'latin': '${d.latin}',
        'arti': '${d.arti}',
        'sumber': '${d.sumber}'
      })));

  @override
  Widget build(BuildContext context) {
    ref.watch(doaHarianProvider); // memuat konten dari backend; bangun ulang saat tiba
    final featured = DoaHarianData.featured(widget.today ?? DateTime.now());
    final list = _filtered;
    final hafal = DoaHafalanStore.hafalCount(_hafalan);
    final total = DoaHarianData.all.length;
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.zero,
              child: IbadahTopBar(
                title: i18n('amalan.doa_harian'),
                actions: [
                  IconButton(
                    tooltip: i18n('amalan.semua_kategori_doa'),
                    onPressed: () => context.push(AppRoutes.doaKategori),
                    icon: Icon(Icons.library_books_outlined,
                        color: HudhudPlay.ink),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: _searchField(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: DoaHarianKategori.values.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => _chip(DoaHarianKategori.values[i]),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_search.text.isEmpty &&
                      _kategori == DoaHarianKategori.semua) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _featuredCard(featured),
                    ),
                    const SizedBox(height: 24),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      children: [
                        Expanded(
                            child: Text(i18n('amalan.daftar_doa'),
                                style: hHeadline(18))),
                        Text(i18n('amalan.count_of', args: {'n': '${list.length}', 'total': '$total'}),
                            style: hLabel(12, HudhudPlay.inkMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(i18n('amalan.doa_tidak_ditemukan'),
                          textAlign: TextAlign.center, style: hBody(16)),
                    ),
                  for (final d in list)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: _doaRow(d),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: _progressCard(hafal, total),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchField() => Container(
        height: 48,
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HudhudPlay.outline, width: 2),
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            Icon(Icons.search, size: 22, color: HudhudPlay.inkMuted),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _search,
                focusNode: _searchFocus,
                onChanged: (_) => setState(() {}),
                style: hBody(14, color: HudhudPlay.ink),
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintText: i18n('amalan.cari_doa'),
                  hintStyle: hBody(14, color: HudhudPlay.hint),
                ),
              ),
            ),
            if (_search.text.isNotEmpty)
              IconButton(
                tooltip: i18n('amalan.hapus_pencarian_2'),
                onPressed: () => setState(_search.clear),
                icon: Icon(Icons.close, color: HudhudPlay.inkMuted),
              ),
            const SizedBox(width: 8),
          ],
        ),
      );

  Widget _chip(DoaHarianKategori k) {
    final on = k == _kategori;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _kategori = k);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? HC.primaryContainer : HudhudPlay.surface,
          borderRadius: BorderRadius.circular(999),
          border:
              Border.all(color: on ? HC.primary : HudhudPlay.outline, width: 2),
        ),
        child: Row(
          children: [
            Icon(k.icon, size: 16, color: on ? Colors.white : HudhudPlay.ink),
            const SizedBox(width: 6),
            Text(i18n('amalan.cat_${k.name.toLowerCase()}'),
                style: hLabel(14, on ? Colors.white : HudhudPlay.ink,
                    weight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _roundAction(IconData icon, String label, VoidCallback onTap,
          {bool active = false}) =>
      Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: active ? HC.primaryFixed : HC.surfaceLow,
              shape: BoxShape.circle,
              border: Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Icon(icon,
                size: 18, color: active ? HC.primary : HudhudPlay.ink),
          ),
        ),
      );

  Widget _featuredCard(DoaHarian d,
      {bool showFeaturedBadge = true, VoidCallback? refresh}) {
    void act(VoidCallback f) {
      f();
      refresh?.call();
    }

    final step = _hafalan[d.id] ?? 0;
    final hafal = step >= DoaHafalanStore.steps;
    final marked = _bookmarks.contains(d.id);
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showFeaturedBadge)
                HPill(
                  text: i18n('amalan.doa_pilihan_hari_ini'),
                  icon: Icons.auto_awesome,
                  bg: HC.tertiaryFixed,
                  fg: HC.onTertiaryFixed,
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(d.sumber,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: hLabel(12, HudhudPlay.inkMuted)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(d.judul, style: hHeadline(18)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: HC.surfaceLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HC.surfaceHigh, width: 2),
            ),
            child: Text(d.arab,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: arabicStyle(d.arab.length > 60 ? 22 : 28, height: 1.8)),
          ),
          const SizedBox(height: 12),
          Text(d.latin,
              style: HudhudPlay.text(14,
                      weight: FontWeight.w700, color: HC.primary, height: 1.4)
                  .copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 4),
          Text(d.arti, style: hBody(14)),
          const SizedBox(height: 16),
          Row(
            children: [
              _roundAction(Icons.copy_outlined, i18n('amalan.salin_doa'),
                  () => _copy(d)),
              const SizedBox(width: 8),
              _roundAction(Icons.share_outlined, i18n('amalan.bagikan_doa'),
                  () => _share(d)),
              const Spacer(),
              _roundAction(
                  marked ? Icons.bookmark : Icons.bookmark_border,
                  marked
                      ? i18n('amalan.hapus_penanda')
                      : i18n('amalan.tandai_doa'),
                  () => act(() => _toggleBookmark(d)),
                  active: marked),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: PlayButton(
              label: hafal
                  ? i18n('amalan.sudah_hafal')
                  : step == 0
                      ? i18n('amalan.hafalkan_5_xp')
                      : i18n('amalan.hafalkan', args: {
                          'step': '$step',
                          'steps': '${DoaHafalanStore.steps}'
                        }),
              height: 48,
              labelSize: 16,
              outlinedPrimary: true,
              fillColor: hafal ? HC.secondaryContainer : HC.tertiaryFixedDim,
              edgeColor: hafal ? HC.secondary : const Color(0xFF5D4200),
              foregroundColor:
                  hafal ? HC.onSecondaryFixedVariant : HC.onTertiaryFixed,
              gap: 8,
              leading: Icon(hafal ? Icons.check_circle_outline : Icons.bolt,
                  size: 20,
                  color:
                      hafal ? HC.onSecondaryFixedVariant : HC.onTertiaryFixed),
              onPressed: () => act(() => _hafalkan(d)),
            ),
          ),
        ],
      ),
    );
  }

  static final _tones = [
    (HC.secondaryContainer, HC.onSecondaryFixedVariant),
    (HC.tertiaryFixed, HC.tertiary),
    (HC.primaryFixed, HC.primary),
  ];

  Widget _doaRow(DoaHarian d) {
    final step = _hafalan[d.id] ?? 0;
    final tone = _tones[d.tone];
    Widget trailing;
    if (step >= DoaHafalanStore.steps) {
      trailing = HPill(
        text: i18n('amalan.hafal'),
        icon: Icons.check_circle_outline,
        bg: HC.secondaryContainer,
        fg: HC.onSecondaryFixedVariant,
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      );
    } else if (step > 0) {
      trailing = HPill(
        text: i18n('amalan.sedang_dihafal',
            args: {'step': '$step', 'steps': '${DoaHafalanStore.steps}'}),
        icon: Icons.donut_large,
        iconColor: HC.onTertiaryFixed,
        bg: HC.tertiaryFixed,
        fg: HC.onTertiaryFixed,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      );
    } else {
      trailing = Icon(Icons.chevron_right, color: HudhudPlay.ink);
    }
    return TactileCard(
      onTap: () => _openDetail(d),
      radius: 16,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      semanticLabel: d.judul,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: tone.$1, borderRadius: BorderRadius.circular(10)),
            child: Icon(d.icon, size: 22, color: tone.$2),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.judul,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: hLabel(16, HudhudPlay.ink,
                        weight: FontWeight.w800, height: 1.3)),
                Text(d.latin,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: hBody(12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: trailing),
        ],
      ),
    );
  }

  Widget _progressCard(int hafal, int total) => PlayCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: HC.surfaceLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: HC.surfaceHigh, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                  fit: BoxFit.cover),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      i18n('amalan.dari_doa_sudah_kamu_hafal',
                          args: {'hafal': '$hafal', 'total': '$total'}),
                      style: hLabel(14, HudhudPlay.ink,
                          weight: FontWeight.w700, height: 1.4)),
                  const SizedBox(height: 8),
                  Container(
                    height: 14,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: HC.surfaceHigh,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: HudhudPlay.outline, width: 2),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor:
                          total == 0 ? 0 : (hafal / total).clamp(0.04, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: HC.secondary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Future<void> _openDetail(DoaHarian d) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HudhudPlay.background,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          maxChildSize: 0.95,
          builder: (ctx, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 6,
                  decoration: BoxDecoration(
                      color: HudhudPlay.outline,
                      borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 12),
              _featuredCard(d,
                  showFeaturedBadge: false, refresh: () => setSheet(() {})),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}
