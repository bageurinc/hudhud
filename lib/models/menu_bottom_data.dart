enum BottomBarEnum { beranda, alquran, kisah, account }

class BottomMenuModel {
  BottomMenuModel(
      {required this.icon,
      this.title,
      required this.activeIcon,
      required this.navType});

  String icon;
  String activeIcon;
  BottomBarEnum navType;
  String? title;
}
