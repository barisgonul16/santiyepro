import 'package:flutter/material.dart';

import '../models/gunluk_kayit.dart';
import '../models/proje.dart';
import '../theme/theme_colors.dart';

/// Bir şantiyenin bugünkü durumu.
class BugunDurumu {
  final Proje proje;

  /// Bugünün kaydı; girilmediyse null.
  final GunlukKayit? bugun;

  /// Bugünden önceki son kayıt; yoksa null.
  final GunlukKayit? onceki;

  /// [onceki] kayıttan bu yana geçen gün; yoksa null.
  final int? gunFarki;
  const BugunDurumu(this.proje, this.bugun, this.onceki, this.gunFarki);

  bool get girildi => bugun != null;

  /// Fiilen durmuş şantiye: hatırlatması kapalı ya da bir aydan uzun süredir
  /// kaydı yok. Bugün kayıt beklenmez, sayaca katılmaz.
  bool get durgun => !girildi && (!proje.kayitHatirlatma || (gunFarki ?? 0) > 30);

  /// [projeler] sırası korunur; durgun şantiyeler sona alınır.
  static List<BugunDurumu> hesapla(List<Proje> projeler, Map<String, List<GunlukKayit>> kayitlar, DateTime simdi) {
    final bugun = DateUtils.dateOnly(simdi);
    final liste = [
      for (final p in projeler)
        () {
          GunlukKayit? bugunku;
          GunlukKayit? onceki;
          for (final k in kayitlar[p.id] ?? const <GunlukKayit>[]) {
            final gun = DateUtils.dateOnly(k.tarih);
            if (gun == bugun) bugunku = k;
            if (gun.isBefore(bugun) && (onceki == null || gun.isAfter(DateUtils.dateOnly(onceki.tarih)))) onceki = k;
          }
          return BugunDurumu(p, bugunku, onceki,
              onceki == null ? null : (bugun.difference(DateUtils.dateOnly(onceki.tarih)).inHours / 24).round());
        }(),
    ];
    return [...liste.where((d) => !d.durgun), ...liste.where((d) => d.durgun)];
  }
}

/// Ana sayfadaki "Bugünün kayıtları": hangi şantiyenin bugünkü kaydı girildi,
/// hangisi eksik. Sağda son kaydın tarihi, altta o günkü ekip yazar. Bugünü
/// eksik olan satıra dokununca [onGir] (bugünün formu), diğerlerinde [onAc].
class BugununKayitlari extends StatelessWidget {
  /// Devam eden şantiyeler.
  final List<Proje> projeler;
  final Map<String, List<GunlukKayit>> kayitlar;
  final void Function(Proje proje) onGir;
  final void Function(Proje proje) onAc;

  /// Testlerde sabit bir gün vermek için.
  final DateTime? simdi;

  const BugununKayitlari({
    super.key,
    required this.projeler,
    required this.kayitlar,
    required this.onGir,
    required this.onAc,
    this.simdi,
  });

  /// Bu kadar gündür kayıt yoksa yazı uyarı rengine döner.
  static const int _uyariGunu = 3;

  static const _aylar = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

  /// Son kayıttaki ekip; kayıt yoksa ya da ekip yazılmadıysa boş.
  static String ekip(BugunDurumu d) {
    final k = d.bugun ?? d.onceki;
    if (k == null) return '';
    return [
      if (k.kalipci > 0) '${k.kalipci} kalıpçı',
      if (k.demirci > 0) '${k.demirci} demirci',
      if (k.diger > 0) '${k.diger} diğer',
    ].join(', ');
  }

  /// Son kaydın tarihi: "bugün", "dün", "17 Ara" ya da "kayıt yok".
  static String tarih(BugunDurumu d) {
    if (d.girildi) return 'bugün';
    final son = d.onceki?.tarih;
    if (son == null) return 'kayıt yok';
    return d.gunFarki == 1 ? 'dün' : '${son.day} ${_aylar[son.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final liste = BugunDurumu.hesapla(projeler, kayitlar, simdi ?? DateTime.now());
    final beklenen = liste.where((d) => !d.durgun).length;
    final girilen = liste.where((d) => d.girildi).length;
    final tamam = beklenen > 0 && girilen == beklenen;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: ThemeColors.cardBackground(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Bugünün kayıtları',
                          style: TextStyle(
                              color: ThemeColors.textPrimary(context), fontSize: 17, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    if (beklenen > 0)
                      Text(tamam ? 'Hepsi girildi' : '$girilen / $beklenen girildi',
                          style: TextStyle(
                              color: tamam || girilen > 0 ? ThemeColors.iyi(context) : ThemeColors.textSecondary(context),
                              fontSize: 14,
                              fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: beklenen == 0 ? 0 : girilen / beklenen,
                    minHeight: 6,
                    color: ThemeColors.iyi(context),
                    backgroundColor: ThemeColors.border(context),
                  ),
                ),
              ],
            ),
          ),
          for (final d in liste) _satir(context, d),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _satir(BuildContext context, BugunDurumu d) {
    final soluk = ThemeColors.textTertiary(context);
    final renk = d.girildi ? ThemeColors.iyi(context) : (d.durgun ? soluk : ThemeColors.uyari(context));
    final gecikti = !d.girildi && !d.durgun && (d.gunFarki ?? 0) >= _uyariGunu;
    final altYazi = ekip(d);
    return InkWell(
      onTap: () => d.girildi || d.durgun ? onAc(d.proje) : onGir(d.proje),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(d.girildi ? Icons.check_circle : Icons.radio_button_unchecked,
                color: renk, size: 26, semanticLabel: d.girildi ? 'girildi' : 'eksik'),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(d.proje.ad,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: d.durgun ? ThemeColors.textSecondary(context) : ThemeColors.textPrimary(context),
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                  if (altYazi.isNotEmpty)
                    Text(altYazi,
                        style: TextStyle(
                            color: d.durgun ? soluk : ThemeColors.textSecondary(context), fontSize: 14)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(tarih(d),
                style: TextStyle(
                    color: d.girildi || d.durgun || gecikti ? renk : ThemeColors.textSecondary(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
            Icon(Icons.chevron_right, color: soluk),
          ],
        ),
      ),
    );
  }
}
