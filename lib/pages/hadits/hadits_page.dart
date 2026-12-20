import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/models/hadist_data.dart';
import 'package:masjid_app/pages/hadits/hadits_hari_ini.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/hadits_providers.dart';
import 'package:masjid_app/storage/hadits_bookmark_storage.dart';
import 'package:share_plus/share_plus.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Halaman Hadits (Stitch "Hudhud - Hadits"): Hadits Hari Ini, lanjutkan
/// baca, grid Kutubus Sittah, kartu Arbain Nawawi, dan tema populer.
class HaditsPage extends ConsumerWidget {
  const HaditsPage({super.key, this.today});

  /// Tanggal untuk memilih Hadits Hari Ini (null = sekarang). Untuk tes.
  final DateTime? today;

  static String _listRoute(String namaTabel, int noHdt) =>
      '${AppRoutes.haditsListRoute.replaceFirst(':id', namaTabel)}?mulai=$noHdt';

  static String _kitabRoute(ImamData book) => book.babCount > 0
      ? AppRoutes.haditsBab.replaceFirst(':id', book.namaTabel)
      : AppRoutes.haditsListRoute.replaceFirst(':id', book.namaTabel);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books =
        ref.watch(haditsBooksProvider).valueOrNull ?? const <ImamData>[];
    final byTable = {for (final b in books) b.namaTabel: b};
    final saved = ref.watch(haditsBookmarkProvider);
    final readCount = <String, int>{};
    for (final e in saved) {
      readCount[e.namaTabel] = (readCount[e.namaTabel] ?? 0) + 1;
    }
    final temas =
        (ref.watch(haditsTemaProvider).valueOrNull ?? const <HaditsTema>[])
            .where((t) => t.id != 0 && t.jumlah > 0)
            .toList();
    final others = books
        .where((b) =>
            !kKutubusSittah.contains(b.namaTabel) &&
            b.namaTabel != kArbainTable)
        .toList();
    final arbain = byTable[kArbainTable];

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: IbadahTopBar(
                title: i18n('hadits.hadits_5'),
                centerTitle: false,
                actions: [
                  IconButton(
                    tooltip: i18n('hadits.cari_hadits'),
                    onPressed: () => context.push(AppRoutes.haditsSearch),
                    icon: const Icon(Icons.search,
                        color: HudhudPlay.ink, size: 26),
                  ),
                  IconButton(
                    tooltip: i18n('hadits.hadits_tersimpan'),
                    onPressed: () =>
                        context.push('${AppRoutes.tersimpan}?tab=hadits'),
                    icon: const Icon(Icons.bookmark_border,
                        color: HudhudPlay.ink, size: 26),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: HudhudPlay.primary,
                onRefresh: () async {
                  ref.invalidate(haditsBooksProvider);
                  ref.invalidate(haditsTemaProvider);
                  ref.read(haditsBookmarkProvider.notifier).refresh();
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  children: [
                    _HaditsHariIniCard(today: today ?? DateTime.now()),
                    const SizedBox(height: 20),
                    _LanjutkanCard(
                      latest: saved.isEmpty ? null : saved.first,
                      onOpen: (table, no) =>
                          context.push(_listRoute(table, no)),
                    ),
                    const SizedBox(height: 24),
                    _SectionHeader(
                      title: i18n('hadits.kitab_hadits'),
                      trailing: i18n('hadits.kitab', args: {
                        'kKutubusSittah': '${kKutubusSittah.length + 1}'
                      }),
                    ),
                    const SizedBox(height: 12),
                    _KitabGrid(
                      tables: kKutubusSittah,
                      byTable: byTable,
                      readCount: readCount,
                      onOpen: (b) => context.push(_kitabRoute(b)),
                    ),
                    const SizedBox(height: 14),
                    _ArbainCard(
                      total: arbain?.hadits ?? kArbainTotal,
                      read: readCount[kArbainTable] ?? 0,
                      onTap: () => context.push(arbain != null
                          ? _kitabRoute(arbain)
                          : AppRoutes.haditsBab
                              .replaceFirst(':id', kArbainTable)),
                    ),
                    if (temas.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _SectionHeader(
                        title: i18n('hadits.tema_populer'),
                        trailing: i18n('hadits.lihat_semua'),
                        onTrailing: () => context.push(AppRoutes.haditsTema),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final t in temas.take(6))
                            _TemaChip(
                              label: t.nama,
                              onTap: () => context.push('/hadits/tema/${t.id}'),
                            ),
                        ],
                      ),
                    ],
                    if (others.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _SectionHeader(title: i18n('hadits.kitab_lainnya')),
                      const SizedBox(height: 12),
                      for (final b in others) ...[
                        _KitabRow(
                          book: b,
                          onTap: () => context.push(_kitabRoute(b)),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Hadits Hari Ini ───────────────────────────────────────────────────────

class _HaditsHariIniCard extends ConsumerWidget {
  const _HaditsHariIniCard({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final no = arbainNoForDay(today);
    final params = HaditsListParams(
        namaTabel: kArbainTable, limit: 1, mulai: no, akhir: no);
    final result = ref.watch(haditsListProvider(params));
    final hadits = result.valueOrNull?.items.firstOrNull;
    final done = ref.watch(
        dailyProgressProvider.select((p) => p.missionsDone.contains('hadits')));
    final bookmarked = ref.watch(haditsBookmarkProvider.select((list) =>
        list.any((e) =>
            e.namaTabel == kArbainTable && e.noHdt == no && e.isBookmark)));

    final quote = hadits == null ? null : haditsQuote(hadits.isiIndonesia);
    final grade = hadits == null ? null : haditsGrade(hadits.isiIndonesia);

    HaditsBookmarkData entry() => HaditsBookmarkData(
          namaTabel: kArbainTable,
          longNama: i18n('hadits.hadits_arba_in_an_nawawiyah'),
          noHdt: no,
          totalHadits: kArbainTotal,
          snippet: quote == null
              ? null
              : (quote.length > 80 ? '${quote.substring(0, 80)}...' : quote),
        );

    void open() => context.push(HaditsPage._listRoute(kArbainTable, no));

    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(i18n('hadits.hadits_hari_ini'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: hLabel(16, HudhudPlay.ink, weight: FontWeight.w800)),
              ),
              HPill(
                text: i18n('hadits.arbain_no', args: {'no': '$no'}),
                bg: const Color(0xFFF5EBE7),
                fg: HudhudPlay.inkMuted,
                size: 12,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              ),
              if (grade != null) ...[
                const SizedBox(width: 6),
                HPill(
                  text: tOr('hadits.grade.${grade.toLowerCase()}', grade),
                  bg: grade == 'Shahih'
                      ? HudhudPlay.tealSoft
                      : HudhudPlay.goldSoft,
                  fg: grade == 'Shahih' ? HudhudPlay.teal : HudhudPlay.gold,
                  size: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: hadits == null ? null : open,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              constraints: const BoxConstraints(minHeight: 100),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFBEFEB),
                borderRadius: BorderRadius.circular(16),
              ),
              child: hadits == null
                  ? (result.isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: HudhudPlay.primary))
                      : Text(i18n('hadits.hadits_belum_bisa_dimuat_tarik'),
                          textAlign: TextAlign.center, style: hBody(14)))
                  : Text(
                      hadits.isiArab.trim(),
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 24,
                        height: 1.9,
                        color: HudhudPlay.ink,
                      ),
                    ),
            ),
          ),
          if (quote != null) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: open,
              child: Text(
                '"$quote"',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: hBody(14).copyWith(height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              PlayButton.circle(
                icon: const Icon(Icons.share_outlined,
                    color: HudhudPlay.ink, size: 22),
                height: 42,
                semanticLabel: i18n('hadits.bagikan_hadits'),
                onPressed: hadits == null
                    ? null
                    : () => SharePlus.instance.share(ShareParams(
                            text: i18n('hadits.hadits_arba_in_an_nawawiyah_2',
                                args: {
                              'isiArab': '${hadits.isiArab.trim()}',
                              'isiIndonesia': '${hadits.isiIndonesia.trim()}',
                              'no': '$no'
                            }))),
              ),
              const SizedBox(width: 10),
              PlayButton.circle(
                icon: Icon(bookmarked ? Icons.bookmark : Icons.bookmark_border,
                    color: bookmarked ? HudhudPlay.primary : HudhudPlay.ink,
                    size: 22),
                height: 42,
                semanticLabel: bookmarked
                    ? i18n('hadits.hapus_dari_tersimpan')
                    : i18n('hadits.simpan_hadits'),
                onPressed: hadits == null
                    ? null
                    : () {
                        final saved = ref
                            .read(haditsBookmarkProvider.notifier)
                            .toggle(entry());
                        showIbadahToast(
                            context,
                            saved
                                ? i18n('hadits.hadits_disimpan')
                                : i18n('hadits.hadits_dilepas'));
                      },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PlayButton(
                  label: done
                      ? i18n('hadits.sudah_dibaca')
                      : i18n('hadits.sudah_dibaca_10_xp'),
                  height: 48,
                  labelSize: 14,
                  padding: 6,
                  fillColor: done ? HudhudPlay.teal : const Color(0xFFA0401F),
                  edgeColor:
                      done ? const Color(0xFF00504A) : const Color(0xFF7A2C12),
                  onPressed: hadits == null || done
                      ? null
                      : () {
                          final p = ref.read(dailyProgressProvider.notifier);
                          p.completeMission('hadits');
                          ref
                              .read(haditsBookmarkProvider.notifier)
                              .markRead(entry());
                          showIbadahToast(
                              context, i18n('hadits.alhamdulillah_10_xp'));
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Lanjutkan ─────────────────────────────────────────────────────────────

class _LanjutkanCard extends StatelessWidget {
  const _LanjutkanCard({required this.latest, required this.onOpen});

  final HaditsBookmarkData? latest;
  final void Function(String namaTabel, int noHdt) onOpen;

  @override
  Widget build(BuildContext context) {
    final e = latest;
    final has = e != null && e.isValid;
    final table = has ? e.namaTabel : kArbainTable;
    final no = has ? e.noHdt : 1;
    final kitab =
        kitabNama(table, has ? e.longNama : i18n('hadits.arbain_nawawi'));
    final detail = has
        ? (e.snippet ?? e.babIndonesia ?? '').replaceAll(RegExp(r'\s+'), ' ')
        : i18n('hadits.mulai_dari_hadits_pertama');
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                          color: Color(0xFFF5B82E), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                        has
                            ? i18n('hadits.lanjutkan')
                            : i18n('hadits.mulai_membaca'),
                        style: hLabel(18, HudhudPlay.ink,
                            weight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  i18n('hadits.hadits_ke', args: {
                    'kitab': '$kitab',
                    'no': '$no',
                    'detail': '${detail.isEmpty ? '' : ': $detail'}'
                  }),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: hBody(14),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          PlayButton(
            label: has ? i18n('hadits.start') : i18n('hadits.mulai'),
            height: 42,
            labelSize: 14,
            padding: 18,
            fillColor: const Color(0xFFA0401F),
            edgeColor: const Color(0xFF7A2C12),
            onPressed: () => onOpen(table, no),
          ),
        ],
      ),
    );
  }
}

// ─── Grid kitab ────────────────────────────────────────────────────────────

class _KitabStyle {
  const _KitabStyle(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

const _styles = <String, _KitabStyle>{
  'bukhari': _KitabStyle(HudhudPlay.primaryFixed, HudhudPlay.primary),
  'muslim': _KitabStyle(HudhudPlay.tealSoft, HudhudPlay.teal),
  'abudaud': _KitabStyle(HudhudPlay.goldSoft, HudhudPlay.gold),
  'tirmidzi': _KitabStyle(HudhudPlay.primaryFixed, HudhudPlay.primary),
  'nasai': _KitabStyle(HudhudPlay.tealSoft, HudhudPlay.teal),
  'ibnumajah': _KitabStyle(Color(0xFFF1E7E4), HudhudPlay.inkMuted),
};

const _barColors = <String, Color>{
  'bukhari': Color(0xFFA0401F),
  'muslim': HudhudPlay.teal,
  'abudaud': HudhudPlay.gold,
  'tirmidzi': HudhudPlay.primary,
  'nasai': HudhudPlay.teal,
  'ibnumajah': HudhudPlay.inkMuted,
};

class _KitabGrid extends StatelessWidget {
  const _KitabGrid({
    required this.tables,
    required this.byTable,
    required this.readCount,
    required this.onOpen,
  });

  final List<String> tables;
  final Map<String, ImamData> byTable;
  final Map<String, int> readCount;
  final void Function(ImamData book) onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tables.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 14));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _cell(tables[i])),
            const SizedBox(width: 14),
            Expanded(
                child: i + 1 < tables.length
                    ? _cell(tables[i + 1])
                    : const SizedBox()),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }

  Widget _cell(String table) {
    final book = byTable[table];
    final style = _styles[table]!;
    final read = readCount[table] ?? 0;
    final total = book?.hadits ?? 0;
    return TactileCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      semanticLabel: kitabNama(table, table),
      onTap: book == null ? null : () => onOpen(book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BookIcon(bg: style.bg, fg: style.fg, size: 36),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(kitabNama(table, book?.longNama ?? table),
                maxLines: 1,
                style: hLabel(14, HudhudPlay.ink, weight: FontWeight.w700)),
          ),
          const SizedBox(height: 2),
          Text(
              total > 0
                  ? i18n('hadits.hadits_6',
                      args: {'total': '${formatRibuan(total)}'})
                  : '…',
              style: hBody(12)),
          const SizedBox(height: 12),
          _Bar(
            value: total == 0 || read == 0
                ? 0
                : (read / total).clamp(0.08, 1.0).toDouble(),
            color: _barColors[table]!,
          ),
        ],
      ),
    );
  }
}

class _BookIcon extends StatelessWidget {
  const _BookIcon({required this.bg, required this.fg, this.size = 40});

  final Color bg;
  final Color fg;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Icon(Icons.menu_book_outlined, color: fg, size: size * 0.6),
      );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});

  final double value;
  final Color color;
  static const double height = 8;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Container(color: const Color(0xFFF5EBE7)),
              FractionallySizedBox(
                widthFactor: value,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

// ─── Arbain Nawawi ─────────────────────────────────────────────────────────

class _ArbainCard extends StatelessWidget {
  const _ArbainCard(
      {required this.total, required this.read, required this.onTap});

  final int total;
  final int read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = read.clamp(0, total).toInt();
    return TactileCard(
      radius: 16,
      borderColor: const Color(0xFFF5B82E),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      semanticLabel: i18n('hadits.arbain_nawawi_dari_dibaca',
          args: {'done': '$done', 'total': '$total'}),
      onTap: onTap,
      child: Row(
        children: [
          const _BookIcon(
              bg: HudhudPlay.goldSoft, fg: HudhudPlay.gold, size: 44),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i18n('hadits.arbain_nawawi'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: hLabel(16, HudhudPlay.ink, weight: FontWeight.w800)),
                Text(i18n('hadits.hadits_6', args: {'total': '$total'}),
                    style: hBody(12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                HPill(
                  text: '$done/$total',
                  bg: HudhudPlay.goldSoft,
                  fg: HudhudPlay.goldInk,
                  size: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                ),
                const SizedBox(height: 8),
                _Bar(
                  value: total == 0 ? 0 : done / total,
                  color: const Color(0xFFF5B82E),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Lain-lain ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing, this.onTrailing});

  final String title;
  final String? trailing;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(title,
                style: hLabel(18, HudhudPlay.ink, weight: FontWeight.w700)),
          ),
          if (trailing != null)
            GestureDetector(
              onTap: onTrailing,
              child: Text(trailing!,
                  style: hLabel(
                      12,
                      onTrailing == null
                          ? HudhudPlay.inkMuted
                          : HudhudPlay.primary)),
            ),
        ],
      );
}

class _TemaChip extends StatelessWidget {
  const _TemaChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TactileCard(
        radius: 999,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        onTap: onTap,
        semanticLabel: i18n('hadits.tema', args: {'label': '$label'}),
        child: Text(label, style: hLabel(14, HudhudPlay.ink)),
      );
}

class _KitabRow extends StatelessWidget {
  const _KitabRow({required this.book, required this.onTap});

  final ImamData book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TactileCard(
        radius: 16,
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: onTap,
        semanticLabel: book.longNama,
        child: Row(
          children: [
            const _BookIcon(
                bg: Color(0xFFF1E7E4), fg: HudhudPlay.inkMuted, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kitabNama(book.namaTabel, book.longNama),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hLabel(14, HudhudPlay.ink)),
                  Text(
                      i18n('hadits.hadits_2',
                          args: {'hadits': '${formatRibuan(book.hadits)}'}),
                      style: hBody(12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: HudhudPlay.hint),
          ],
        ),
      );
}
