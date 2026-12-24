import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';

/// Permintaan review aplikasi (Google Play in-app review).
///
/// Dua jalur:
/// * [openStore] — baris tetap "Beri nilai aplikasi" di Akun, selalu membuka
///   halaman review di Play Store.
/// * [maybePrompt] — dipanggil di momen positif (kuis bagus, streak 7 hari,
///   tilawah selesai). Hanya tampil bila pemakai sudah cukup lama memakai app
///   dan sudah lewat [kMinInterval] sejak permintaan terakhir.
class ReviewPrompt {
  ReviewPrompt._();

  /// Jangan muncul di awal pemakaian: minimal sekian hari sejak pertama buka
  /// dan sekian hari berbeda aplikasi dibuka.
  static const kMinAge = Duration(days: 3);
  static const kMinActiveDays = 3;

  /// Jeda antar permintaan.
  static const kMinInterval = Duration(days: 30);

  /// Skor kuis minimal (benar / total) yang dianggap bagus.
  static const kGoodQuizRatio = 0.8;

  static const _kFirstOpen = 'hh_review_first_open';
  static const _kActiveDays = 'hh_review_active_days';
  static const _kLastActiveDay = 'hh_review_last_active_day';
  static const _kLastPrompt = 'hh_review_last_prompt';

  /// Murni, supaya mudah dites.
  static bool shouldPrompt({
    required DateTime now,
    required DateTime? firstOpen,
    required int activeDays,
    required DateTime? lastPrompt,
  }) {
    if (firstOpen == null || now.difference(firstOpen) < kMinAge) return false;
    if (activeDays < kMinActiveDays) return false;
    if (lastPrompt != null && now.difference(lastPrompt) < kMinInterval) {
      return false;
    }
    return true;
  }

  static bool isGoodQuiz(int correct, int total) =>
      total > 0 && correct / total >= kGoodQuizRatio;

  /// Panggil sekali tiap aplikasi dibuka.
  static void recordOpen([DateTime? at]) {
    final now = at ?? DateTime.now();
    if (PreferencesService.getInt(_kFirstOpen) == null) {
      PreferencesService.setInt(_kFirstOpen, now.millisecondsSinceEpoch);
    }
    final day = '${now.year}-${now.month}-${now.day}';
    if (PreferencesService.getString(_kLastActiveDay) != day) {
      PreferencesService.setString(_kLastActiveDay, day);
      PreferencesService.setInt(
          _kActiveDays, (PreferencesService.getInt(_kActiveDays) ?? 0) + 1);
    }
  }

  static DateTime? _read(String key) {
    final ms = PreferencesService.getInt(key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Minta review bila syaratnya terpenuhi. Aman dipanggil kapan saja: semua
  /// kegagalan plugin ditelan.
  static Future<bool> maybePrompt({
    DateTime? now,
    Duration delay = const Duration(milliseconds: 1500),
  }) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    final at = now ?? DateTime.now();
    if (!shouldPrompt(
      now: at,
      firstOpen: _read(_kFirstOpen),
      activeDays: PreferencesService.getInt(_kActiveDays) ?? 0,
      lastPrompt: _read(_kLastPrompt),
    )) {
      return false;
    }
    // Catat dulu supaya dua pemicu berdekatan tidak meminta dua kali.
    await PreferencesService.setInt(_kLastPrompt, at.millisecondsSinceEpoch);
    try {
      await Future<void>.delayed(delay);
      final review = InAppReview.instance;
      if (await review.isAvailable()) {
        await review.requestReview();
        return true;
      }
    } catch (e) {
      debugPrint('In-app review error: $e');
    }
    return false;
  }

  /// Buka halaman review di Play Store (baris "Beri nilai aplikasi").
  static Future<void> openStore() async {
    try {
      await InAppReview.instance.openStoreListing();
    } catch (e) {
      debugPrint('Open store listing error: $e');
    }
  }
}
