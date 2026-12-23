import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';

/// Koordinatın okunur hali: ilçe/il adı ve iki nokta arası uzaklık.
class KonumAdi {
  static const MethodChannel _kanal = MethodChannel('santiyepro/konum');

  /// "Karacabey, Bursa". Android'in kendi adres servisinden alınır (ücretsiz,
  /// anahtarsız) ve cihazda saklanır; aynı yer bir daha sorulmaz. İnternet
  /// yoksa ya da başka bir sistemdeyse null döner.
  static Future<String?> ilce(double enlem, double boylam) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final anahtar = 'konum_ilce_${enlem.toStringAsFixed(4)}_${boylam.toStringAsFixed(4)}';
      final kayitli = prefs.getString(anahtar);
      if (kayitli != null) return kayitli;
      if (!Platform.isAndroid) return null;
      final ad = await _kanal
          .invokeMethod<String>('ilce', {'enlem': enlem, 'boylam': boylam})
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
      if (ad == null || ad.trim().isEmpty) return null;
      await prefs.setString(anahtar, ad.trim());
      return ad.trim();
    } catch (e) {
      appLog('İlçe adı alınamadı: $e');
      return null;
    }
  }

  /// Kuş uçuşu uzaklık (km).
  static double uzaklikKm(double enlem1, double boylam1, double enlem2, double boylam2) {
    double rad(double d) => d * math.pi / 180;
    final dE = rad(enlem2 - enlem1), dB = rad(boylam2 - boylam1);
    final a = math.pow(math.sin(dE / 2), 2) +
        math.cos(rad(enlem1)) * math.cos(rad(enlem2)) * math.pow(math.sin(dB / 2), 2);
    return 6371 * 2 * math.asin(math.sqrt(a.toDouble()));
  }

  /// "800 m", "3,4 km", "38 km".
  static String uzaklikMetni(double km) {
    if (km < 1) return '${(km * 100).round() * 10} m';
    if (km < 10) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
    return '${km.round()} km';
  }
}
