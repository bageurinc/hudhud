import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_toast.dart';

void main() {
  testWidgets('toast shows a message and preserves its action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) {
        return TextButton(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
            HudhudSnackBar(
              content: const Text('Halaman selesai'),
              action: SnackBarAction(
                  label: 'Lanjut', onPressed: () => tapped = true),
            ),
          ),
          child: const Text('Tampilkan'),
        );
      })),
    ));
    await tester.tap(find.text('Tampilkan'));
    await tester.pumpAndSettle();
    expect(find.text('Halaman selesai'), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    expect(tapped, isTrue);

    // Pastikan snackbar memakai RoundedRectangleBorder (bukan StadiumBorder oval).
    final snack = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snack.shape, isA<RoundedRectangleBorder>());
  });
}
