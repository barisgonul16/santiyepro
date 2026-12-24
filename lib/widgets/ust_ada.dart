import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme_colors.dart';

/// Telefonda sayfanın üstündeki yüzen başlık; alt menünün eşi. Solda yan
/// menü düğmesi, ortada sayfa adı ve kısa bilgi, sağda sayfanın düğmeleri.
class UstAda extends StatelessWidget implements PreferredSizeWidget {
  final String baslik;

  /// Başlığın altındaki kısa bilgi; boşsa başlık tek satırdır.
  final String altBaslik;

  /// Alt başlığın rengi (uyarı göstermek için); verilmezse soluk metin.
  final Color? altRenk;
  final List<Widget> eylemler;

  const UstAda({super.key, required this.baslik, this.altBaslik = '', this.altRenk, this.eylemler = const []});

  /// Telefon düzeni mi? Geniş ekranda sabit yan menü vardır, üst ada yoktur
  /// ve sayfalar kendi başlığını yazar.
  static bool kullanilir(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

  static const double _yukseklik = 62;

  @override
  Size get preferredSize => const Size.fromHeight(_yukseklik + 14);

  /// Başlığını kendi çizen sayfalar için: üstte ada, altında [child].
  Widget ile(BuildContext context, Widget child) {
    return Column(
      children: [
        this,
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final koyu = ThemeColors.isDark(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (koyu ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: SafeArea(
        bottom: false,
        child: Container(
          height: _yukseklik,
          margin: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: koyu ? const Color(0xFF262626) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: koyu ? const Color(0xFF444444) : const Color(0xFFDADDE1)),
          ),
          child: Row(
            children: [
              UstAdaDugme(
                ipucu: 'Menü',
                simge: Icons.menu,
                onTap: () => Scaffold.maybeOf(context)?.openDrawer(),
              ),
              const SizedBox(width: 8),
              Expanded(
                // Uzun ad ve büyük yazı boyutu adaya sığdırılır.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(baslik,
                          maxLines: 1,
                          style: TextStyle(
                              color: ThemeColors.textPrimary(context),
                              fontSize: 18,
                              letterSpacing: 0,
                              fontWeight: FontWeight.bold)),
                      if (altBaslik.isNotEmpty)
                        Text(altBaslik,
                            maxLines: 1,
                            style: TextStyle(
                                color: altRenk ?? ThemeColors.textSecondary(context),
                                fontSize: 13,
                                letterSpacing: 0)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Sağda düğme yoksa başlık tam ortada kalsın.
              if (eylemler.isEmpty) const SizedBox(width: UstAdaDugme.boy),
              for (int i = 0; i < eylemler.length; i++) ...[if (i > 0) const SizedBox(width: 6), eylemler[i]],
            ],
          ),
        ),
      ),
    );
  }
}

/// Üst adadaki kare simge düğmesi.
class UstAdaDugme extends StatelessWidget {
  final String ipucu;
  final IconData simge;
  final Color? renk;

  /// Simgenin yerine dönen halka gösterir.
  final bool bekliyor;
  final VoidCallback? onTap;

  const UstAdaDugme(
      {super.key, required this.ipucu, required this.simge, this.renk, this.bekliyor = false, required this.onTap});

  static const double boy = 44;

  @override
  Widget build(BuildContext context) {
    final r = renk ?? ThemeColors.textPrimary(context);
    return Tooltip(
      message: ipucu,
      child: Material(
        color: ThemeColors.isDark(context) ? const Color(0xFF363636) : const Color(0xFFF0F1F3),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: SizedBox.square(
            dimension: boy,
            child: Center(
              child: bekliyor
                  ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: r))
                  : Icon(simge, size: 25, color: r),
            ),
          ),
        ),
      ),
    );
  }
}
