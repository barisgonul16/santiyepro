import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/models/app_settings.dart';
import 'package:santiyepro/models/gunluk_kayit.dart';
import 'package:santiyepro/models/proje.dart';
import 'package:santiyepro/screens/ana_sayfa.dart';
import 'package:santiyepro/screens/ayarlar_sayfa.dart';
import 'package:santiyepro/screens/gunluk_rapor_sayfa.dart';
import 'package:santiyepro/screens/hakedis_hatirlatma_sayfa.dart';
import 'package:santiyepro/screens/haritalar_sayfa.dart';
import 'package:santiyepro/screens/proje_detay_sayfa.dart';
import 'package:santiyepro/screens/takvim_sayfa.dart';
import 'package:santiyepro/screens/yemek_sayfa.dart';
import 'package:santiyepro/screens/yevmiyeler_sayfa.dart';
import 'package:santiyepro/services/hava_servisi.dart';
import 'package:santiyepro/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _Havasiz implements HavaServisi {
  @override
  Future<GunHavasi?> gunHavasi(DateTime gun) async => null;
}

/// Ayarlar > Yazı boyutu "Çok büyük" (1.3) ve dar telefon (360 dp) ile ana
/// ekranlar taşmadan çizilmeli. Taşma (RenderFlex overflow) testi düşürür.
Future<void> _gercekYaziTipi() async {
  // Testin varsayilan yazi tipi her harfi kare genisliginde cizer; gercekci
  // olcum icin Flutter'in kendi Roboto'su yuklenir.
  final klasor = Directory('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts');
  Future<void> yukle(String aile, bool Function(String ad) uygun) async {
    final yukleyici = FontLoader(aile);
    for (final f in klasor.listSync().whereType<File>()) {
      if (uygun(f.uri.pathSegments.last.toLowerCase())) {
        yukleyici.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await yukleyici.load();
  }

  await yukle('Roboto', (ad) => const {'roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf'}.contains(ad));
  await yukle('MaterialIcons', (ad) => ad == 'materialicons-regular.otf');
}

void main() {
  setUpAll(_gercekYaziTipi);

  late Directory klasor;
  const kanal = MethodChannel('plugins.flutter.io/path_provider');
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'ŞantiyePro', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    klasor = Directory.systemTemp.createTempSync('buyuk_yazi_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (_) async => klasor.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(kanal, null);
    klasor.deleteSync(recursive: true);
  });

  final simdi = DateTime.now();
  final ay = DateTime(simdi.year, simdi.month);
  final proje = Proje(
    id: 'v',
    ad: 'Vatanpress',
    aciklama: 'Sinta',
    baslangicTarihi: DateTime(2026, 1, 1),
    toplamGun: 300,
    kahvaltiVar: true,
    aksamVar: true,
  );
  final kayitlar = [
    for (var g = 0; g < 5; g++)
      GunlukKayit(
        tarih: ay.add(Duration(days: g)),
        kalipci: 10,
        demirci: 9,
        diger: 1,
        kalipciYapilanIs: 'Bodrum idari bina perde kalıbı yapılması, bağ kirişi kalıbı',
        demirciYapilanIs: 'Su basman perdesi idari bina bağlanması',
        beton: '35 m³ idari bina bodrum perde',
        notlar: 'Son mikser slampı yüksek olduğu için geri gönderildi',
        hakedisNotu: 'Bodrumda su: 3 kalıpçıya iş verilemedi',
        yemekKalipci: 10,
        yemekDemirci: 9,
        yemekDiger: 1,
        kahvaltiDiger: 1,
        aksamKalipci: 10,
        hava: 'yagmur',
        havaMin: -2,
        havaMax: 14,
        havaDurdu: g == 2,
        vincler: [VincBilgisi(firmaAdi: 'Akın Vinç', baslangic: '08:00', bitis: '12:30', mola: 30)],
        yevmiyeler: [YevmiyeBilgisi(ekipAdi: 'Kalıpçı Samet', miktar: 4, aciklama: 'söküm')],
      ),
  ];

  for (final olcek in [1.0, 1.3]) {
    Future<void> ciz(WidgetTester tester, Widget sayfa) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(olcek)),
          child: child!,
        ),
        home: sayfa,
      ));
      // Bazı sayfalar diskten okur; gerçek zaman tanınır, dönen simge
      // yüzünden pumpAndSettle kullanılmaz.
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await tester.pump(const Duration(milliseconds: 400));
      }
      // Alt kısımlar da çizilsin.
      final kaydir = find.byType(Scrollable);
      if (kaydir.evaluate().isNotEmpty) {
        await tester.drag(kaydir.first, const Offset(0, -3000), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    Widget detay(int sekme) => ProjeDetaySayfa(
          proje: proje,
          gunlukKayitlar: kayitlar,
          onKayitEkle: (_) {},
          onKayitGuncelle: (_, _) {},
          projeGunlukKayitlari: {'v': kayitlar},
          ekipler: const ['Kalıpçı Samet'],
          baslangicSekmesi: sekme,
          acilisTarihi: ay,
          havaServisi: _Havasiz(),
        );

    group('x${(olcek * 10).round()}', () {
      for (final (sekme, ad) in [(0, 'genel'), (1, 'giris'), (2, 'puantaj'), (3, 'hakedis')]) {
        testWidgets(ad, (tester) async {
          await ciz(tester, detay(sekme));
        });
      }

      testWidgets('yemek', (tester) async {
        await ciz(tester, Scaffold(body: YemekSayfaPage(projeler: [proje], projeGunlukKayitlari: {'v': kayitlar})));
      });

      testWidgets('hatirlatma', (tester) async {
        await ciz(
            tester,
            Scaffold(
              body: HakedisHatirlatmaSayfa(
                projeler: [proje],
                projeGunlukKayitlari: {'v': kayitlar},
                onGunlukKayitGuncelle: (_, _, _) {},
              ),
            ));
      });

      testWidgets('yevmiyeler', (tester) async {
        await ciz(
            tester,
            YevmiyelerSayfaPage(
              projeler: [proje],
              projeGunlukKayitlari: {'v': kayitlar},
              onGunlukKayitGuncelle: (_, _, _) {},
              ekipler: const ['Kalıpçı Samet'],
              onEkiplerGuncelle: (_) {},
            ));
      });

      testWidgets('ayarlar', (tester) async {
        await ciz(
            tester, Scaffold(body: AyarlarSayfaPage(currentSettings: AppSettings(), onSettingsChanged: (_) {})));
      });

      testWidgets('rapor', (tester) async {
        await ciz(tester, Scaffold(body: GunlukRaporSayfaPage(projeler: [proje], projeGunlukKayitlari: {'v': kayitlar})));
      });

      testWidgets('takvim', (tester) async {
        await ciz(tester, Scaffold(body: TakvimSayfaPage(projeler: [proje], projeGunlukKayitlari: {'v': kayitlar})));
      });

      testWidgets('anasayfa', (tester) async {
        await ciz(
            tester,
            Scaffold(
              body: AnaSayfaPage(
                hatirlaticilar: const [],
                projeler: [proje],
                gorevler: const [],
                notlar: const [],
                onHatirlaticiEkle: (_) {},
                onHatirlaticiSil: (_) {},
                onHatirlaticiTamamla: (_) {},
                onHatirlaticiDuzenle: (_, _) {},
                onPageChange: (_) {},
                projeGunlukKayitlari: {'v': kayitlar},
                ekipler: const [],
                onGunlukKayitEkle: (_, _) {},
                onGunlukKayitGuncelle: (_, _, _) {},
              ),
            ));
        // Ses düğmesinin iki seçeneği de sığmalı.
        await tester.ensureVisible(find.text('Sesle kayıt gir'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Sesle kayıt gir'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Bir kerede anlat'), findsOneWidget);
        expect(find.text('Soru-cevap (eller serbest)'), findsOneWidget);
      });

      testWidgets('haritalar', (tester) async {
        await ciz(
            tester,
            Scaffold(
              body: HaritalarSayfaPage(
                savedLocations: [
                  LocationItem(name: 'Yüner Gülka yapı', latitude: 40.0094171, longitude: 28.3161255, type: 'Şantiye'),
                ],
                onAddLocation: (_) {},
                onDeleteLocation: (_) {},
              ),
            ));
      });
    });
  }
}
