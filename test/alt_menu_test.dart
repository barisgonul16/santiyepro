import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/theme/app_theme.dart';
import 'package:santiyepro/widgets/custom_bottom_nav_bar.dart';

const _ogeler = [
  BottomNavItem(icon: Icons.home, label: 'Ana Sayfa', color: Colors.cyan),
  BottomNavItem(icon: Icons.folder, label: 'Projeler', color: Colors.blue),
  BottomNavItem(icon: Icons.description, label: 'Günlük Rapor', color: Colors.teal),
  BottomNavItem(icon: Icons.map, label: 'Haritalar', color: Colors.green),
];

void main() {
  Future<List<int>> ciz(WidgetTester tester, int secili, {double yazi = 1, ThemeData? tema}) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dokunulan = <int>[];
    await tester.pumpWidget(MaterialApp(
      theme: tema ?? AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(size: const Size(320, 640), textScaler: TextScaler.linear(yazi)),
        child: Scaffold(
          bottomNavigationBar: CustomBottomNavBar(currentIndex: secili, onTap: dokunulan.add, items: _ogeler),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return dokunulan;
  }

  Color? renk(WidgetTester tester, IconData ikon) => tester.widget<Icon>(find.byIcon(ikon)).color;

  testWidgets('seçili öğe ayrı renkte, dokunuş sırayı bildirir', (tester) async {
    final dokunulan = await ciz(tester, 1);
    expect(renk(tester, Icons.folder), isNot(renk(tester, Icons.home)));
    await tester.tap(find.text('Haritalar'));
    expect(dokunulan, [3]);
  });

  testWidgets('açık sayfa kısayollarda yoksa hiçbiri seçili görünmez; ilk öğe yine dokunulabilir', (tester) async {
    final dokunulan = await ciz(tester, -1);
    expect(renk(tester, Icons.home), renk(tester, Icons.folder));
    await tester.tap(find.text('Ana Sayfa'));
    expect(dokunulan, [0]);
  });

  testWidgets('dar ekranda dev yazıda taşmaz (koyu ve açık tema)', (tester) async {
    for (final tema in [AppTheme.darkTheme, AppTheme.lightTheme]) {
      await ciz(tester, 0, yazi: 2, tema: tema);
      expect(tester.takeException(), isNull);
    }
  });
}
