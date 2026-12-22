import 'package:flutter/material.dart';
import 'package:masjid_app/components/sub_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_ui.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/models/kisah_model.dart';
import 'package:masjid_app/providers/kisah_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class KisahPage extends ConsumerStatefulWidget {
  const KisahPage({super.key});

  @override
  ConsumerState<KisahPage> createState() => _KisahPageState();
}

class _KisahPageState extends ConsumerState<KisahPage> {
  final ScrollController _scroll = ScrollController();
  List<KisahKategori> _categories = [];
  List<KisahModel> _items = [];
  String? _selected;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 0;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 240 &&
        _hasMore &&
        !_loading &&
        !_loadingMore) {
      _loadPage(_page + 1);
    }
  }

  Future<void> _refresh() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _items = [];
      _page = 0;
      _hasMore = true;
    });
    try {
      final categories = await ref.read(kisahRepositoryProvider).categories();
      if (!mounted || generation != _generation) return;
      setState(() => _categories = categories);
      await _loadPage(1, generation: generation);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _error = i18n('hadits.periksa_koneksi_lalu_coba_kembali');
        });
      }
    }
  }

  Future<void> _loadPage(int page, {int? generation}) async {
    if (page > 1 && (_loadingMore || !_hasMore)) return;
    final requestGeneration = generation ?? _generation;
    setState(() {
      if (page > 1) _loadingMore = true;
    });
    try {
      final results = await ref
          .read(kisahRepositoryProvider)
          .list(category: _selected, page: page);
      if (!mounted || requestGeneration != _generation) return;
      setState(() {
        _items = page == 1 ? results : [..._items, ...results];
        _page = page;
        _hasMore = results.length == 10;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || requestGeneration != _generation) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = i18n('hadits.periksa_koneksi_lalu_coba_kembali');
      });
    }
  }

  void _select(String? category) {
    if (_selected == category) return;
    _selected = category;
    _refresh();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.hudhud;
    return Scaffold(
      backgroundColor: t.sand,
      appBar: HudhudSubAppBar(title: i18n('hadits.kisah')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding:
                EdgeInsets.fromLTRB(t.spaceLg, t.spaceMd, t.spaceLg, t.spaceXl),
            children: [
              Text(i18n('hadits.kisah_dan_teladan'),
                  style: Theme.of(context).textTheme.headlineSmall),
              SizedBox(height: t.spaceXs),
              Text(i18n('hadits.jelajahi_kisah_dengan_rujukan_yang'),
                  style: Theme.of(context).textTheme.bodyMedium),
              SizedBox(height: t.spaceLg),
              if (_categories.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _categoryChip(i18n('hadits.semua'), null),
                    for (final category in _categories) ...[
                      SizedBox(width: t.spaceSm),
                      _categoryChip(category.nama, category.slug),
                    ],
                  ]),
                ),
              SizedBox(height: t.spaceLg),
              if (_loading)
                ...List.generate(
                    3,
                    (_) => Padding(
                          padding: EdgeInsets.only(bottom: t.spaceMd),
                          child: Container(
                              height: 112,
                              decoration: BoxDecoration(
                                  color: t.surface,
                                  borderRadius:
                                      BorderRadius.circular(t.radiusMd))),
                        ))
              else if (_error != null && _items.isEmpty)
                HudhudStateView(
                  icon: LucideIcons.wifiOff,
                  title: i18n('hadits.kisah_belum_dapat_dimuat'),
                  message: _error!,
                  actionLabel: i18n('hadits.coba_lagi'),
                  onAction: _refresh,
                )
              else if (_items.isEmpty)
                HudhudStateView(
                  icon: LucideIcons.bookOpen,
                  title: i18n('hadits.belum_ada_kisah'),
                  message: i18n('hadits.kisah_dalam_kategori_ini_akan'),
                )
              else
                for (final item in _items)
                  Padding(
                    padding: EdgeInsets.only(bottom: t.spaceMd),
                    child: Material(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(t.radiusMd),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(t.radiusMd),
                        onTap: () => context.push(AppRoutes.kisahDetail
                            .replaceFirst(':id', '${item.id}')),
                        child: Padding(
                          padding: EdgeInsets.all(t.spaceLg),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.kategoriNama,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: t.terracottaDark)),
                                SizedBox(height: t.spaceSm),
                                Text(item.judul,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                SizedBox(height: t.spaceXs),
                                Text(item.ringkasan,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium),
                              ]),
                        ),
                      ),
                    ),
                  ),
              if (_loadingMore)
                const Center(
                    child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator())),
              if (_error != null && _items.isNotEmpty)
                TextButton(
                    onPressed: () => _loadPage(_page + 1),
                    child:
                        Text(i18n('hadits.gagal_memuat_lanjutan_coba_lagi'))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryChip(String label, String? slug) => ChoiceChip(
        label: Text(label),
        selected: _selected == slug,
        onSelected: (_) => _select(slug),
      );
}
