import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Bersihkan HTML dari judul artikel (backend mengirim judul ber-tag).
String cleanArtikelText(String text) {
  if (text.isEmpty) return '';
  return text
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'</?p>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// 'yyyy-MM-dd HH:mm:ss' → 'd MMMM yyyy'. Stempel dari DB sudah WIB, tanpa geser jam.
String formatArtikelDate(String raw) {
  if (raw.isEmpty) return '';
  final dt = DateTime.tryParse(raw);
  if (dt == null) return raw;
  try {
    return DateFormat('d MMMM yyyy', 'id_ID').format(dt);
  } catch (_) {
    return DateFormat('d MMMM yyyy').format(dt);
  }
}

/// Kartu artikel bergaya Hudhud (kartu putih 2px, tepi bawah 4px):
/// featured menampilkan cover besar, lainnya thumbnail ringkas.
class ArtikelCard extends StatelessWidget {
  const ArtikelCard({
    super.key,
    required this.judul,
    required this.image,
    required this.dateLabel,
    this.featured = false,
    this.onTap,
  });

  final String judul;
  final String image;
  final String dateLabel;
  final bool featured;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TactileCard(
          radius: 16,
          padding: featured ? EdgeInsets.zero : const EdgeInsets.all(12),
          onTap: onTap,
          semanticLabel: cleanArtikelText(judul),
          child: featured ? _featured() : _compact(),
        ),
      );

  Widget _cover() => image.isNotEmpty
      ? CachedNetworkImage(
          imageUrl: image,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => const ArtikelFallbackImage(),
        )
      : const ArtikelFallbackImage();

  Widget _date() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.calendar_today_outlined,
              size: 14, color: HudhudPlay.hint),
          const SizedBox(width: 5),
          Flexible(
            child: Text(dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: hBody(12, color: HudhudPlay.hint)),
          ),
        ],
      );

  Widget _featured() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            child: SizedBox(
              height: 168,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _cover(),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: HPill(
                      text: i18n('lainnya.artikel_utama'),
                      bg: HC.tertiaryFixed,
                      fg: HC.onTertiaryFixed,
                      icon: Icons.star_rounded,
                      iconColor: HC.tertiary,
                      padding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cleanArtikelText(judul),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: hLabel(18, HudhudPlay.ink,
                        weight: FontWeight.w800, height: 1.3)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _date()),
                    Text(i18n('lainnya.baca'), style: hLabel(14, HC.primary)),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 18, color: HC.primary),
                  ],
                ),
              ],
            ),
          ),
        ],
      );

  Widget _compact() => Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 76, height: 76, child: _cover()),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cleanArtikelText(judul),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: hLabel(15, HudhudPlay.ink, height: 1.3)),
                const SizedBox(height: 6),
                _date(),
              ],
            ),
          ),
        ],
      );
}

class ArtikelFallbackImage extends StatelessWidget {
  const ArtikelFallbackImage({super.key});

  @override
  Widget build(BuildContext context) => Container(
        color: HC.surfaceContainer,
        child: const Center(
          child: Icon(Icons.newspaper_outlined, size: 40, color: HC.primary),
        ),
      );
}
