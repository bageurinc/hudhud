import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

enum HudhudDayPeriod { morning, midday, dusk, night }

class HudhudCompanionState {
  const HudhudCompanionState({
    required this.period,
    required this.greeting,
    required this.message,
    required this.assetPath,
  });

  final HudhudDayPeriod period;
  final String greeting;
  final String message;
  final String assetPath;
}

HudhudCompanionState resolveHudhudCompanion(
  DateTime now,
  JadwalShalatModel? schedule,
) {
  final minutes = now.hour * 60 + now.minute;
  final subuh = _minutes(schedule?.subuh) ?? 5 * 60;
  final dzuhur = _minutes(schedule?.dzuhur) ?? 12 * 60;
  final ashar = _minutes(schedule?.ashar) ?? 15 * 60;
  final maghrib = _minutes(schedule?.maghrib) ?? 18 * 60;
  final isya = _minutes(schedule?.isya) ?? 19 * 60;

  if (minutes >= subuh && minutes < dzuhur) {
    return HudhudCompanionState(
      period: HudhudDayPeriod.morning,
      greeting: i18n('amalan.selamat_pagi'),
      message: i18n('amalan.awali_hari_dengan_satu_langkah'),
      assetPath: 'assets/img/hudhud/morning.png',
    );
  }
  if (minutes >= dzuhur && minutes < ashar) {
    return HudhudCompanionState(
      period: HudhudDayPeriod.midday,
      greeting: i18n('amalan.jeda_sejenak'),
      message: i18n('amalan.tarik_napas_luruskan_niat_lalu'),
      assetPath: 'assets/img/hudhud/midday.png',
    );
  }
  if (minutes >= ashar && minutes < isya) {
    return HudhudCompanionState(
      period: HudhudDayPeriod.dusk,
      greeting: minutes < maghrib
          ? i18n('amalan.menjelang_petang')
          : i18n('amalan.selamat_petang'),
      message: i18n('amalan.tutup_kesibukan_hari_ini_dengan'),
      assetPath: 'assets/img/hudhud/dusk.png',
    );
  }
  return HudhudCompanionState(
    period: HudhudDayPeriod.night,
    greeting: i18n('amalan.malam_yang_tenang'),
    message: i18n('amalan.sempurnakan_hari_dengan_doa_sebelum'),
    assetPath: 'assets/img/hudhud/night.png',
  );
}

int? _minutes(String? value) {
  if (value == null) return null;
  final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(value);
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  if (hour == null || minute == null || hour > 23 || minute > 59) return null;
  return hour * 60 + minute;
}
