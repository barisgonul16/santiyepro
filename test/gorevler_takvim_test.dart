import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/screens/gorevler_sayfa.dart';
import 'package:santiyepro/theme/app_theme.dart';

void main() {
  for (final (ad, boyut, gunler) in [
    ('telefon', const Size(392, 900), ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz']),
    ('geniş ekran', const Size(1400, 900), ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz']),
  ]) {
    testWidgets('Görevler takviminde ayın 10-16 arası günleri kendi sütununda ($ad)', (tester) async {
      tester.view.physicalSize = boyut;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: GorevlerSayfaPage(
            gorevler: const [],
            hatirlaticilar: const [],
            onGorevEkle: (_) {},
            onGorevSil: (_) {},
            onGorevTamamla: (_) {},
            onGorevDuzenle: (_, _) {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final bugun = DateTime.now();
      for (int g = 10; g <= 16; g++) {
        final baslik = gunler[DateTime(bugun.year, bugun.month, g).weekday - 1];
        final fark = tester.getCenter(find.text('$g').first).dx - tester.getCenter(find.text(baslik).first).dx;
        expect(fark.abs(), lessThan(12), reason: '$g, $baslik sütununda olmalı');
      }
    });
  }
}
