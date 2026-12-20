import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/quran/ayat_bookmark_meta.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/doa_harian_data.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/liga/liga_widgets.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/pages/quran/tafsir/tafsir_page.dart';
import 'package:masjid_app/providers/hadits_providers.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/storage/hadits_bookmark_storage.dart';
import 'package:masjid_app/storage/quran_storage.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Kunci doa tersimpan (sama dengan layar Doa Harian).
const kDoaBookmarkKey = 'hh_doa_bookmark';

/// Jam untuk teks "2 jam lalu" (dapat diganti di screenshot).
final tersimpanClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Revisi label/catatan ayat agar daftar dibangun ulang.
final ayatMetaRevisionProvider = StateProvider<int>((ref) => 0);

enum _Tab { ayat, doa, hadits }

/// Koleksi tersimpan (Stitch "Hudhud - Bookmark"): ayat dengan label dan
/// catatan, doa, dan hadits.
class TersimpanPage extends ConsumerStatefulWidget {
  const TersimpanPage({super.key, this.initialTab});

  /// 'ayat', 'doa' atau 'hadits' (query `?tab=`).
  final String? initialTab;

  @override
  ConsumerState<TersimpanPage> createState() => _TersimpanPageState();
}

class _TersimpanPageState extends ConsumerState<TersimpanPage> {
  late _Tab _tab = _Tab.values
      .firstWhere((t) => t.name == widget.initialTab, orElse: () => _Tab.ayat);
  AyatTag? _tag;
  bool _newestFirst = true;
  bool _searching = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 64,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: i18n('quran.kembali'),
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back, color: HudhudPlay.ink),
                    ),
                    Expanded(
                      child: _searching
                          ? TextField(
                              autofocus: true,
                              onChanged: (v) => setState(() => _query = v),
                              style: HudhudPlay.text(16),
                              decoration: InputDecoration(
                                hintText:
                                    i18n('quran.cari_surah_doa_atau_hadits'),
                                hintStyle:
                                    HudhudPlay.text(16, color: HudhudPlay.hint),
                                border: InputBorder.none,
                              ),
                            )
                          : Text(i18n('quran.tersimpan'),
                              textAlign: TextAlign.center,
                              style: HudhudPlay.text(22,
                                  weight: FontWeight.w800, height: 28 / 22)),
                    ),
                    IconButton(
                      tooltip: _searching
                          ? i18n('quran.tutup_pencarian')
                          : i18n('quran.cari'),
                      onPressed: () => setState(() {
                        _searching = !_searching;
                        _query = '';
                      }),
                      icon: Icon(_searching ? Icons.close : Icons.search,
                          color: HudhudPlay.ink),
                    ),
                    IconButton(
                      tooltip: _newestFirst
                          ? i18n('quran.urutkan_terlama_dulu')
                          : i18n('quran.urutkan_terbaru_dulu'),
                      onPressed: () =>
                          setState(() => _newestFirst = !_newestFirst),
                      icon: Icon(
                          _newestFirst ? Icons.sort : Icons.sort_by_alpha,
                          color: HudhudPlay.ink),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: _Segmented(
                value: _tab,
                onChanged: (t) => setState(() => _tab = t),
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _Tab.ayat => _AyatTab(
                    tag: _tag,
                    query: _query,
                    newestFirst: _newestFirst,
                    onTag: (t) => setState(() => _tag = t),
                  ),
                _Tab.doa => _DoaTab(query: _query, newestFirst: _newestFirst),
                _Tab.hadits =>
                  _HaditsTab(query: _query, newestFirst: _newestFirst),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.onChanged});

  final _Tab value;
  final ValueChanged<_Tab> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: BerandaColors.surfaceHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: HudhudPlay.outline, width: 2),
        ),
        child: Row(
          children: [
            for (final (t, label) in [
              (_Tab.ayat, i18n('quran.ayat_10')),
              (_Tab.doa, i18n('quran.doa')),
              (_Tab.hadits, i18n('quran.hadits')),
            ])
              Expanded(
                child: Semantics(
                  button: true,
                  selected: t == value,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onChanged(t);
                    },
                    child: Container(
                      height: 40,
                      padding: EdgeInsets.only(bottom: t == value ? 3 : 0),
                      decoration: BoxDecoration(
                        color: t == value
                            ? BerandaColors.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t == value
                              ? BerandaColors.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(label,
                            style: ligaLabel(16,
                                t == value ? Colors.white : HudhudPlay.inkMuted,
                                weight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

// ---------------------------------------------------------------- Ayat

({Color bg, Color fg, Color dot}) _tagColors(AyatTag? t) => switch (t) {
      AyatTag.favorit => (
          bg: BerandaColors.primaryFixed,
          fg: BerandaColors.primary,
          dot: BerandaColors.primaryContainer
        ),
      AyatTag.hafalan => (
          bg: BerandaColors.tertiaryFixed,
          fg: const Color(0xFF5D4200),
          dot: BerandaColors.tertiaryFixedDim
        ),
      AyatTag.renungan => (
          bg: BerandaColors.secondaryContainer,
          fg: BerandaColors.onSecondaryFixedVariant,
          dot: BerandaColors.secondary
        ),
      null => (
          bg: BerandaColors.surfaceHigh,
          fg: HudhudPlay.inkMuted,
          dot: HudhudPlay.hint
        ),
    };

class _AyatTab extends ConsumerWidget {
  const _AyatTab({
    required this.tag,
    required this.query,
    required this.newestFirst,
    required this.onTag,
  });

  final AyatTag? tag;
  final String query;
  final bool newestFirst;
  final ValueChanged<AyatTag?> onTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(ayatMetaRevisionProvider);
    final tilawah = ref.watch(tilawahProvider);
    final meta = AyatBookmarkMetaStore.all();
    final keys = newestFirst
        ? tilawah.bookmarks.reversed.toList()
        : tilawah.bookmarks.toList();
    int count(AyatTag t) => keys.where((k) => meta[k]?.tag == t).length;
    var shown = [
      for (final k in keys)
        if (tag == null || meta[k]?.tag == tag) k,
    ];
    final q = query.trim().toLowerCase();

    final last = QuranStorage().getLastRead();
    final lastSurah = last['surat'] as int? ?? 0;
    final now = ref.watch(tersimpanClockProvider)();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              _FilterChip(
                label:
                    i18n('quran.semua', args: {'keysCount': '${keys.length}'}),
                selected: tag == null,
                dark: true,
                onTap: () => onTag(null),
              ),
              for (final t in AyatTag.values)
                _FilterChip(
                  label: '${t.label} (${count(t)})',
                  dot: _tagColors(t).dot,
                  selected: tag == t,
                  onTap: () => onTag(tag == t ? null : t),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (lastSurah > 0 && q.isEmpty) ...[
          _LastReadCard(
            name: '${last['namaSurat'] ?? 'Surah $lastSurah'}',
            ayat: last['ayat'] as int? ?? 1,
            at: last['at'] is int
                ? DateTime.fromMillisecondsSinceEpoch(last['at'] as int)
                : null,
            now: now,
            onContinue: () => context.push(
                bacaSurahRoute(lastSurah, ayat: last['ayat'] as int? ?? 1)),
          ),
          const SizedBox(height: 16),
        ],
        if (keys.isEmpty)
          _EmptyState(
            icon: Icons.bookmark_border_rounded,
            text: i18n('quran.belum_ada_ayat_tersimpan'),
          ),
        for (final k in shown)
          _AyatSavedCard(
            key: ValueKey(k),
            keyId: k,
            meta: meta[k] ?? const AyatBookmarkMeta(),
            query: q,
          ),
        const SizedBox(height: 4),
        _HintCard(text: i18n('quran.tekan_lama_ayat_untuk_menyimpan')),
      ],
    );
  }
}

class _LastReadCard extends StatelessWidget {
  const _LastReadCard({
    required this.name,
    required this.ayat,
    required this.at,
    required this.now,
    required this.onContinue,
  });

  final String name;
  final int ayat;
  final DateTime? at;
  final DateTime now;
  final VoidCallback onContinue;

  String get _ago {
    final t = at;
    if (t == null) return i18n('quran.lanjutkan_bacaanmu');
    final d = now.difference(t);
    if (d.inMinutes < 1) return i18n('quran.baru_saja');
    if (d.inHours < 1)
      return i18n('quran.menit_lalu', args: {'inMinutes': '${d.inMinutes}'});
    if (d.inDays < 1)
      return i18n('quran.jam_lalu', args: {'inHours': '${d.inHours}'});
    return i18n('quran.hari_lalu', args: {'inDays': '${d.inDays}'});
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
        decoration: BoxDecoration(
          color: BerandaColors.primaryFixed,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: BerandaColors.primaryFixedDim, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('quran.terakhir_dibaca_2'),
                      style:
                          ligaLabel(12, BerandaColors.onPrimaryFixedVariant)),
                  const SizedBox(height: 2),
                  Text('$name : $ayat',
                      style: HudhudPlay.text(18,
                          weight: FontWeight.w800,
                          color: BerandaColors.onPrimaryFixed,
                          height: 24 / 18)),
                  const SizedBox(height: 2),
                  Text(_ago,
                      style: HudhudPlay.text(12,
                          color: BerandaColors.onPrimaryFixedVariant)),
                ],
              ),
            ),
            PlayButton(
              label: i18n('quran.lanjut'),
              height: 48,
              padding: 22,
              trailing: const Icon(Icons.play_arrow_outlined,
                  color: Colors.white, size: 20),
              onPressed: onContinue,
            ),
          ],
        ),
      );
}

class _AyatSavedCard extends ConsumerWidget {
  const _AyatSavedCard({
    super.key,
    required this.keyId,
    required this.meta,
    required this.query,
  });

  final String keyId;
  final AyatBookmarkMeta meta;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parts = keyId.split(':');
    final surah = int.tryParse(parts.first) ?? 1;
    final ayat = int.tryParse(parts.last) ?? 1;
    final d = ref.watch(surahReadingProvider(surah)).valueOrNull;
    final v =
        (d != null && ayat <= d.verses.length) ? d.verses[ayat - 1] : null;
    final name = d?.name ?? i18n('quran.surah_2', args: {'surah': '$surah'});
    if (query.isNotEmpty &&
        !'$name $ayat ${v?.arti ?? ''} ${meta.note}'
            .toLowerCase()
            .contains(query)) {
      return const SizedBox.shrink();
    }
    final c = _tagColors(meta.tag);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: () => context.push(bacaSurahRoute(surah, ayat: ayat)),
        onLongPress: () => showAyatSaveSheet(context, ref, surah, ayat),
        child: PlayCard(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text('$name : $ayat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HudhudPlay.text(18,
                                  weight: FontWeight.w800, height: 24 / 18)),
                        ),
                        if (meta.tag != null) ...[
                          const SizedBox(width: 8),
                          LigaPill(text: meta.tag!.label, bg: c.bg, fg: c.fg),
                        ],
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: i18n('quran.pilihan'),
                    icon: const Icon(Icons.more_vert, color: HudhudPlay.ink),
                    onSelected: (v) {
                      switch (v) {
                        case 'label':
                          showAyatSaveSheet(context, ref, surah, ayat);
                        case 'tafsir':
                          context.push(tafsirRoute(surah, ayat));
                        case 'hapus':
                          ref
                              .read(tilawahProvider.notifier)
                              .toggleBookmark(surah, ayat);
                          AyatBookmarkMetaStore.put(
                              keyId, const AyatBookmarkMeta());
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: 'label',
                          child: Text(i18n('quran.ubah_label_catatan'))),
                      PopupMenuItem(
                          value: 'tafsir',
                          child: Text(i18n('quran.buka_tafsir'))),
                      PopupMenuItem(
                          value: 'hapus', child: Text(i18n('quran.hapus'))),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    if (v == null)
                      const SizedBox(
                          height: 48,
                          child: Center(
                              child: CircularProgressIndicator(
                                  color: HudhudPlay.primary)))
                    else ...[
                      Text(v.arab.trim(),
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: arabicStyle(24,
                              height: 1.9, weight: FontWeight.w400)),
                      const SizedBox(height: 12),
                      Text(v.arti,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HudhudPlay.text(13,
                                  color: HudhudPlay.inkMuted, height: 20 / 13)
                              .copyWith(fontFamilyFallback: const ['Roboto'])),
                    ],
                    if (meta.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: BerandaColors.surfaceLow,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.edit_outlined,
                                size: 16, color: BerandaColors.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(meta.note,
                                  style: HudhudPlay.text(13,
                                          color: HudhudPlay.inkMuted)
                                      .copyWith(fontStyle: FontStyle.italic)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lembar simpan ayat: pilih label dan tulis catatan. Ayat ikut disimpan
/// bila belum tersimpan.
Future<void> showAyatSaveSheet(
    BuildContext context, WidgetRef ref, int surah, int ayat) async {
  final key = '$surah:$ayat';
  final current = AyatBookmarkMetaStore.of(key);
  var tag = current.tag;
  final note = TextEditingController(text: current.note);
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(i18n('quran.simpan_ayat', args: {'ayat': '$ayat'}),
                style: HudhudPlay.text(18, weight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final t in AyatTag.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: tag == t,
                    selectedColor: _tagColors(t).bg,
                    onSelected: (v) => setSheet(() => tag = v ? t : null),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              maxLength: 120,
              decoration: InputDecoration(
                hintText: i18n('quran.catatan_opsional_mis_ayat_penguat'),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
            PlayButton(
              label: i18n('quran.simpan'),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    ),
  );
  final text = note.text;
  note.dispose();
  if (saved != true) return;
  if (!ref.read(tilawahProvider).isBookmarked(surah, ayat)) {
    ref.read(tilawahProvider.notifier).toggleBookmark(surah, ayat);
  }
  AyatBookmarkMetaStore.put(key, AyatBookmarkMeta(tag: tag, note: text));
  ref.read(ayatMetaRevisionProvider.notifier).state++;
}

// ---------------------------------------------------------------- Doa

class _DoaTab extends StatelessWidget {
  const _DoaTab({required this.query, required this.newestFirst});

  final String query;
  final bool newestFirst;

  @override
  Widget build(BuildContext context) {
    final ids = (PreferencesService.getString(kDoaBookmarkKey) ?? '')
        .split(',')
        .where((e) => e.isNotEmpty)
        .toList();
    final ordered = newestFirst ? ids.reversed.toList() : ids;
    final q = query.trim().toLowerCase();
    final list = [
      for (final id in ordered)
        ...DoaHarianData.all.where((d) =>
            d.id == id &&
            (q.isEmpty || '${d.judul} ${d.arti}'.toLowerCase().contains(q))),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        if (list.isEmpty)
          _EmptyState(
            icon: Icons.volunteer_activism_outlined,
            text: i18n('quran.belum_ada_doa_tersimpan_ketuk'),
          ),
        for (final d in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: GestureDetector(
              onTap: () => context.push(AppRoutes.doa),
              child: PlayCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(d.judul,
                        style: HudhudPlay.text(18,
                            weight: FontWeight.w800, height: 24 / 18)),
                    const SizedBox(height: 10),
                    Text(d.arab,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: arabicStyle(24,
                            height: 1.9, weight: FontWeight.w400)),
                    const SizedBox(height: 10),
                    Text(d.arti,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: HudhudPlay.text(14,
                            color: HudhudPlay.inkMuted, height: 20 / 14)),
                    const SizedBox(height: 6),
                    Text(d.sumber,
                        style: ligaLabel(12, BerandaColors.secondary)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// -------------------------------------------------------------- Hadits

class _HaditsTab extends ConsumerWidget {
  const _HaditsTab({required this.query, required this.newestFirst});

  final String query;
  final bool newestFirst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(haditsBookmarkProvider);
    final q = query.trim().toLowerCase();
    var list = HaditsBookmarkStorage.getBookmarks()
        .where((h) =>
            q.isEmpty ||
            '${h.longNama} ${h.noHdt} ${h.snippet ?? ''}'
                .toLowerCase()
                .contains(q))
        .toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    if (!newestFirst) list = list.reversed.toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        if (list.isEmpty)
          _EmptyState(
            icon: Icons.chrome_reader_mode_outlined,
            text: i18n('quran.belum_ada_hadits_tersimpan_ketuk'),
          ),
        for (final h in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: GestureDetector(
              onTap: () => context.push(
                  '${AppRoutes.haditsListRoute.replaceFirst(':id', h.namaTabel)}'
                  '?mulai=${h.noHdt}'),
              child: PlayCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        i18n('quran.no', args: {
                          'longNama': '${h.longNama}',
                          'noHdt': '${h.noHdt}'
                        }),
                        style: HudhudPlay.text(18,
                            weight: FontWeight.w800, height: 24 / 18)),
                    if ((h.babIndonesia ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(h.babIndonesia!,
                          style: ligaLabel(12, BerandaColors.secondary)),
                    ],
                    if ((h.snippet ?? '').isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(h.snippet!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: HudhudPlay.text(14,
                              color: HudhudPlay.inkMuted, height: 20 / 14)),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// -------------------------------------------------------------- shared

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dot,
    this.dark = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dot;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fill = selected
        ? (dark ? HudhudPlay.ink : BerandaColors.primaryContainer)
        : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: selected ? fill : HudhudPlay.outline, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dot != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: dot, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: ligaLabel(
                        12, selected ? Colors.white : HudhudPlay.ink,
                        weight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashedBorder(),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: BerandaColors.surfaceLow,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: HudhudPlay.outline, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                    fit: BoxFit.cover),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Text(text,
                    style: HudhudPlay.text(15, color: HudhudPlay.inkMuted)),
              ),
            ],
          ),
        ),
      );
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rrect =
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(rrect.deflate(1));
    final paint = Paint()
      ..color = BerandaColors.primaryFixedDim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => false;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: PlayCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(icon, size: 36, color: HudhudPlay.inkMuted),
              const SizedBox(height: 8),
              Text(text,
                  textAlign: TextAlign.center,
                  style: HudhudPlay.text(14, color: HudhudPlay.inkMuted)),
            ],
          ),
        ),
      );
}
