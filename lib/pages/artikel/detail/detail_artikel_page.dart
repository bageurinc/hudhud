import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_ui.dart';
import 'package:masjid_app/configs/file_setup.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/artikel/component/artikel_card.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/artikel_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class DetailArtikelPage extends ConsumerWidget {
  const DetailArtikelPage({super.key, this.id});

  /// Id artikel; null = ambil dari path `/artikel/:id`.
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id ??
        int.tryParse(GoRouterState.of(context).pathParameters['id'] ?? '') ??
        0;
    final detailAsync = ref.watch(artikelDetailProvider(id));
    final result = detailAsync.valueOrNull;

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: IbadahTopBar(
                title: i18n('lainnya.artikel'),
                centerTitle: false,
                actions: [
                  if (result != null && result.detail.judul.isNotEmpty)
                    IconButton(
                      tooltip: i18n('lainnya.bagikan_artikel'),
                      onPressed: () => _shareDetail(result),
                      icon: const Icon(Icons.share_outlined,
                          color: HudhudPlay.ink),
                    ),
                ],
              ),
            ),
            Expanded(
              child: detailAsync.when(
                data: (result) => result.detail.judul.isEmpty
                    ? _missing(context)
                    : _body(context, result),
                loading: () => const Center(
                  child: CircularProgressIndicator(color: HudhudPlay.primary),
                ),
                error: (_, __) => _missing(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _missing(BuildContext context) => HudhudStateView(
        icon: LucideIcons.newspaper,
        title: i18n('lainnya.artikel_tidak_ditemukan'),
        message: i18n('lainnya.artikel_mungkin_sudah_tidak_tersedia'),
      );

  Widget _body(BuildContext context, ArtikelDetailResult result) {
    final detail = result.detail;
    final category = (detail.categoryArtikel?['nama'] ??
            detail.categoryArtikel?['name'] ??
            '')
        .toString();

    return SingleChildScrollView(
      physics:
          const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: detail.image.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: detail.image,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) =>
                            const ArtikelFallbackImage(),
                      )
                    : const ArtikelFallbackImage(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (category.isNotEmpty)
                HPill(
                  text: category,
                  bg: HC.primaryFixed,
                  fg: HC.onPrimaryFixedVariant,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
              HPill(
                text: formatArtikelDate(detail.publishDate.isNotEmpty
                    ? detail.publishDate
                    : detail.updatedAt),
                icon: Icons.calendar_today_outlined,
                bg: HC.surfaceHigh,
                fg: HudhudPlay.inkMuted,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(cleanArtikelText(detail.judul),
              style: hHeadline(22)
                  .copyWith(fontWeight: FontWeight.w800, height: 1.3)),
          const SizedBox(height: 16),
          PlayCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: HtmlWidget(
              detail.isi ?? '',
              customStylesBuilder: (element) {
                if (element.localName == 'p') {
                  return {
                    'margin': '0 0 10px 0',
                    'line-height': '1.7',
                  };
                }
                if (element.localName == 'h2' || element.localName == 'h3') {
                  return {
                    'font-size': '1.2em',
                    'font-weight': '800',
                    'color':
                        '#${HC.primary.toARGB32().toRadixString(16).substring(2)}',
                  };
                }
                return null;
              },
              textStyle: HudhudPlay.text(16,
                  weight: FontWeight.w400, height: 1.7, color: HudhudPlay.ink),
            ),
          ),
          const SizedBox(height: 20),
          PlayButton(
            label: i18n('lainnya.bagikan_artikel_2'),
            height: 52,
            leading:
                const Icon(Icons.share_outlined, color: Colors.white, size: 20),
            onPressed: () => _shareDetail(result),
          ),
          if (result.lainnya.isNotEmpty) ...[
            const SizedBox(height: 28),
            Text(i18n('lainnya.artikel_lainnya'), style: hHeadline(18)),
            const SizedBox(height: 12),
            ...result.lainnya.map(
              (item) => ArtikelCard(
                judul: item.judul,
                image: item.image,
                dateLabel: formatArtikelDate(item.publishDate.isNotEmpty
                    ? item.publishDate
                    : item.updatedAt),
                onTap: () => context.push(
                    AppRoutes.artikelDetail.replaceFirst(':id', '${item.id}')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _shareDetail(ArtikelDetailResult result) async {
    final detail = result.detail;
    final file =
        await downloadAndSaveFile(url: detail.image, pathsave: '/artikel');
    final shared = await SharePlus.instance.share(
      ShareParams(
          files: [XFile(file)], text: result.share, subject: detail.judul),
    );
    if (shared.status == ShareResultStatus.success) {
      Fluttertoast.showToast(msg: i18n('lainnya.berhasil_dishare'));
    }
  }
}
