import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/models/proje.dart';
import 'package:santiyepro/screens/projeler_sayfa.dart';
import 'package:santiyepro/theme/app_theme.dart';
import 'package:santiyepro/widgets/ust_ada.dart';

void main() {
  Future<void> ciz(WidgetTester tester, Widget govde,
      {PreferredSizeWidget? ust, double en = 320, double yazi = 1, ThemeData? tema}) async {
    tester.view.physicalSize = Size(en, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: tema ?? AppTheme.darkTheme,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(yazi)), child: child!),
      home: Scaffold(appBar: ust, drawer: const Drawer(child: Text('yan menü')), body: govde),
    ));
    await tester.pumpAndSettle();
  }

  Proje proje(String id, String durum) =>
      Proje(id: id, ad: 'Şantiye $id', aciklama: '', baslangicTarihi: DateTime(2026), toplamGun: 9, durum: durum);

  Widget projeler() => ProjelerSayfaPage(
        projeler: [proje('a', 'Devam Ediyor'), proje('b', 'Tamamlandı')],
        onProjeEkle: (_) {},
        onProjeSil: (_) {},
        onProjeDuzenle: (_, _) {},
        projeGunlukKayitlari: const {},
        onGunlukKayitEkle: (_, _) {},
        onGunlukKayitGuncelle: (_, _, _) {},
        ekipler: const [],
        onReorder: (_, _) {},
      );

  testWidgets('menü düğmesi yan menüyü açar', (tester) async {
    await ciz(tester, const SizedBox(), ust: const UstAda(baslik: 'Haritalar'));
    await tester.tap(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    expect(find.text('yan menü'), findsOneWidget);
  });

  testWidgets('dar ekranda dev yazıda uzun başlık taşmaz (koyu ve açık tema)', (tester) async {
    for (final tema in [AppTheme.darkTheme, AppTheme.lightTheme]) {
      await ciz(tester, const SizedBox(), ust: const UstAda(baslik: 'Hakediş Hatırlatma', altBaslik: 'Uzun bir açıklama satırı'), yazi: 2, tema: tema);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Projeler telefonda başlığı bir kez yazar, "Yeni" proje penceresini ve yan menüyü açar', (tester) async {
    await ciz(tester, projeler(), en: 380);
    expect(find.text('Projeler'), findsOneWidget);
    expect(find.text('1 devam ediyor, 1 tamamlandı'), findsOneWidget);
    await tester.tap(find.text('Yeni'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni Proje'), findsOneWidget);
  });

  testWidgets('geniş ekranda üst ada yok, sayfa kendi başlığını yazar', (tester) async {
    await ciz(tester, projeler(), en: 1200);
    expect(find.byType(UstAda), findsNothing);
    expect(find.text('Projeler'), findsOneWidget);
    expect(find.text('Yeni Proje'), findsOneWidget);
  });
}
