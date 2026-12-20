import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_ui.dart';
import 'package:masjid_app/core/network/app_exception.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/providers/kisah_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class KisahDetailPage extends ConsumerWidget {
  const KisahDetailPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id =
        int.tryParse(GoRouterState.of(context).pathParameters['id'] ?? '');
    final t = context.hudhud;
    if (id == null || id < 1) {
      return const Scaffold(body: Center(child: Text('Kisah tidak ditemukan')));
    }
    final story = ref.watch(kisahDetailProvider(id));
    return Scaffold(
      backgroundColor: t.sand,
      appBar: AppBar(title: const Text('Baca Kisah')),
      body: SafeArea(
          child: story.when(
        loading: () => ListView(padding: EdgeInsets.all(t.spaceLg), children: [
          Container(height: 32, color: t.surface),
          SizedBox(height: t.spaceLg),
          Container(height: 280, color: t.surface),
        ]),
        error: (error, __) => HudhudStateView(
          icon: error is NotFoundException
              ? LucideIcons.bookOpen
              : LucideIcons.wifiOff,
          title: error is NotFoundException
              ? 'Kisah tidak ditemukan'
              : 'Kisah belum dapat dibuka',
          message: error is NotFoundException
              ? 'Kisah mungkin sudah tidak tersedia.'
              : 'Periksa koneksi atau coba lagi nanti.',
          actionLabel: 'Coba lagi',
          onAction: () => ref.invalidate(kisahDetailProvider(id)),
        ),
        data: (item) => SingleChildScrollView(
          padding:
              EdgeInsets.fromLTRB(t.spaceLg, t.spaceMd, t.spaceLg, t.spaceXl),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.kategoriNama,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: t.terracottaDark)),
            SizedBox(height: t.spaceSm),
            Text(item.judul, style: Theme.of(context).textTheme.headlineSmall),
            SizedBox(height: t.spaceLg),
            SelectableText(item.isi,
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(height: 1.7)),
            SizedBox(height: t.spaceXl),
            const HudhudSectionHeader(title: 'Rujukan'),
            SizedBox(height: t.spaceSm),
            for (final line in item.rujukan
                .split('\n')
                .where((line) => line.trim().isNotEmpty))
              Padding(
                padding: EdgeInsets.only(bottom: t.spaceXs),
                child: line.startsWith('https://')
                    ? Semantics(
                        link: true,
                        child: InkWell(
                          onTap: () => launchUrl(Uri.parse(line),
                              mode: LaunchMode.externalApplication),
                          child: Text(line,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                      color: t.terracottaDark,
                                      decoration: TextDecoration.underline)),
                        ),
                      )
                    : SelectableText(line,
                        style: Theme.of(context).textTheme.bodyMedium),
              ),
          ]),
        ),
      )),
    );
  }
}
