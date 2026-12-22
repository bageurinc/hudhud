import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/quran_provider.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';

/// Nama bahasa aktif, untuk nilai baris "Bahasa" di Akun dan Pengaturan.
String currentLanguageName(BuildContext context) =>
    AppLanguages.byCode(context.languageCode).name;

/// Ganti bahasa app dan simpan pilihannya.
Future<void> changeLanguage(BuildContext context, AppLanguage language) async {
  PreferencesService.languageCode = language.code;
  ProviderScope.containerOf(context).read(quranLangProvider.notifier).state = language.code;
  await context.setLocale(language.locale);
}

/// Lembar pilihan bahasa: satu kartu per bahasa di `languages.json`.
Future<void> showLanguageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: HudhudPlay.background,
    showDragHandle: true,
    builder: (ctx) {
      final current = ctx.languageCode;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.t('language.title'), style: hHeadline(22)),
              const SizedBox(height: 4),
              Text(ctx.t('language.subtitle'), style: hBody(14)),
              const SizedBox(height: 16),
              for (final lang in AppLanguages.all) ...[
                TactileCard(
                  semanticLabel: lang.name,
                  borderColor: lang.code == current
                      ? HC.primaryContainer
                      : HudhudPlay.outline,
                  color: lang.code == current
                      ? HC.primaryFixed
                      : HudhudPlay.surface,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (lang.code != current) {
                      await changeLanguage(context, lang);
                    }
                  },
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(lang.name, style: hLabel(16, HudhudPlay.ink)),
                          if (lang.englishName != lang.name)
                            Text(lang.englishName, style: hBody(12)),
                        ],
                      ),
                    ),
                    if (lang.code == current)
                      Icon(Icons.check_circle, color: HC.primary),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      );
    },
  );
}
