import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/theme_mode_provider.dart';

/// Nama pilihan tema untuk nilai baris "Tema".
String themeModeLabel(BuildContext context, ThemeMode mode) => switch (mode) {
      ThemeMode.dark => context.t('akun.settings.theme_dark_short'),
      ThemeMode.system => context.t('akun.settings.theme_system'),
      ThemeMode.light => context.t('akun.settings.theme_light'),
    };

/// Lembar pilihan tema: Terang, Gelap, Ikuti sistem.
Future<void> showThemeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: HudhudPlay.background,
    showDragHandle: true,
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final current = ref.watch(themeModeProvider);
      Widget option(ThemeMode mode, IconData icon, String subtitleKey) {
        final selected = mode == current;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TactileCard(
            semanticLabel: themeModeLabel(ctx, mode),
            borderColor: selected ? HC.primaryContainer : HudhudPlay.outline,
            color: selected ? HC.primaryFixed : HudhudPlay.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () => ref.read(themeModeProvider.notifier).set(mode),
            child: Row(children: [
              Icon(icon, color: selected ? HC.primary : HudhudPlay.inkMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(themeModeLabel(ctx, mode),
                        style: hLabel(16, HudhudPlay.ink)),
                    Text(ctx.t(subtitleKey), style: hBody(12)),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle, color: HC.primary),
            ]),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.t('akun.settings.theme'), style: hHeadline(22)),
              const SizedBox(height: 16),
              option(ThemeMode.light, Icons.light_mode_outlined,
                  'akun.settings.theme_light_desc'),
              option(ThemeMode.dark, Icons.dark_mode_outlined,
                  'akun.settings.theme_dark_desc'),
              option(ThemeMode.system, Icons.brightness_auto_outlined,
                  'akun.settings.theme_system_desc'),
            ],
          ),
        ),
      );
    }),
  );
}
