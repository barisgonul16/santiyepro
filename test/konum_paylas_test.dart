import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/screens/haritalar_sayfa.dart';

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

  testWidgets('her konum kartında paylaş ve sil düğmesi var', (tester) async {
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
