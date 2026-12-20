import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/models/menu_bottom_data.dart';

final homeBottomNavIndexProvider = StateProvider<int>((ref) => 0);

/// Urutan tab bawah (Stitch "Hudhud - Beranda"): Beranda, Al-Qur'an,
/// Ibadah, Liga, Akun.
const homeTabs = <BottomBarEnum>[
  BottomBarEnum.beranda,
  BottomBarEnum.alquran,
  BottomBarEnum.ibadah,
  BottomBarEnum.liga,
  BottomBarEnum.account,
];

int homeTabIndex(BottomBarEnum tab) => homeTabs.indexOf(tab);

final homeBottomNavTypeProvider = Provider<BottomBarEnum>((ref) {
  final index = ref.watch(homeBottomNavIndexProvider);
  if (index < 0 || index >= homeTabs.length) return BottomBarEnum.beranda;
  return homeTabs[index];
});

final homeBottomMenuListProvider = Provider<List<BottomMenuModel>>((ref) {
  const titles = {
    BottomBarEnum.beranda: 'Beranda',
    BottomBarEnum.alquran: "Al-Qur'an",
    BottomBarEnum.ibadah: 'Ibadah',
    BottomBarEnum.liga: 'Liga',
    BottomBarEnum.account: 'Akun',
  };
  return [
    for (final tab in homeTabs)
      BottomMenuModel(
        icon: '',
        activeIcon: '',
        title: titles[tab],
        navType: tab,
      ),
  ];
});
