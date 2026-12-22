import 'package:masjid_app/components/hudhud_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/worship/worship_reader_scaffold.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/hadits/hadits_hari_ini.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/components/worship/worship_share_helper.dart';
import 'package:masjid_app/components/worship/worship_state_views.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/models/hadist_data.dart';
import 'package:masjid_app/pages/hadits/component/hadits_font_size_modal.dart';
import 'package:masjid_app/pages/hadits/component/hadits_jump_sheet.dart';
import 'package:masjid_app/providers/hadits_providers.dart';
import 'package:masjid_app/providers/hadits_ui_settings_provider.dart';
import 'package:masjid_app/storage/hadits_bookmark_storage.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class HaditsListPage extends ConsumerStatefulWidget {
  const HaditsListPage({super.key});

  @override
  ConsumerState<HaditsListPage> createState() => _HaditsListPageState();
}

class _HaditsListPageState extends ConsumerState<HaditsListPage> {
  late String _namaTabel;

  int? _queryMulai;
  int? _queryAkhir;
  int? _babId;

  int _currentPage = 1;
  static const int _limit = 20;

  String? _markedKey;
  final ScrollController _scrollController = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = GoRouterState.of(context);
    _namaTabel = state.pathParameters['id'] ?? '';
    final q = state.uri.queryParameters;
    _queryMulai = int.tryParse(q['mulai'] ?? '');
    _queryAkhir = int.tryParse(q['akhir'] ?? '');
    _babId = int.tryParse(q['bab'] ?? '');
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  ImamData? _findBook(List<ImamData> books) {
    for (final b in books) {
      if (b.namaTabel == _namaTabel) return b;
    }
    return null;
  }

  HaditsBab? _findBab(List<HaditsBab> babs) {
    if (_babId == null) return null;
    for (final b in babs) {
      if (b.id == _babId) return b;
    }
    return null;
  }

  void _goToPage(int page) {
    if (page > _currentPage) {
      // Lanjut ke halaman berikutnya = sudah membaca halaman ini: misi harian.
      final p = ref.read(dailyProgressProvider.notifier);
      if (!ref.read(dailyProgressProvider).missionsDone.contains('hadits')) {
        p.completeMission('hadits');
        HudhudToast.showToast(
          msg: i18n('hadits.alhamdulillah_10_xp'),
          backgroundColor: HudhudPlay.primary,
          textColor: Colors.white,
        );
      }
    }
    setState(() => _currentPage = page);
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  void _markRead(HaditsPageResult result, ImamData? book, HaditsBab? bab) {
    if (result.items.isEmpty) return;
    final key =
        '$_namaTabel#${bab?.id}#${_queryMulai ?? 0}#${result.pagination.total}';
    if (_markedKey == key) return;
    _markedKey = key;

    final first = result.items.first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(haditsBookmarkProvider.notifier).markRead(
            HaditsBookmarkData(
              namaTabel: _namaTabel,
              longNama: book?.longNama ??
                  i18n('hadits.hadits_7',
                      args: {'_namaTabel': '${_namaTabel.toUpperCase()}'}),
              babIndonesia: bab?.nama,
              noHdt: first.noHdt,
              totalHadits: result.pagination.total,
              snippet: _snippet(first.isiIndonesia),
            ),
          );
    });
  }

  static String _snippet(String text) =>
      text.length > 80 ? '${text.substring(0, 80)}...' : text;

  void _jumpTo(String namaTabel, int noHdt) {
    if (namaTabel == _namaTabel) {
      context.pushReplacement(
        '${AppRoutes.haditsListRoute.replaceFirst(':id', namaTabel)}?mulai=$noHdt',
      );
    } else {
      context.push(
        '${AppRoutes.haditsListRoute.replaceFirst(':id', namaTabel)}?mulai=$noHdt',
      );
    }
  }

  void _saveBookmark(
      HaditsData hadits, int total, ImamData? book, HaditsBab? bab) {
    final data = HaditsBookmarkData(
      namaTabel: _namaTabel,
      longNama: book?.longNama ??
          i18n('hadits.hadits_7',
              args: {'_namaTabel': '${_namaTabel.toUpperCase()}'}),
      babIndonesia: bab?.nama,
      noHdt: hadits.noHdt,
      totalHadits: total,
      snippet: _snippet(hadits.isiIndonesia),
    );
    final saved = ref.read(haditsBookmarkProvider.notifier).toggle(data);
    HudhudToast.showToast(
      msg: saved
          ? i18n('hadits.disimpan_ke_tanda_baca_no',
              args: {'noHdt': '${hadits.noHdt}'})
          : i18n('hadits.tanda_baca_dilepas_tetap_ada'),
      backgroundColor:
          saved ? const Color(0xFFD06A4C) : const Color(0xFF4A5568),
      textColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    final books =
        ref.watch(haditsBooksProvider).valueOrNull ?? const <ImamData>[];
    final babs = ref.watch(haditsBabProvider(_namaTabel)).valueOrNull ??
        const <HaditsBab>[];
    final book = _findBook(books);
    final bab = _findBab(babs);
    final longNama = book?.longNama ??
        i18n('hadits.hadits_7',
            args: {'_namaTabel': '${_namaTabel.toUpperCase()}'});

    final params = HaditsListParams(
      namaTabel: _namaTabel,
      page: _currentPage,
      limit: _limit,
      mulai: bab?.noAwal ?? _queryMulai,
      akhir: bab?.noAkhir ?? _queryAkhir,
    );

    final asyncResult = ref.watch(haditsListProvider(params));
    final uiSettings = ref.watch(haditsUiSettingsProvider);

    _markRead(
      asyncResult.valueOrNull ??
          const HaditsPageResult(
            items: [],
            pagination: HaditsPagination(
                page: 1, limit: _limit, total: 0, totalPages: 1),
          ),
      book,
      bab,
    );

    final total = asyncResult.valueOrNull?.pagination.total ?? book?.hadits;
    final subtitle = total != null && total > 0
        ? i18n('hadits.hadits_6', args: {'total': formatRibuan(total)})
        : i18n('hadits.memuat_hadits');
    final pagination = asyncResult.valueOrNull?.pagination;

    return WorshipReaderScaffold(
      title: kitabNama(_namaTabel, longNama),
      subtitle: subtitle,
      actions: [
        _Tactile(
          size: 40,
          radius: 12,
          tooltip: i18n('hadits.list_daftar_bab'),
          onTap: () => showHaditsJumpSheet(
            context: context,
            namaTabel: _namaTabel,
            longNama: longNama,
            totalHadits: pagination?.total ?? book?.hadits ?? 0,
            listBooks: books,
            onJump: (no) => _jumpTo(_namaTabel, no),
            onSelectKitab: (t) => _jumpTo(t, 1),
          ),
          child: Icon(Icons.toc, size: 20, color: HudhudPlay.ink),
        ),
        _Tactile(
          size: 40,
          radius: 12,
          tooltip: i18n('hadits.pengaturan_teks'),
          onTap: () => HaditsFontSizeModal.show(context),
          child: Text('T',
              style: HudhudPlay.text(17,
                  weight: FontWeight.w800, color: HudhudPlay.primary)),
        ),
      ],
      bottomNavigationBar:
          pagination == null ? null : _buildPagination(pagination),
      body: asyncResult.when(
        data: (result) => _buildBody(result, uiSettings, book, bab, longNama,
            isLoading: false),
        loading: () => _buildBody(
          HaditsPageResult(
            items: List.generate(
              3,
              (i) => HaditsData(
                noHdt: i + 1,
                isiArab: 'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
                isiIndonesia:
                    i18n('hadits.teks_terjemahan_hadits_sedang_dimuat'),
              ),
            ),
            pagination: const HaditsPagination(
                page: 1, limit: _limit, total: 0, totalPages: 1),
          ),
          uiSettings,
          book,
          bab,
          longNama,
          isLoading: true,
        ),
        error: (_, __) => WorshipErrorView(
          title: i18n('hadits.gagal_memuat_hadits'),
          message: i18n('hadits.silakan_periksa_koneksi_dan_coba'),
          onRetry: () => ref.invalidate(haditsListProvider(params)),
        ),
      ),
    );
  }

  Widget _buildBody(
    HaditsPageResult result,
    HaditsUiSettings uiSettings,
    ImamData? book,
    HaditsBab? bab,
    String longNama, {
    required bool isLoading,
  }) {
    if (!isLoading && result.items.isEmpty) {
      return WorshipEmptyView(
        title: i18n('hadits.hadits_tidak_ditemukan'),
        message: i18n('hadits.belum_ada_data_untuk_kategori'),
        icon: LucideIcons.bookOpen,
      );
    }

    return Skeletonizer(
      enabled: isLoading,
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: result.items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (ctx, i) {
          if (i == 0) return _buildStrip(result, bab);
          return _buildHaditsCard(result.items[i - 1], result.pagination.total,
              uiSettings, book, bab, longNama);
        },
      ),
    );
  }

  /// Strip konteks bab + chip XP (di bawah header, seperti Stitch).
  Widget _buildStrip(HaditsPageResult result, HaditsBab? bab) {
    final done = ref.watch(
        dailyProgressProvider.select((p) => p.missionsDone.contains('hadits')));
    final first = result.items.isEmpty ? 0 : result.items.first.noHdt;
    final last = result.items.isEmpty ? 0 : result.items.last.noHdt;
    final title = bab != null
        ? i18n('hadits.list_stripBab',
            args: {'urutan': '${bab.urutan}', 'nama': bab.nama})
        : i18n('hadits.list_stripSemua');
    final range = i18n('hadits.list_rentang', args: {
      'noAwal': '${bab?.noAwal ?? first}',
      'noAkhir': '${bab?.noAkhir ?? last}'
    });
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _soft,
        border: Border.all(color: HudhudPlay.outline, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: HudhudPlay.tealSoft.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: HudhudPlay.teal.withValues(alpha: 0.3), width: 1),
            ),
            child: Icon(Icons.menu_book,
                size: 18,
                color: HudhudPlay.dark
                    ? HudhudPlay.teal
                    : const Color(0xFF005046)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(12,
                        weight: FontWeight.w800, height: 16 / 12)),
                Text(range,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(11,
                        weight: FontWeight.w600,
                        color: HudhudPlay.inkMuted,
                        height: 14 / 11)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: HudhudPlay.goldSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: HudhudPlay.gold.withValues(alpha: 0.3), width: 1),
            ),
            child: Text(
                done ? i18n('hadits.list_xp_selesai') : i18n('hadits.list_xp_chip'),
                style: HudhudPlay.text(11,
                    weight: FontWeight.w800,
                    color: HudhudPlay.dark
                        ? HudhudPlay.goldInk
                        : const Color(0xFF5D4200),
                    height: 14 / 11)),
          ),
        ],
      ),
    );
  }

  static Color get _soft =>
      HudhudPlay.dark ? const Color(0xFF2E2320) : const Color(0xFFF7F3EE);

  /// "Dari Abu Hurairah radhiyallahu 'anhu bahwasanya …" →
  /// (perawi, sisa teks). `null` bila polanya tidak jelas.
  static (String, String)? _splitNarrator(String text) {
    final t = text.trim();
    final id = RegExp(
        r"^(?:Dari|Diriwayatkan dari)\s+(.{2,60}?\s+radhiyallahu\s+['‘’`]anh\w*)[,:]?\s+(.{10,})$",
        dotAll: true,
        caseSensitive: false);
    final en = RegExp(
        r'^On the authority of\s+(.{2,60}?)\s*\(may Allah be pleased with [^)]{2,30}\)[:,]?\s+(.{10,})$',
        dotAll: true,
        caseSensitive: false);
    final m = id.firstMatch(t) ?? en.firstMatch(t);
    if (m == null) return null;
    final rest = m.group(2)!.trim();
    return (m.group(1)!.trim(), rest[0].toUpperCase() + rest.substring(1));
  }

  Widget _buildHaditsCard(
    HaditsData hadits,
    int total,
    HaditsUiSettings uiSettings,
    ImamData? book,
    HaditsBab? bab,
    String longNama,
  ) {
    final isBookmarked = ref.watch(haditsBookmarkProvider).any(
          (e) =>
              e.namaTabel == _namaTabel &&
              e.noHdt == hadits.noHdt &&
              e.isBookmark,
        );
    final grade = haditsGrade(hadits.isiIndonesia);
    final narrator = _splitNarrator(hadits.isiIndonesia);
    final body = narrator?.$2 ?? hadits.isiIndonesia.trim();
    final title = i18n('hadits.no_2',
        args: {'longNama': longNama, 'noHdt': '${hadits.noHdt}'});

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HudhudPlay.surface,
        border: Border.all(color: HudhudPlay.outline, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: HudhudPlay.primaryFixed,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: HudhudPlay.primary.withValues(alpha: 0.25),
                      width: 1),
                ),
                child: Text(
                  i18n('hadits.no', args: {'noHdt': '${hadits.noHdt}'}),
                  style: HudhudPlay.text(12,
                      weight: FontWeight.w800,
                      color: HudhudPlay.dark
                          ? const Color(0xFFFFDBD1)
                          : const Color(0xFF80290E),
                      height: 16 / 12),
                ),
              ),
              if (grade != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: HudhudPlay.tealSoft.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    tOr('hadits.grade.$grade', grade),
                    style: HudhudPlay.text(11,
                        weight: FontWeight.w800,
                        color: HudhudPlay.dark
                            ? HudhudPlay.teal
                            : const Color(0xFF005046),
                        height: 14 / 11),
                  ),
                ),
              ],
              const Spacer(),
              _Tactile(
                size: 36,
                radius: 12,
                active: isBookmarked,
                tooltip: i18n('hadits.bookmark'),
                onTap: () => _saveBookmark(hadits, total, book, bab),
                child: Icon(
                    isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                    size: 18,
                    color:
                        isBookmarked ? HudhudPlay.primary : HudhudPlay.inkMuted),
              ),
              const SizedBox(width: 6),
              _Tactile(
                size: 36,
                radius: 12,
                tooltip: i18n('hadits.salin_hadits'),
                onTap: () => WorshipShareHelper.copyItem(
                  title: title,
                  arabic: hadits.isiArab,
                  translation: hadits.isiIndonesia,
                ),
                child: Icon(Icons.content_copy,
                    size: 18, color: HudhudPlay.inkMuted),
              ),
              const SizedBox(width: 6),
              _Tactile(
                size: 36,
                radius: 12,
                tooltip: i18n('hadits.bagikan_hadits_2'),
                onTap: () => WorshipShareHelper.shareItem(
                  title: title,
                  arabic: hadits.isiArab,
                  translation: hadits.isiIndonesia,
                ),
                child:
                    Icon(Icons.share, size: 18, color: HudhudPlay.inkMuted),
              ),
            ],
          ),
          if (uiSettings.showArabic && hadits.isiArab.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              hadits.isiArab.trim(),
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: uiSettings.arabicFontSize,
                  height: 2.15,
                  color: HudhudPlay.ink),
            ),
          ],
          if (uiSettings.showTranslation && body.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(
                    top: BorderSide(
                        color: HudhudPlay.outline.withValues(alpha: 0.5),
                        width: 1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (narrator != null) ...[
                    Text(
                        i18n('hadits.list_perawi',
                            args: {'nama': narrator.$1}),
                        style: HudhudPlay.text(12,
                            weight: FontWeight.w800,
                            color: HudhudPlay.dark
                                ? HudhudPlay.focus
                                : const Color(0xFF9D3E21),
                            height: 16 / 12)),
                    const SizedBox(height: 6),
                  ],
                  Text(body,
                      style: HudhudPlay.text(14,
                          weight: FontWeight.w400,
                          color: HudhudPlay.inkMuted,
                          height: 1.625)),
                  if (hadits.hanyaIndonesia) ...[
                    const SizedBox(height: 6),
                    Text(i18n('hadits.hanya_indonesia'),
                        style: HudhudPlay.text(11,
                            weight: FontWeight.w600,
                            color: HudhudPlay.hint,
                            height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPagination(HaditsPagination pagination) {
    final canPrev = _currentPage > 1;
    final canNext = _currentPage < pagination.totalPages;
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: HudhudPlay.background,
        border: Border(
            top: BorderSide(
                color: HudhudPlay.outline.withValues(alpha: 0.6), width: 2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Tactile(
            size: 40,
            radius: 12,
            tooltip: i18n('hadits.list_hal_sebelumnya'),
            onTap: canPrev ? () => _goToPage(_currentPage - 1) : null,
            child: Icon(Icons.chevron_left, size: 20, color: HudhudPlay.ink),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: HudhudPlay.primary,
              borderRadius: BorderRadius.circular(999),
              border: Border(
                  bottom: BorderSide(color: HudhudPlay.primaryEdge, width: 4)),
            ),
            child: Text(
              '$_currentPage / ${pagination.totalPages}',
              style: HudhudPlay.text(14,
                  weight: FontWeight.w800,
                  color: Colors.white,
                  height: 20 / 14),
            ),
          ),
          const SizedBox(width: 16),
          _Tactile(
            size: 40,
            radius: 12,
            tooltip: i18n('hadits.list_hal_berikutnya'),
            onTap: canNext ? () => _goToPage(_currentPage + 1) : null,
            child: Icon(Icons.chevron_right, size: 20, color: HudhudPlay.ink),
          ),
        ],
      ),
    );
  }
}

/// Tombol kotak 3D Stitch: bingkai 2px, sisi bawah 4px.
class _Tactile extends StatelessWidget {
  const _Tactile({
    required this.size,
    required this.radius,
    required this.child,
    required this.onTap,
    this.active = false,
    this.tooltip,
  });

  final double size;
  final double radius;
  final Widget child;
  final VoidCallback? onTap;
  final bool active;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final edge = active ? HudhudPlay.primary : HudhudPlay.outline;
    final side = BorderSide(color: edge, width: 2);
    final box = Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? HudhudPlay.primaryFixed.withValues(alpha: 0.5)
              : (size == 36
                  ? _HaditsListPageState._soft
                  : HudhudPlay.surface),
          borderRadius: BorderRadius.circular(radius),
          border: Border(
              top: side,
              left: side,
              right: side,
              bottom: BorderSide(color: edge, width: 4)),
        ),
        child: child,
      ),
    );
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: box,
      ),
    );
  }
}
