import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/screens/gunluk_rapor_sayfa.dart';

/// 1x1 beyaz PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53,
  0xDE, 0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0xD7, 0x63, 0xF8, 0xFF, 0xFF, 0x3F,
  0x00, 0x05, 0xFE, 0x02, 0xFE, 0xA7, 0x35, 0x81, 0x84, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E,
  0x44, 0xAE, 0x42, 0x60, 0x82,
]);

double _olcek(WidgetTester tester) =>
    tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!.value.getMaxScaleOnAxis();

Future<void> _ac(WidgetTester tester, {Stream<Uint8List> Function(Uint8List)? resimler}) async {
  tester.view.physicalSize = const Size(1080, 2000);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: RaporOnizlemeSayfa(
      pdf: Uint8List(10),
      dosyaAdi: 'rapor.pdf',
      onPaylas: () async {},
      onKaydet: () async {},
      sayfaResimleri: resimler ?? (_) => Stream.fromIterable([_png, _png]),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sayfalar alt alta gösterilir', (tester) async {
    await _ac(tester);
    expect(find.byKey(const ValueKey('pdf_sayfa_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('pdf_sayfa_1')), findsOneWidget);
    expect(find.textContaining('2 sayfa'), findsOneWidget);
    expect(_olcek(tester), 1.0);
  });

  testWidgets('çift dokununca yakınlaşır, tekrar çift dokununca sığar', (tester) async {
    await _ac(tester);
    final yer = tester.getCenter(find.byKey(const ValueKey('pdf_sayfa_0')));
    await tester.tapAt(yer);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(yer);
    await tester.pumpAndSettle();
    expect(_olcek(tester), closeTo(2.5, 0.01));

    await tester.tapAt(yer);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(yer);
    await tester.pumpAndSettle();
    expect(_olcek(tester), closeTo(1.0, 0.01));
  });

  testWidgets('yakınlaştır/uzaklaştır düğmeleri 1 ile 5 kat arasında kalır', (tester) async {
    await _ac(tester);
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('Yakınlaştır'));
      await tester.pump();
    }
    expect(_olcek(tester), closeTo(5.0, 0.01));
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('Uzaklaştır'));
      await tester.pump();
    }
    expect(_olcek(tester), closeTo(1.0, 0.01));
  });

  testWidgets('sayfalar oluşturulamazsa açıklama gösterilir, paylaşma düğmesi kalır', (tester) async {
    await _ac(tester, resimler: (_) => Stream.error(Exception('bozuk')));
    expect(find.textContaining('Önizleme gösterilemedi'), findsOneWidget);
    expect(find.text('Paylaş'), findsOneWidget);
  });
}
