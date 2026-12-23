import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/screens/haritalar_sayfa.dart';
import 'package:santiyepro/services/konum_adi.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('paylaşım metni: ad, tür, haritada aç ve yol tarifi bağlantıları, koordinat', () {
    final m = konumPaylasimMetni(LocationItem(name: 'Gera makina', latitude: 40.2123456789, longitude: 29.05, type: 'Şantiye'));
    expect(m.split('\n'), [
      '📍 Gera makina (Şantiye)',
      'Haritada aç: https://www.google.com/maps/search/?api=1&query=40.212346,29.05',
      'Yol tarifi: https://www.google.com/maps/dir/?api=1&destination=40.212346,29.05',
      'Koordinat: 40.212346, 29.05',
    ]);
    // "Diğer" türü yazılmaz; tam sayı koordinat bozulmaz.
    expect(konumPaylasimMetni(LocationItem(name: 'Depo', latitude: 40, longitude: -29.5, type: 'Diğer')).split('\n').first,
        '📍 Depo');
    expect(konumPaylasimMetni(LocationItem(name: 'Depo', latitude: 40, longitude: -29.5, type: 'Diğer')),
        contains('query=40,-29.5'));
  });

  test('uzaklık hesabı ve metni', () {
    // İstanbul–Ankara kuş uçuşu ~350 km.
    expect(KonumAdi.uzaklikKm(41.0082, 28.9784, 39.9334, 32.8597), closeTo(350, 5));
    expect(KonumAdi.uzaklikKm(40, 29, 40, 29), 0);
    expect(KonumAdi.uzaklikMetni(0.84), '840 m');
    expect(KonumAdi.uzaklikMetni(3.42), '3,4 km');
    expect(KonumAdi.uzaklikMetni(37.6), '38 km');
  });

  test('kart açıklaması: ilçe ve evden uzaklık; ev yoksa ilçe, o da yoksa tür', () {
    final ev = LocationItem(name: 'ev', latitude: 40.1732, longitude: 29.0768, type: 'Ev');
    final s = LocationItem(name: 'Gera', latitude: 40.2533, longitude: 28.6590, type: 'Şantiye');
    expect(konumAciklamasi(s, [ev, s], 'Karacabey, Bursa'), 'Karacabey, Bursa · evden 37 km');
    expect(konumAciklamasi(s, [ev, s], 'Karacabey, Bursa', evIlce: 'Yıldırım, Bursa'), 'Karacabey · evden 37 km');
    expect(konumAciklamasi(s, [ev, s], 'Bandırma, Balıkesir', evIlce: 'Yıldırım, Bursa'),
        'Bandırma, Balıkesir · evden 37 km');
    expect(konumAciklamasi(s, [ev, s], null), 'evden 37 km');
    expect(konumAciklamasi(s, [s], 'Karacabey, Bursa'), 'Karacabey, Bursa');
    expect(konumAciklamasi(s, [s], null), 'Şantiye');
    expect(konumAciklamasi(ev, [ev, s], null), 'Ev');
  });

  testWidgets('kartta saklanan ilçe yazar, koordinat yazmaz; silmeden önce sorulur', (tester) async {
    SharedPreferences.setMockInitialValues({'konum_ilce_40.2533_28.6590': 'Karacabey, Bursa'});
    final silinen = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HaritalarSayfaPage(
          savedLocations: [LocationItem(name: 'Gera', latitude: 40.2533, longitude: 28.6590, type: 'Şantiye')],
          onAddLocation: (_) {},
          onDeleteLocation: silinen.add,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Karacabey, Bursa'), findsOneWidget);
    expect(find.textContaining('Lat:'), findsNothing);
    expect(find.text('Konum ve Haritalar'), findsNothing);

    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(silinen, isEmpty);
    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(silinen, [0]);
  });

  testWidgets('her konum kartında paylaş ve sil düğmesi var', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HaritalarSayfaPage(
          savedLocations: [
            LocationItem(name: 'Gera makina', latitude: 40.2, longitude: 29.0, type: 'Şantiye'),
            LocationItem(name: 'Ev', latitude: 40.1, longitude: 29.1, type: 'Ev'),
          ],
          onAddLocation: (_) {},
          onDeleteLocation: (_) {},
        ),
      ),
    ));
    expect(find.byTooltip('Konumu paylaş'), findsNWidgets(2));
    expect(find.byTooltip('Sil'), findsNWidgets(2));
  });
}
