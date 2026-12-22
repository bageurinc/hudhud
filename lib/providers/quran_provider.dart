import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/providers/api_providers.dart';

/// Bahasa terjemahan ayat (`id`/`en`). Diganti oleh `changeLanguage`; provider
/// terjemahan menontonnya supaya memuat ulang saat bahasa berubah.
final quranLangProvider = StateProvider<String>((ref) => AppLanguages.currentCode);

/// Kode bahasa apa pun dikirim; server (tabel ayat_terjemahan) jatuh ke Indonesia bila belum ada.
Map<String, dynamic> quranLangParam(String code) => code == 'id' ? const {} : {'lang': code};

// Surah list provider with search query parameter
final surahListProvider = FutureProvider.family<List<SurahModel>, String>((ref, search) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get<List<SurahModel>>(
      ApiEndpoints.quranSurah,
      queryParameters: search.isNotEmpty ? {'search': search} : null,
      fromJson: (json) {
        if (json is List) {
          return json.map((item) => SurahModel.fromJson(item as Map<String, dynamic>)).toList();
        }
        return [];
      },
    );
    return response.data ?? [];
  } catch (e) {
    return [];
  }
});

/// Parameter pencarian ayat; `surah` null = seluruh Al-Qur'an.
class QuranSearchParams {
  const QuranSearchParams(this.query, {this.surah, this.page = 1});

  final String query;
  final int? surah;
  final int page;

  @override
  bool operator ==(Object other) =>
      other is QuranSearchParams &&
      other.query == query &&
      other.surah == surah &&
      other.page == page;

  @override
  int get hashCode => Object.hash(query, surah, page);
}

/// `GET /quran/search` — cari di terjemahan & Latin, atau rujukan "2:255".
/// Galat diteruskan supaya layar bisa menawarkan "Coba lagi".
final quranSearchProvider = FutureProvider.autoDispose
    .family<QuranSearchPage, QuranSearchParams>((ref, params) async {
  final apiClient = ref.watch(apiClientProvider);
  final lang = ref.watch(quranLangProvider);
  final response = await apiClient.get<dynamic>(
    ApiEndpoints.quranSearch,
    queryParameters: {
      ...quranLangParam(lang),
      'q': params.query,
      if (params.surah != null) 'surah': params.surah,
      'page': params.page,
      'limit': 20,
    },
  );
  final raw = response.rawJson;
  if (raw == null || !response.success) return QuranSearchPage.empty;
  return QuranSearchPage.fromJson(raw);
});

// Random Ayat provider
final randomAyatProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.baseUrl}/quran/random-surah',
      fromJson: (json) => (json is Map<String, dynamic>) ? json : {},
    );
    return response.data ?? {};
  } catch (_) {
    return {};
  }
});

// Detail ayat provider
final surahDetailProvider = FutureProvider.family<List<AyatModel>, int>((ref, surahId) async {
  final apiClient = ref.watch(apiClientProvider);
  final lang = ref.watch(quranLangProvider);
  try {
    final response = await apiClient.get<List<AyatModel>>(
      '${ApiEndpoints.quranDetail}/$surahId',
      queryParameters: quranLangParam(lang),
      fromJson: (json) {
        if (json is Map && json['list'] is List) {
          return (json['list'] as List)
              .map((item) => AyatModel.fromJson(item as Map<String, dynamic>))
              .toList();
        }
        return [];
      },
    );
    return response.data ?? [];
  } catch (e) {
    return [];
  }
});

// Bookmark Notifier
class QuranBookmarkNotifier extends StateNotifier<QuranBookmark?> {
  QuranBookmarkNotifier() : super(null) {
    _load();
  }

  void _load() {
    final jsonStr = PreferencesService.getString('quran_bookmark');
    if (jsonStr != null) {
      try {
        state = QuranBookmark.fromJson(jsonDecode(jsonStr));
      } catch (_) {}
    }
  }

  Future<void> saveBookmark(QuranBookmark bookmark) async {
    state = bookmark;
    await PreferencesService.setString('quran_bookmark', jsonEncode(bookmark.toJson()));
  }
}

final quranBookmarkProvider = StateNotifierProvider<QuranBookmarkNotifier, QuranBookmark?>((ref) {
  return QuranBookmarkNotifier();
});

// Audio Player State & Controller
class AudioState {
  final bool isPlaying;
  final int? currentAyat;
  final bool isLoading;

  AudioState({
    this.isPlaying = false,
    this.currentAyat,
    this.isLoading = false,
  });

  AudioState copyWith({bool? isPlaying, int? currentAyat, bool? isLoading}) {
    return AudioState(
      isPlaying: isPlaying ?? this.isPlaying,
      currentAyat: currentAyat ?? this.currentAyat,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class QuranAudioNotifier extends StateNotifier<AudioState> {
  final AudioPlayer _player = AudioPlayer();

  QuranAudioNotifier() : super(AudioState()) {
    _player.playerStateStream.listen((playerState) {
      if (playerState.processingState == ProcessingState.completed) {
        state = state.copyWith(isPlaying: false, currentAyat: null);
      } else {
        state = state.copyWith(isPlaying: playerState.playing);
      }
    });
  }

  Future<void> playAyat(AyatModel ayat) async {
    if (ayat.audioUrl.isEmpty) return;
    try {
      state = state.copyWith(isLoading: true, currentAyat: ayat.ayat);
      await _player.setUrl(ayat.audioUrl);
      await _player.play();
      state = state.copyWith(isLoading: false, isPlaying: true);
    } catch (e) {
      state = state.copyWith(isLoading: false, isPlaying: false);
    }
  }

  Future<void> stop() async {
    await _player.stop();
    state = state.copyWith(isPlaying: false, currentAyat: null);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}

final quranAudioProvider = StateNotifierProvider.autoDispose<QuranAudioNotifier, AudioState>((ref) {
  return QuranAudioNotifier();
});
