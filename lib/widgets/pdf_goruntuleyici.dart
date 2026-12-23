import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/app_log.dart';
import '../theme/theme_colors.dart';

/// PDF'in sayfalarını yüksek çözünürlüklü resme çevirip alt alta gösterir;
/// iki parmakla ya da çift dokunarak yakınlaştırılır, parmakla kaydırılır.
/// (printing paketinin hazır önizlemesi yakınlaştırmaya izin vermiyordu.)
class PdfGoruntuleyici extends StatefulWidget {
  final Uint8List pdf;

  /// Yakınlaştırma; verilirse dışarıdaki düğmeler de kullanır.
  final TransformationController? kontrol;

  /// Sayfa resimleri (PNG). Testlerde sahte resim vermek için; boşsa PDF
  /// cihazda resme çevrilir.
  final Stream<Uint8List> Function(Uint8List pdf)? sayfaResimleri;

  const PdfGoruntuleyici({super.key, required this.pdf, this.kontrol, this.sayfaResimleri});

  static const double enCokBuyutme = 5;

  /// Okunaklı yakınlaştırma için çözünürlük (A4 genişliği ~1650 piksel).
  static Stream<Uint8List> cihazdaCevir(Uint8List pdf) async* {
    await for (final sayfa in Printing.raster(pdf, dpi: 200)) {
      yield await sayfa.toPng();
    }
  }

  /// Görünen alanın ortasına göre [kat] kadar yakınlaştırır/uzaklaştırır.
  static void yakinlastir(TransformationController kontrol, Size alan, double kat) {
    final simdiki = kontrol.value.getMaxScaleOnAxis();
    final hedef = (simdiki * kat).clamp(1.0, enCokBuyutme);
    if (hedef == simdiki) return;
    final orta = Offset(alan.width / 2, alan.height / 2);
    final sahne = kontrol.toScene(orta);
    kontrol.value = _matris(hedef, sahne, orta, alan.width);
  }

  /// [sahne] noktası ekranda [ekran] noktasına gelecek biçimde [olcek] kat büyütme.
  static Matrix4 _matris(double olcek, Offset sahne, Offset ekran, double genislik) {
    var x = ekran.dx - sahne.dx * olcek;
    final y = ekran.dy - sahne.dy * olcek;
    // Sayfa yanlardan boşluk bırakmasın.
    x = x.clamp(genislik - genislik * olcek, 0.0);
    return Matrix4.identity()
      ..translateByDouble(x, y > 0 ? 0 : y, 0, 1)
      ..scaleByDouble(olcek, olcek, 1, 1);
  }

  @override
  State<PdfGoruntuleyici> createState() => _PdfGoruntuleyiciState();
}

class _PdfGoruntuleyiciState extends State<PdfGoruntuleyici> {
  late final TransformationController _kontrol = widget.kontrol ?? TransformationController();
  final List<Uint8List> _sayfalar = [];
  bool _bitti = false;
  Offset _ciftDokunma = Offset.zero;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  void dispose() {
    if (widget.kontrol == null) _kontrol.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    try {
      await for (final s in (widget.sayfaResimleri ?? PdfGoruntuleyici.cihazdaCevir)(widget.pdf)) {
        if (!mounted) return;
        setState(() => _sayfalar.add(s));
      }
    } catch (e) {
      appLog('PDF önizlemesi oluşturulamadı: $e');
    }
    if (mounted) setState(() => _bitti = true);
  }

  void _ciftDokun(Size alan) {
    final olcek = _kontrol.value.getMaxScaleOnAxis();
    final sahne = _kontrol.toScene(_ciftDokunma);
    // Yakınsa sığdır (bulunulan yer korunur), değilse dokunulan yere 2,5 kat yaklaş.
    _kontrol.value = olcek > 1.05
        ? PdfGoruntuleyici._matris(1, sahne, _ciftDokunma, alan.width)
        : PdfGoruntuleyici._matris(2.5, sahne, _ciftDokunma, alan.width);
  }

  @override
  Widget build(BuildContext context) {
    if (_sayfalar.isEmpty) {
      if (!_bitti) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Önizleme gösterilemedi. Yine de paylaşabilir ya da kaydedebilirsin.',
              textAlign: TextAlign.center, style: TextStyle(color: ThemeColors.textSecondary(context))),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, kutu) {
        final alan = Size(kutu.maxWidth, kutu.maxHeight);
        return GestureDetector(
          onDoubleTapDown: (d) => _ciftDokunma = d.localPosition,
          onDoubleTap: () => _ciftDokun(alan),
          child: InteractiveViewer(
            transformationController: _kontrol,
            constrained: false,
            minScale: 1,
            maxScale: PdfGoruntuleyici.enCokBuyutme,
            boundaryMargin: EdgeInsets.zero,
            child: SizedBox(
              width: alan.width,
              child: Column(
                children: [
                  for (final (i, s) in _sayfalar.indexed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 4)],
                        ),
                        child: Image.memory(s, key: ValueKey('pdf_sayfa_$i'), gaplessPlayback: true,
                            filterQuality: FilterQuality.medium, width: alan.width - 16),
                      ),
                    ),
                  if (!_bitti)
                    const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
                  else
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        '${_sayfalar.length} sayfa · yakınlaştırmak için iki parmakla aç ya da çift dokun',
                        style: TextStyle(color: ThemeColors.textSecondary(context), fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
