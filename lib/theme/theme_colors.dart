import 'package:flutter/material.dart';

/// Tema renklerini döndüren yardımcı fonksiyonlar
class ThemeColors {
  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  /// Arka plan rengi
  static Color background(BuildContext context) {
    return isDark(context) ? const Color(0xFF101010) : const Color(0xFFF8F9FA);
  }

  /// Kart arka plan rengi
  static Color cardBackground(BuildContext context) {
    return isDark(context) ? const Color(0xFF2d2d2d) : Colors.white;
  }

  /// Ana sayfa kartlarının kutusu: zeminden az açık, ince kenarlıklı.
  static BoxDecoration anaKart(BuildContext context) {
    return BoxDecoration(
      color: isDark(context) ? const Color(0xFF1C1C1C) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: isDark(context) ? const Color(0xFF333333) : const Color(0xFFE2E4E7)),
    );
  }

  /// Vurgu (turuncu) yazı ve simge rengi. Açık temada beyaz üstünde okunsun
  /// diye koyu turuncu.
  static Color vurgu(BuildContext context) {
    return isDark(context) ? Colors.orange : const Color(0xFFB84A00);
  }

  /// AppBar / Header arka plan
  static Color headerBackground(BuildContext context) {
    return isDark(context) ? const Color(0xFF0d0d0d) : Colors.white;
  }

  /// Birincil metin rengi
  static Color textPrimary(BuildContext context) {
    return isDark(context) ? Colors.white : const Color(0xFF1A1A1A);
  }

  /// İkincil metin rengi. Şantiyede güneş altında da okunsun diye yüksek
  /// kontrastlı (koyu temada %85 beyaz).
  static Color textSecondary(BuildContext context) {
    return isDark(context) ? const Color(0xFFD9D9D9) : const Color(0xFF333333);
  }

  /// Üçüncül metin rengi (soluk; yine de okunur: koyu temada %72 beyaz)
  static Color textTertiary(BuildContext context) {
    return isDark(context) ? const Color(0xFFB8B8B8) : const Color(0xFF555555);
  }

  /// Kenarlık rengi
  static Color border(BuildContext context) {
    return isDark(context) ? Colors.white10 : Colors.black12;
  }

  /// Divider rengi
  static Color divider(BuildContext context) {
    return isDark(context) ? Colors.white10 : Colors.black12;
  }

  /// İkon rengi
  static Color icon(BuildContext context) {
    return isDark(context) ? const Color(0xFFD9D9D9) : const Color(0xFF444444);
  }

  /// Gölge opaklığı
  static double shadowOpacity(BuildContext context) {
    return isDark(context) ? 0.3 : 0.1;
  }

  /// "Yolunda" rengi (son kayıt güncel, bulut eşit). Açık temada koyu yeşil;
  /// açık yeşil beyaz zeminde okunmuyor.
  static Color iyi(BuildContext context) {
    return isDark(context) ? Colors.greenAccent : Colors.green.shade700;
  }

  /// Ekip çubuklarının renkleri; koyu ve açık temada aynıdır (üstlerindeki
  /// sayı koyu renkle yazılır).
  static const Color kalipci = Color(0xFF42A5F5);
  static const Color demirci = Color(0xFFFFA726);
  static const Color digerEkip = Color(0xFF9E9E9E);

  /// "Dikkat" rengi (kayıt gecikmiş, eşitleme eksik).
  static Color uyari(BuildContext context) {
    return isDark(context) ? Colors.amber : Colors.orange.shade900;
  }
}
