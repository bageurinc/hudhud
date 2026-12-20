import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/pages/home/nav_icons.dart';

import 'i18n_test_helper.dart';

void main() {
  setUp(() {
    HudhudPlay.dark = false;
    loadI18nForTest('id');
  });

  tearDown(() {
    HudhudPlay.dark = false;
  });

  testWidgets('menampilkan 5 tab dan memilih tab saat diketuk', (tester) async {
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: HudhudBottomNav(
            selected: 0,
            onSelect: (i) => picked = i,
          ),
        ),
      ),
    );

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text("Al-Qur'an"), findsOneWidget);
    expect(find.text('Ibadah'), findsOneWidget);
    expect(find.text('Liga'), findsOneWidget);
    expect(find.text('Akun'), findsOneWidget);
    expect(find.byType(SvgPicture), findsNWidgets(5));

    await tester.tap(find.text("Al-Qur'an"));
    expect(picked, 1);

    await tester.tap(find.text('Ibadah'));
    expect(picked, 2);

    await tester.tap(find.text('Liga'));
    expect(picked, 3);

    await tester.tap(find.text('Akun'));
    expect(picked, 4);
  });

  testWidgets(
      'tombol Ibadah terangkat di atas garis tepi, label sejajar, dan bagian atas bisa disentuh',
      (tester) async {
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: HudhudBottomNav(
              selected: 0,
              includeOverhangSpace: true,
              onSelect: (i) => picked = i,
            ),
          ),
        ),
      ),
    );

    final navRect = tester.getRect(find.byType(HudhudBottomNav));
    final borderTopY = navRect.top + HudhudBottomNav.overhang;

    // SVG Ibadah (36x36) berada di dalam tombol 56x56 yang menonjol di atas border.
    final svgs = find.byType(SvgPicture);
    final ibadahSvgRect = tester.getRect(svgs.at(2));
    final berandaSvgRect = tester.getRect(svgs.at(0));
    expect(ibadahSvgRect.top, lessThan(berandaSvgRect.top));

    // Tombol 56x56 (parent Container) menonjol 6px di atas garis tepi navbar.
    final featuredBox = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.constraints?.minWidth == 56 &&
          w.constraints?.minHeight == 56,
    );
    expect(featuredBox, findsOneWidget);
    final featuredRect = tester.getRect(featuredBox);
    expect(featuredRect.top, lessThan(borderTopY));

    // Ketuk bagian tombol Ibadah yang menonjol di atas garis tepi navbar.
    await tester.tapAt(Offset(featuredRect.center.dx, borderTopY - 3));
    expect(picked, 2);

    // Semua 5 label sejajar pada garis vertikal yang sama.
    final berandaLabelRect = tester.getRect(find.text('Beranda'));
    final ibadahLabelRect = tester.getRect(find.text('Ibadah'));
    final akunLabelRect = tester.getRect(find.text('Akun'));
    expect(ibadahLabelRect.bottom, closeTo(berandaLabelRect.bottom, 0.5));
    expect(akunLabelRect.bottom, closeTo(berandaLabelRect.bottom, 0.5));
  });

  testWidgets('warna desain Stitch dan mode gelap dirender tanpa galat',
      (tester) async {
    // Pastikan ilustrasi akun menggunakan palet hangat Hudhud (bukan biru).
    expect(navIcons['account'], contains('#ffdbd1'));
    expect(navIcons['account'], contains('#bd5537'));
    expect(navIcons['home'], contains('#ffc244'));
    expect(navIcons['quran'], contains('#008374'));
    expect(navIcons['liga'], contains('#bd5537'));

    HudhudPlay.dark = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          bottomNavigationBar: HudhudBottomNav(
            selected: 2,
            ligaBadge: false,
            onSelect: (_) {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Ibadah'), findsOneWidget);
  });
}
