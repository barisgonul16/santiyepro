import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/models/app_settings.dart';

void main() {
  test('yazı boyutu ayarı saklanır; eski ve bozuk ayarda normal okunur', () {
    final a = AppSettings().copyWith(yaziOlcegi: 1.15);
    expect(AppSettings.fromJson(a.toJson()).yaziOlcegi, 1.15);
    // Başka bir ayar değişince korunur.
    expect(a.copyWith(isDarkMode: false).yaziOlcegi, 1.15);
    expect(AppSettings.fromJson({'sehir': 'Bursa'}).yaziOlcegi, 1.0);
    expect(AppSettings.fromJson({'yaziOlcegi': 'büyük'}).yaziOlcegi, 1.0);
    expect(AppSettings.fromJson({'yaziOlcegi': 9}).yaziOlcegi, 1.0);
  });
}
