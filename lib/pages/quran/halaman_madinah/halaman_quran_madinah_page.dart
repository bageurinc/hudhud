import 'package:masjid_app/components/hudhud_toast.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/button/elevatedbutton.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/storage/quran_reading_progress_storage.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/models/bookmark_data.dart';
import 'package:masjid_app/pages/quran/component/mushaf_filter_bottom_sheet.dart';
import 'package:masjid_app/pages/quran/halaman_madinah/component/image_viewer_widget.dart';
import 'package:masjid_app/providers/quran_page_providers.dart';
import 'package:masjid_app/core/storage/bookmark_storage.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class HalamanQuranMadinahPage extends ConsumerStatefulWidget {
  const HalamanQuranMadinahPage({super.key});

  @override
  ConsumerState<HalamanQuranMadinahPage> createState() =>
      _HalamanQuranMadinahPageState();
}

class _HalamanQuranMadinahPageState
    extends ConsumerState<HalamanQuranMadinahPage> {
  static const String _asset = 'assets/img/quran/quran-page-madinah.json';
  static const String _lastReadKey = 'madinahLastRead';

  final BookmarkStorage _bookmarkStorage = BookmarkStorage('madinah_saved');

  var surahSaatIni = i18n('quran.quran_madinah');
  var halSaatIni = '1';
  var bookmarked = false;
  int toSurat = 0;
  int lastReadHal = 1;
  Map<String, dynamic>? _currentPage;
  bool _isNavbarVisible = true;
  DateTime? _lastOrientationToggleTime;

  @override
  void initState() {
    super.initState();
    _restoreLastRead();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final queryPage = int.tryParse(
        GoRouterState.of(context).uri.queryParameters['page'] ?? '');
    if (queryPage != null && queryPage > 0) {
      lastReadHal = queryPage;
      halSaatIni = queryPage.toString();
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    super.dispose();
  }

  void _toggleNavbar() {
    setState(() {
      _isNavbarVisible = !_isNavbarVisible;
    });
    if (_isNavbarVisible) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  /// Pengganti `HalamanQuranController.onInit()`: baca posisi terakhir baca.
  /// Nilai map dibaca lewat jsonDecode (JSON-encode sejak versi lama).
  /// Route legacy bisa datang dengan `?bookmarks=true`; artinya sama —
  /// selalu buka posisi terakhir baca.
  void _restoreLastRead() {
    final raw = PreferencesService.getString(_lastReadKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      if (decoded['surat'] != null) {
        surahSaatIni = decoded['surat'].toString();
      }
      if (decoded['hal'] != null) {
        halSaatIni = decoded['hal'].toString();
        lastReadHal = int.tryParse(decoded['hal'].toString()) ?? 1;
      }
    } catch (_) {
      // data rusak — biarkan default ('Quran Madinah' / halaman 1)
    }
  }

  /// Pengganti lookup controller langsung dari viewer.
  void _onPageChanged(int index, List<Map<String, dynamic>> listSurah) {
    if (index < 0 || index >= listSurah.length) return;
    final item = listSurah[index];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _currentPage = item;
        surahSaatIni = item['surat'].toString();
        halSaatIni = item['hal'].toString();
        toSurat = index + 1;
        bookmarked = _bookmarkStorage.getBookmark().index ==
            int.tryParse('${item['hal']}');
      });
      _recordReading(item);
    });
  }

  void _recordReading(Map<String, dynamic> item) {
    QuranReadingProgressStorage.save(QuranReadingProgress(
      mode: QuranReadingMode.madinah,
      surahName: (item['surat'] ?? '').toString(),
      pageNumber: int.tryParse('${item['hal']}') ?? 0,
    ));
  }

  void _saveBookmark(Map<String, dynamic> item) {
    _bookmarkStorage.saveBookmark(BookmarkData(
      namaSurat: (item['surat'] ?? '').toString(),
      // Aset mushaf hanya punya nama surat + nomor halaman, bukan nomor surat.
      surat: 0,
      ayat: 0,
      totalAyat: 0,
      index: int.tryParse('${item['hal']}') ?? 0,
    ));
  }

  void _toggleBookmark() {
    final page = _currentPage;
    if (page == null) return;
    setState(() => bookmarked = !bookmarked);
    if (bookmarked) {
      _saveBookmark(page);
    } else {
      _bookmarkStorage.clearBookmark();
    }
  }

  void _setPageFromItem(Map<String, dynamic> item) {
    setState(() {
      _currentPage = item;
      surahSaatIni = item['surat'].toString();
      halSaatIni = item['hal'].toString();
      toSurat = int.tryParse('${item['id']}') ?? 0;
      bookmarked = _bookmarkStorage.getBookmark().index ==
          int.tryParse('${item['hal']}');
    });
    _recordReading(item);
  }

  /// Pengganti `goToHal(numbertogo)`: langsung cari nomor halaman di aset.
  void _goToHal(String numbertogo, List<Map<String, dynamic>> listSurah) {
    final matches =
        listSurah.where((item) => item['hal'].toString() == numbertogo);
    if (matches.isEmpty) return;
    _setPageFromItem(matches.first);
  }

  void _toggleOrientation() {
    final now = DateTime.now();
    if (_lastOrientationToggleTime != null &&
        now.difference(_lastOrientationToggleTime!) <
            const Duration(milliseconds: 600)) {
      return;
    }
    _lastOrientationToggleTime = now;

    final orientation = MediaQuery.of(context).orientation;
    if (orientation == Orientation.portrait) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  void _openFilterBottomSheet(
    List<Map<String, dynamic>> listSurah, {
    MushafFilterTab initialTab = MushafFilterTab.halaman,
  }) {
    final curHal = int.tryParse(halSaatIni) ?? lastReadHal;
    showMushafFilterBottomSheet(
      context: context,
      currentHal: curHal,
      currentSurah: surahSaatIni,
      listSurah: listSurah,
      initialTab: initialTab,
      onSelectPage: (targetPage) {
        _goToHal(targetPage.toString(), listSurah);
      },
    );
  }

  SafeArea layout(List<Map<String, dynamic>> listSurah, bool isLoadingList,
      BuildContext context) {
    return SafeArea(
        child: isLoadingList
            ? const Center(child: CircularProgressIndicator())
            : Container(
                constraints: BoxConstraints.loose(Size.infinite),
                child: Stack(
                  children: [
                    GestureDetector(
                        child: Column(
                      children: [
                        Flexible(
                            child: EasyImageViewPager(
                                onTap: (int index) {
                                  _toggleNavbar();
                                },
                                onDoubleTap: _toggleOrientation,
                                idxInitial: toSurat > 0 ? toSurat : lastReadHal,
                                lastReadKey: _lastReadKey,
                                onPageChanged: (int index) {
                                  _onPageChanged(index, listSurah);
                                },
                                imageProviders: listSurah)),
                      ],
                    ))
                  ],
                )));
  }

  void showPopup(List<Map<String, dynamic>> listSurah, BuildContext context) {
    showDialog(
        context: context,
        builder: (BuildContext bc) {
          return Dialog(
            elevation: 0,
            backgroundColor: Color(0xFFDADADA),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7.0)),
            child: Container(
                padding: EdgeInsets.all(10),
                height: 100,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ButtonElevated(
                      title: i18n('quran.tandai_halaman_ini'),
                      width: MediaQuery.of(bc).size.width,
                      bgcolor: Theme.of(bc).primaryColor,
                      height: 45,
                      color: Colors.white,
                      radius: 7,
                      shadow: false,
                      onPressed: () {
                        Navigator.pop(context);
                        _toggleBookmark();
                      },
                    ),
                  ],
                )),
          );
        });
  }

  void showModal(List<Map<String, dynamic>> listSurah, BuildContext context) {
    _openFilterBottomSheet(listSurah, initialTab: MushafFilterTab.surah);
  }

  void showDialogFilter(
      List<Map<String, dynamic>> listSurah, BuildContext context) {
    _openFilterBottomSheet(listSurah, initialTab: MushafFilterTab.halaman);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.hudhud;
    final listAsync = ref.watch(quranPageListProvider(_asset));
    final listSurah = listAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    final isLoadingList = listAsync.isLoading;

    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, dynamic result) {
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
          ]);
          if (didPop) {
            return; // kalau sudah di-pop, tidak perlu lakukan apa-apa lagi
          }
          // Logika yang dijalankan saat tombol kembali ditekan
          context.pop('refresh');
        },
        child: Scaffold(
            backgroundColor: t.sand,
            extendBodyBehindAppBar: false,
            resizeToAvoidBottomInset: false,
            body: layout(listSurah, isLoadingList, context),
            appBar: _isNavbarVisible
                ? AppBar(
                    iconTheme: IconThemeData(color: t.charcoal),
                    leading: IconButton(
                      tooltip: i18n('quran.kembali'),
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () {
                        SystemChrome.setEnabledSystemUIMode(
                            SystemUiMode.edgeToEdge);
                        SystemChrome.setPreferredOrientations([
                          DeviceOrientation.portraitUp,
                        ]);
                        context.pop('refresh');
                      },
                    ),
                    backgroundColor: t.sand,
                    elevation: 0,
                    titleSpacing: 0,
                    title: Align(
                      alignment: Alignment.centerLeft,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          splashColor: t.terracotta.withValues(alpha: 0.12),
                          onTap: () => {showModal(listSurah, context)},
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      surahSaatIni,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        letterSpacing: 0.5,
                                        fontWeight: FontWeight.bold,
                                        color: t.charcoal,
                                      ),
                                    ),
                                    Text(
                                      i18n('quran.halaman_2',
                                          args: {'halSaatIni': '$halSaatIni'}),
                                      style: TextStyle(
                                        fontSize: 11,
                                        letterSpacing: 0.5,
                                        color: t.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.expand_more_rounded,
                                color: t.charcoal,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    actions: [
                      IconButton(
                        icon: Icon(
                          bookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: t.charcoal,
                        ),
                        tooltip: i18n('quran.tandai_halaman'),
                        onPressed: () {
                          _toggleBookmark();
                          ScaffoldMessenger.of(context).showSnackBar(
                            HudhudSnackBar(
                              content: Text(bookmarked
                                  ? i18n('quran.halaman_ditandai',
                                      args: {'halSaatIni': '$halSaatIni'})
                                  : i18n('quran.tanda_halaman_dihapus',
                                      args: {'halSaatIni': '$halSaatIni'})),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                      Material(
                          color: Colors.transparent,
                          child: Padding(
                            padding: EdgeInsets.only(right: 12),
                            child: InkWell(
                              onTap: () {
                                showDialogFilter(listSurah, context);
                              },
                              borderRadius: BorderRadius.circular(20),
                              splashColor: t.terracotta.withValues(alpha: 0.12),
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Icon(
                                  Icons.tune_rounded,
                                  color: t.charcoal,
                                ),
                              ),
                            ),
                          ))
                    ],
                  )
                : null,
            bottomNavigationBar: _isNavbarVisible
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: t.sand,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back_ios_rounded,
                                color: t.charcoal, size: 18),
                            tooltip: i18n('quran.halaman_sebelumnya'),
                            onPressed: () {
                              final current = int.tryParse(halSaatIni) ?? 1;
                              if (current > 1) {
                                _goToHal((current - 1).toString(), listSurah);
                              }
                            },
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: t.terracottaDark,
                                    inactiveTrackColor: t.outline,
                                    thumbColor: t.terracottaDark,
                                    overlayColor:
                                        t.terracotta.withValues(alpha: 0.12),
                                    thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6),
                                    trackHeight: 3,
                                  ),
                                  child: Slider(
                                    value: (int.tryParse(halSaatIni) ?? 1)
                                        .toDouble()
                                        .clamp(1.0, 604.0),
                                    min: 1.0,
                                    max: 604.0,
                                    onChanged: (val) {
                                      final target = val.round().toString();
                                      _goToHal(target, listSurah);
                                    },
                                  ),
                                ),
                                Text(
                                  i18n('quran.halaman_dari_604',
                                      args: {'halSaatIni': '$halSaatIni'}),
                                  style: TextStyle(
                                    color: t.charcoal,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.arrow_forward_ios_rounded,
                                color: t.charcoal, size: 18),
                            tooltip: i18n('quran.halaman_berikutnya'),
                            onPressed: () {
                              final current = int.tryParse(halSaatIni) ?? 1;
                              if (current < 604) {
                                _goToHal((current + 1).toString(), listSurah);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  )
                : null));
  }
}
