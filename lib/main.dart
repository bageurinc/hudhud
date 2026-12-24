import 'dart:ui' show PlatformDispatcher;
import 'package:masjid_app/components/hudhud_toast.dart';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:masjid_app/core/widget/home_widget_sync.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:masjid_app/configs/firebase_message_setup.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/notifications/adzan_keeper.dart';
import 'package:masjid_app/core/notifications/adzan_scheduler.dart';
import 'package:masjid_app/core/notifications/adzan_sync.dart';
import 'package:masjid_app/core/review/review_prompt.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/theme/hudhud_theme_scope.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/providers/theme_mode_provider.dart';
import 'package:masjid_app/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await PreferencesService.init();
  ReviewPrompt.recordOpen();
  // Bahasa dikelola sendiri (PreferencesService.languageCode); kunci lama
  // easy_localization dibuang supaya tidak mengalahkan pilihan user.
  await PreferencesService.remove('locale');
  await EasyLocalization.ensureInitialized();
  await AppLanguages.load();
  await initializeDateFormatting('id_ID', null);
  await initializeDateFormatting('en', null);

  try {
    // Izin lokasi & notifikasi sengaja tidak diminta di sini. Keduanya baru
    // diminta saat user menekan tombolnya: lokasi di DashboardHeader, notifikasi
    // saat mengaktifkan adzan di Pengaturan Umum.
    await SetupFirebase.initFirebase();
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  if (!kIsWeb && kReleaseMode && Platform.isAndroid) {
    try {
      InAppUpdate.checkForUpdate().then((updateInfo) async {
        if (updateInfo.updateAvailability ==
            UpdateAvailability.updateAvailable) {
          try {
            await InAppUpdate.performImmediateUpdate();
            HudhudToast.showToast(
                msg: i18n('lainnya.silahkah_buka_ulang_aplikasi'),
                toastLength: Toast.LENGTH_LONG,
                gravity: ToastGravity.CENTER);
          } catch (e) {
            debugPrint('Update error: $e');
          }
        }
      }, onError: (e) => debugPrint('Check update error: $e'));
    } catch (e) {
      debugPrint('InAppUpdate error: $e');
    }
  }

  runApp(
    ProviderScope(
      child: EasyLocalization(
        supportedLocales: AppLanguages.locales,
        path: i18nRoot,
        assetLoader: const ModularJsonAssetLoader(),
        startLocale: AppLanguages.startLocale(
          PreferencesService.languageCode,
          deviceCode: PlatformDispatcher.instance.locale.languageCode,
        ),
        fallbackLocale: AppLanguages.fallbackLocale,
        useFallbackTranslations: true,
        useOnlyLangCode: true,
        saveLocale: false,
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    AppLanguages.currentCode = context.locale.languageCode;
    // Widget layar utama Android ikut jadwal, lokasi, tema, dan bahasa.
    ref.watch(homeWidgetSyncProvider(context.locale.languageCode));

    // Pasang ulang jadwal notifikasi adzan setiap app dibuka, dan setiap kali
    // jadwal sholat dari server berubah.
    ref.listen(jadwalShalatProvider, (previous, next) {
      final jadwal = next.valueOrNull;
      if (jadwal != null) {
        AdzanScheduler.sync(
          jadwal: jadwal,
          settings: ref.read(appSettingsProvider),
          timeZoneId: ref.read(locationProvider).timeZoneId ?? 'Asia/Jakarta',
          jadwalFor: prayerTimesFor(ref.read(locationProvider)),
        );
      }
    });

    return MaterialApp.router(
      title: 'Hudhud',
      scaffoldMessengerKey: hudhudMessengerKey,
      routerConfig: router,
      supportedLocales: context.supportedLocales,
      localizationsDelegates: context.localizationDelegates,
      locale: context.locale,
      debugShowCheckedModeBanner: false,
      theme: lightTheme(context),
      darkTheme: darkTheme(context),
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) => HudhudThemeScope(
          child: AdzanKeeper(child: I18nRebuilder(child: child!))),
    );
  }
}
