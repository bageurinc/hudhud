import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/hudhud_ui.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/providers/quran_provider.dart';

typedef QuranVerseSelection = ({int surah, int ayat});

/// Lembar "Cari ayat": cari di seluruh Al-Qur'an lewat `GET /quran/search`
/// (terjemahan, Latin, atau rujukan "2:255"), boleh disaring ke satu surah.
/// Huruf Arab dicari di dalam surah pilihan, tanpa membedakan harakat.
class QuranVerseSearchSheet extends ConsumerStatefulWidget {
  const QuranVerseSearchSheet({super.key, this.debounce = _defaultDebounce});

  static const _defaultDebounce = Duration(milliseconds: 350);

  /// Jeda mengetik sebelum mencari.
  final Duration debounce;

  @override
  ConsumerState<QuranVerseSearchSheet> createState() =>
      _QuranVerseSearchSheetState();
}

const _examples = ['sabar', 'kursi', '2:255'];
final _arabicLetters = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]');
final _verseRef = RegExp(r'^\d{1,3}\s*[:\s.]\s*\d{1,3}$');

/// Teks Arab tanpa harakat/tanda waqaf dan dengan alif disamakan, hanya untuk
/// membandingkan. Teks yang ditampilkan tetap apa adanya.
String arabicSearchKey(String s) => s
    .replaceAll(
        RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640'
            r'\u08D3-\u08FF\u200C\u200D]'),
        '')
    .replaceAll(RegExp('[\u0622\u0623\u0625\u0671]'), '\u0627')
    .replaceAll('\u0649', '\u064A')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class _QuranVerseSearchSheetState extends ConsumerState<QuranVerseSearchSheet> {
  final _search = TextEditingController();
  final _surahSearch = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _surahQuery = '';
  int? _surahId;
  bool _choosingSurah = false;
  int _pages = 1;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _surahSearch.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(widget.debounce, () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _pages = 1;
      });
    });
    setState(() {}); // tombol hapus
  }

  void _setQuery(String value) {
    _debounce?.cancel();
    _search.text = value;
    _search.selection = TextSelection.collapsed(offset: value.length);
    setState(() {
      _query = value.trim();
      _pages = 1;
    });
  }

  void _pick(int? surahId) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _surahId = surahId;
      _choosingSurah = false;
      _pages = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height -
        inset -
        MediaQuery.paddingOf(context).top;
    final surahs =
        ref.watch(surahListProvider('')).valueOrNull ?? const <SurahModel>[];
    SurahModel? surah;
    for (final s in surahs) {
      if (s.id == _surahId) surah = s;
    }

    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: height * 0.9,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: HudhudPlay.outline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.t(_choosingSurah
                            ? 'quran_search.choose_surah'
                            : 'quran_search.title'),
                        style: HudhudPlay.text(22, weight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: context.t(_choosingSurah
                          ? 'quran_search.back'
                          : 'quran_search.close'),
                      onPressed: () {
                        if (_choosingSurah) {
                          setState(() => _choosingSurah = false);
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      icon: Icon(
                        _choosingSurah ? LucideIcons.arrowLeft : LucideIcons.x,
                        color: HudhudPlay.inkMuted,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: _choosingSurah
                      ? _SurahPicker(
                          surahs: surahs,
                          controller: _surahSearch,
                          query: _surahQuery,
                          selected: _surahId,
                          onQuery: (v) =>
                              setState(() => _surahQuery = v.trim()),
                          onPick: _pick,
                          onRetry: () => ref.invalidate(surahListProvider('')),
                        )
                      : _buildSearch(surah),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearch(SurahModel? surah) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t('quran_search.subtitle'),
          style: HudhudPlay.text(13, color: HudhudPlay.inkMuted, height: 1.35),
        ),
        const SizedBox(height: 12),
        _SearchField(
          controller: _search,
          hint: context.t('quran_search.hint'),
          clearTooltip: context.t('quran_search.clear'),
          onChanged: _onChanged,
          onSubmitted: _setQuery,
          onClear: () => _setQuery(''),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: _SurahFilter(
            label: surah?.nama ?? context.t('quran_search.all_surah'),
            active: _surahId != null,
            clearTooltip: context.t('quran_search.remove_filter'),
            onTap: () => setState(() => _choosingSurah = true),
            onClear: () => _pick(null),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _buildBody(surah)),
      ],
    );
  }

  Widget _buildBody(SurahModel? surah) {
    final q = _query;
    if (q.isEmpty) {
      return _StartView(onExample: _setQuery);
    }
    if (_arabicLetters.hasMatch(q)) {
      if (_surahId == null) {
        return HudhudStateView(
          icon: LucideIcons.bookOpen,
          title: context.t('quran_search.arabic_title'),
          message: context.t('quran_search.arabic_msg'),
          actionLabel: context.t('quran_search.choose_surah'),
          onAction: () => setState(() => _choosingSurah = true),
        );
      }
      return _buildArabicResults(_surahId!, surah?.nama ?? '');
    }
    if (q.length < 3 && !_verseRef.hasMatch(q)) {
      return Center(
        child: Text(context.t('quran_search.min_chars'),
            style: HudhudPlay.text(14, color: HudhudPlay.inkMuted)),
      );
    }
    return _buildServerResults(q, surah);
  }

  Widget _buildServerResults(String q, SurahModel? surah) {
    final first = ref.watch(quranSearchProvider(
        QuranSearchParams(q, surah: _surahId, page: 1)));
    return first.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => HudhudStateView(
        icon: LucideIcons.wifiOff,
        title: context.t('quran_search.error_title'),
        message: context.t('quran_search.error_msg'),
        actionLabel: context.t('quran_search.retry'),
        onAction: () => ref.invalidate(quranSearchProvider),
      ),
      data: (page1) {
        if (page1.total == 0) {
          return HudhudStateView(
            icon: LucideIcons.searchX,
            title: context.t('quran_search.not_found_title'),
            message: context.t('quran_search.not_found_msg', args: {
              'scope': surah?.nama ?? context.t('quran_search.scope_all'),
            }),
          );
        }
        final hits = <QuranSearchHit>[...page1.hits];
        var more = page1.hasMore;
        var loading = false;
        var failed = false;
        for (var p = 2; p <= _pages && more; p++) {
          final next = ref.watch(quranSearchProvider(
              QuranSearchParams(q, surah: _surahId, page: p)));
          if (next.hasError) {
            failed = true;
            break;
          }
          final data = next.valueOrNull;
          if (data == null) {
            loading = true;
            break;
          }
          hits.addAll(data.hits);
          more = data.hasMore;
        }
        return _ResultList(
          count: page1.total,
          query: q,
          itemCount: hits.length,
          item: (i) => _ResultData(
            surah: hits[i].surat,
            surahName: hits[i].namaSurat,
            ayat: hits[i].ayat,
            juz: hits[i].juz,
            arab: hits[i].arab,
            latin: hits[i].latin,
            translation: hits[i].terjemahan,
          ),
          footer: failed
              ? TextButton(
                  onPressed: () => ref.invalidate(quranSearchProvider),
                  child: Text(context.t('quran_search.retry')),
                )
              : (loading || more)
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : null,
          onReachEnd: more && !loading && !failed
              ? () => setState(() => _pages++)
              : null,
        );
      },
    );
  }

  Widget _buildArabicResults(int surahId, String surahName) {
    final async = ref.watch(surahDetailProvider(surahId));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => HudhudStateView(
        icon: LucideIcons.wifiOff,
        title: context.t('quran_search.error_title'),
        message: context.t('quran_search.error_msg'),
        actionLabel: context.t('quran_search.retry'),
        onAction: () => ref.invalidate(surahDetailProvider(surahId)),
      ),
      data: (verses) {
        final key = arabicSearchKey(_query);
        final matches = verses
            .where((v) =>
                arabicSearchKey(v.arab).contains(key) ||
                arabicSearchKey(v.madinah).contains(key))
            .toList();
        if (matches.isEmpty) {
          return HudhudStateView(
            icon: LucideIcons.searchX,
            title: context.t('quran_search.not_found_title'),
            message: context.t('quran_search.not_found_msg',
                args: {'scope': surahName}),
          );
        }
        return _ResultList(
          count: matches.length,
          query: '',
          itemCount: matches.length,
          item: (i) => _ResultData(
            surah: surahId,
            surahName: surahName,
            ayat: matches[i].ayat,
            arab: matches[i].arab.isNotEmpty
                ? matches[i].arab
                : matches[i].madinah,
            latin: matches[i].latin,
            translation: matches[i].arti,
          ),
        );
      },
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final String clearTooltip;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(HudhudPlay.radiusInput),
          borderSide: BorderSide(color: c, width: 2),
        );
    return TextField(
      controller: controller,
      autofocus: true,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: HudhudPlay.text(15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: HudhudPlay.text(15, color: HudhudPlay.hint),
        filled: true,
        fillColor: HudhudPlay.card,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        prefixIcon:
            const Icon(LucideIcons.search, color: HudhudPlay.inkMuted, size: 20),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: clearTooltip,
                onPressed: onClear,
                icon: const Icon(LucideIcons.x,
                    color: HudhudPlay.inkMuted, size: 18),
              ),
        enabledBorder: border(HudhudPlay.outline),
        focusedBorder: border(HudhudPlay.focus),
        border: border(HudhudPlay.outline),
      ),
    );
  }
}

class _SurahFilter extends StatelessWidget {
  const _SurahFilter({
    required this.label,
    required this.active,
    required this.clearTooltip,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final bool active;
  final String clearTooltip;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final fg = active ? HudhudPlay.primaryEdge : HudhudPlay.inkMuted;
    return Material(
      color: active ? HudhudPlay.primarySoft : HudhudPlay.card,
      shape: StadiumBorder(
        side: BorderSide(
            color: active ? HudhudPlay.primary : HudhudPlay.outline, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 6, active ? 4 : 10, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.bookOpen, size: 16, color: fg),
              const SizedBox(width: 8),
              Text(label,
                  style: HudhudPlay.text(14, weight: FontWeight.w700, color: fg)),
              const SizedBox(width: 4),
              if (active)
                IconButton(
                  tooltip: clearTooltip,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: onClear,
                  icon: Icon(LucideIcons.x, size: 16, color: fg),
                )
              else
                Icon(LucideIcons.chevronDown, size: 16, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartView extends StatelessWidget {
  const _StartView({required this.onExample});

  final ValueChanged<String> onExample;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        children: [
          const PlayIconTile(
            icon: LucideIcons.scanSearch,
            color: HudhudPlay.primary,
            background: HudhudPlay.primarySoft,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(context.t('quran_search.start_title'),
              textAlign: TextAlign.center,
              style: HudhudPlay.text(18, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(context.t('quran_search.start_msg'),
              textAlign: TextAlign.center,
              style: HudhudPlay.text(14,
                  color: HudhudPlay.inkMuted, height: 1.4)),
          const SizedBox(height: 20),
          Text(context.t('quran_search.try'),
              style: HudhudPlay.text(13,
                  weight: FontWeight.w700, color: HudhudPlay.inkMuted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final e in _examples)
                ActionChip(
                  label: Text(e),
                  labelStyle: HudhudPlay.text(14,
                      weight: FontWeight.w700, color: HudhudPlay.primaryEdge),
                  backgroundColor: HudhudPlay.card,
                  side: const BorderSide(color: HudhudPlay.outline, width: 2),
                  shape: const StadiumBorder(),
                  onPressed: () => onExample(e),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultData {
  const _ResultData({
    required this.surah,
    required this.surahName,
    required this.ayat,
    this.juz = 0,
    required this.arab,
    required this.latin,
    required this.translation,
  });

  final int surah;
  final String surahName;
  final int ayat;
  final int juz;
  final String arab;
  final String latin;
  final String translation;
}

class _ResultList extends StatelessWidget {
  const _ResultList({
    required this.count,
    required this.query,
    required this.itemCount,
    required this.item,
    this.footer,
    this.onReachEnd,
  });

  final int count;
  final String query;
  final int itemCount;
  final _ResultData Function(int) item;
  final Widget? footer;
  final VoidCallback? onReachEnd;

  @override
  Widget build(BuildContext context) {
    final extra = footer == null ? 0 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text(
            context.t('quran_search.found', args: {'count': '$count'}),
            style: HudhudPlay.text(13,
                weight: FontWeight.w700, color: HudhudPlay.inkMuted),
          ),
        ),
        Expanded(
          child: ListView.separated(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: itemCount + extra,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              if (i >= itemCount) {
                if (onReachEnd != null) {
                  WidgetsBinding.instance
                      .addPostFrameCallback((_) => onReachEnd!());
                }
                return footer!;
              }
              return _ResultCard(data: item(i), query: query);
            },
          ),
        ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.data, required this.query});

  final _ResultData data;
  final String query;

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase();
    final inTranslation =
        q.isEmpty || data.translation.toLowerCase().contains(q);
    final body = inTranslation || data.latin.isEmpty
        ? data.translation
        : data.latin;
    return Material(
      color: HudhudPlay.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: HudhudPlay.outline, width: 2),
        borderRadius: BorderRadius.circular(HudhudPlay.radiusCard),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .pop<QuranVerseSelection>((surah: data.surah, ayat: data.ayat)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: HudhudPlay.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      context.t('quran_search.verse', args: {
                        'surah': data.surahName.isEmpty
                            ? '${data.surah}'
                            : data.surahName,
                        'ayat': '${data.ayat}',
                      }),
                      style: HudhudPlay.text(12,
                          weight: FontWeight.w800,
                          color: HudhudPlay.primaryEdge),
                    ),
                  ),
                  const Spacer(),
                  if (data.juz > 0)
                    Text(
                      context.t('quran_search.juz', args: {'n': '${data.juz}'}),
                      style: HudhudPlay.text(12,
                          weight: FontWeight.w700, color: HudhudPlay.hint),
                    ),
                ],
              ),
              if (data.arab.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  data.arab,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'LPMQ',
                    fontSize: 20,
                    height: 1.9,
                    color: HudhudPlay.ink,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(children: highlightSpans(body, query)),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: HudhudPlay.text(14,
                    color: HudhudPlay.inkMuted, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Potong [text] di setiap kemunculan [query] (tanpa beda huruf besar/kecil)
/// dan tebalkan bagian yang cocok.
List<TextSpan> highlightSpans(String text, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty || _verseRef.hasMatch(q)) return [TextSpan(text: text)];
  final lower = text.toLowerCase();
  final spans = <TextSpan>[];
  var start = 0;
  while (true) {
    final i = lower.indexOf(q, start);
    if (i < 0) break;
    if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
    spans.add(TextSpan(
      text: text.substring(i, i + q.length),
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        color: HudhudPlay.ink,
        backgroundColor: HudhudPlay.goldSoft,
      ),
    ));
    start = i + q.length;
  }
  if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
  return spans;
}

class _SurahPicker extends StatelessWidget {
  const _SurahPicker({
    required this.surahs,
    required this.controller,
    required this.query,
    required this.selected,
    required this.onQuery,
    required this.onPick,
    required this.onRetry,
  });

  final List<SurahModel> surahs;
  final TextEditingController controller;
  final String query;
  final int? selected;
  final ValueChanged<String> onQuery;
  final ValueChanged<int?> onPick;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (surahs.isEmpty) {
      return HudhudStateView(
        icon: LucideIcons.wifiOff,
        title: context.t('quran_search.error_title'),
        message: context.t('quran_search.error_msg'),
        actionLabel: context.t('quran_search.retry'),
        onAction: onRetry,
      );
    }
    final q = query.toLowerCase();
    final matches = surahs.where((s) {
      return q.isEmpty ||
          s.nama.toLowerCase().contains(q) ||
          s.arti.toLowerCase().contains(q) ||
          '${s.id}' == q;
    }).toList();
    return Column(
      children: [
        const SizedBox(height: 4),
        _SearchField(
          controller: controller,
          hint: context.t('quran_search.surah_hint'),
          clearTooltip: context.t('quran_search.clear'),
          onChanged: onQuery,
          onSubmitted: onQuery,
          onClear: () {
            controller.clear();
            onQuery('');
          },
        ),
        const SizedBox(height: 8),
        Expanded(
          child: matches.isEmpty
              ? HudhudStateView(
                  icon: LucideIcons.searchX,
                  title: context.t('quran_search.surah_not_found'),
                  message: context.t('quran_search.surah_not_found_msg'),
                )
              : ListView.builder(
                  itemCount: matches.length + (q.isEmpty ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (q.isEmpty && i == 0) {
                      return ListTile(
                        leading: const Icon(LucideIcons.bookOpenText,
                            color: HudhudPlay.primary),
                        title: Text(context.t('quran_search.all_surah'),
                            style: HudhudPlay.text(16,
                                weight: FontWeight.w700)),
                        selected: selected == null,
                        onTap: () => onPick(null),
                      );
                    }
                    final s = matches[i - (q.isEmpty ? 1 : 0)];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: HudhudPlay.primarySoft,
                        child: Text('${s.id}',
                            style: HudhudPlay.text(14,
                                weight: FontWeight.w800,
                                color: HudhudPlay.primaryEdge)),
                      ),
                      title: Text(s.nama,
                          style: HudhudPlay.text(16, weight: FontWeight.w700)),
                      subtitle: Text(
                        context.t('quran_search.surah_meta', args: {
                          'arti': s.arti,
                          'count': '${s.jumlahAyat}',
                        }),
                        style:
                            HudhudPlay.text(13, color: HudhudPlay.inkMuted),
                      ),
                      selected: selected == s.id,
                      onTap: () => onPick(s.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
