import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/models/gunluk_kayit.dart';
import 'package:santiyepro/models/proje.dart';
import 'package:santiyepro/screens/yemek_sayfa.dart';
import 'package:santiyepro/theme/app_theme.dart';

void main() {
  final bugun = DateTime.now();

  Future<void> ciz(WidgetTester tester, {double yazi = 1, double en = 392}) async {
    // Üst ve alt ada düştükten sonra sayfaya kalan yükseklik.
    tester.view.physicalSize = Size(en, 630);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(yazi)), child: child!),
      home: YemekSayfaPage(
        projeler: [
          Proje(id: 'v', ad: 'Vatanpress', aciklama: '', baslangicTarihi: DateTime(2026), toplamGun: 9, kahvaltiVar: true),
        ],
        projeGunlukKayitlari: {
          'v': [
            for (int g = 1; g <= 20; g++)
              GunlukKayit(tarih: DateTime(bugun.year, bugun.month, g), yemekKalipci: 100 + g, kahvaltiDiger: 1),
          ],
        },
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('telefonda en az 11 kayıt birden görünür; satıra dokununca öğün dökümü açılır', (tester) async {
    await ciz(tester);
    expect(find.text('Vatanpress').hitTestable(), findsAtLeastNWidgets(11));
    expect(find.textContaining('Kah.'), findsNothing);
    await tester.tap(find.text('Vatanpress').first);
    await tester.pumpAndSettle();
    expect(find.text('Kah. 1 · Öğle 120'), findsOneWidget);
    await tester.tap(find.text('Vatanpress').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Kah.'), findsNothing);
  });

  testWidgets('toplam satırı ve öğün seçimi; ⋮ menüsünden filtre kaldırılır', (tester) async {
    await ciz(tester);
    expect(find.text('20 kayıt'), findsOneWidget);
    expect(find.text('2230'), findsOneWidget); // 2210 öğle + 20 kahvaltı
    await tester.tap(find.text('Kahvaltı'));
    await tester.pumpAndSettle();
    expect(find.text('2230'), findsNothing);
    await tester.tap(find.byTooltip('Diğer işlemler'));
    await tester.pumpAndSettle();
    expect(find.text("Excel'e aktar"), findsOneWidget);
    await tester.tap(find.text('Filtreleri kaldır'));
    await tester.pumpAndSettle();
    expect(find.text('Tüm dönem'), findsOneWidget);
  });

  testWidgets('dar ekranda dev yazıda taşmaz', (tester) async {
    await ciz(tester, yazi: 1.6, en: 340);
    expect(tester.takeException(), isNull);
  });
}
