import 'package:flutter/material.dart';
import '../models/hatirlatici.dart';
import '../models/proje.dart';
import '../models/gorev.dart';
import '../models/not.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/claude_gelen_kutusu.dart';
import '../models/gunluk_kayit.dart';
import 'proje_detay_sayfa.dart';
import 'kayit_arama_sayfa.dart';
import 'sesli_kayit_sayfa.dart';
import 'sesli_gorusme_sayfa.dart';
import 'dart:io' show Platform;
import 'package:intl/intl.dart';
import '../theme/theme_colors.dart';
import '../widgets/aylik_ozet_karti.dart';
import '../widgets/bugunun_kayitlari.dart';
import '../widgets/ust_ada.dart';

class AnaSayfaPage extends StatefulWidget {
  final List<Hatirlatici> hatirlaticilar;
  final List<Proje> projeler;
  final List<Gorev> gorevler;
  final List<Not> notlar;
  final Function(Hatirlatici) onHatirlaticiEkle;
  final Function(int) onHatirlaticiSil;
  final Function(int) onHatirlaticiTamamla;
  final Function(int, Hatirlatici) onHatirlaticiDuzenle;
  final Function(int) onPageChange;
  /// Buluttan eşitleyip verileri yeniden yükler.
  final Future<void> Function()? onRefresh;
  final Map<String, List<GunlukKayit>> projeGunlukKayitlari;
  final List<String> ekipler;
  final Function(String, GunlukKayit) onGunlukKayitEkle;
  final Function(String, int, GunlukKayit) onGunlukKayitGuncelle;

  const AnaSayfaPage({
    super.key,
    required this.hatirlaticilar,
    required this.projeler,
    required this.gorevler,
    required this.notlar,
    required this.onHatirlaticiEkle,
    required this.onHatirlaticiSil,
    required this.onHatirlaticiTamamla,
    required this.onHatirlaticiDuzenle,
    required this.onPageChange,
    this.onRefresh,
    required this.projeGunlukKayitlari,
    required this.ekipler,
    required this.onGunlukKayitEkle,
    required this.onGunlukKayitGuncelle,
  });

  @override
  State<AnaSayfaPage> createState() => _AnaSayfaPageState();
}

class _AnaSayfaPageState extends State<AnaSayfaPage> with WidgetsBindingObserver {
  bool _showCompleted = false;

  /// Claude'un önerdiği, onay bekleyen kayıtlar (claude.ai bağlayıcısı).
  final _gelenKutusu = ClaudeGelenKutusu();
  /// Ham belgeler; şantiyelerle eşleştirme her kullanımda güncel şantiye
  /// listesiyle yapılır (açılışta liste henüz yüklenmemiş olabilir).
  Map<String, Map<String, dynamic>> _hamOneriler = const {};
  (List<ClaudeOnerisi>, List<String>) _ayrilmis() =>
      ClaudeGelenKutusu.ayir(_hamOneriler, widget.projeler, DateTime.now());
  List<ClaudeOnerisi> get _claudeOnerileri => _ayrilmis().$1;
  bool _gelenKutusuIsleniyor = false;

  /// "Uygulama açılınca sesli görüşmeyi başlat" ayarı: uygulama her açılışta
  /// bir kez, şantiyeler yüklenince görüşmeyi açar ("Hey Google, ŞantiyePro'yu
  /// aç" ile eller serbest başlangıç).
  static bool _acilisGorusmesiDenendi = false;
  bool _acilisGorusmesiBekliyor = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Her eşitlemeden sonra (açılış, yenileme) gelen kutusuna bakılır.
    StorageService.sonEsitleme.addListener(_gelenKutusunuDenetle);
    _gelenKutusunuDenetle();
    if (!_acilisGorusmesiDenendi && Platform.isAndroid) {
      _acilisGorusmesiDenendi = true;
      SesliGorusmeSayfa.acilistaBaslasinMi().then((acik) {
        if (acik && mounted) setState(() => _acilisGorusmesiBekliyor = true);
      });
    }
  }

  @override
  void dispose() {
    StorageService.sonEsitleme.removeListener(_gelenKutusunuDenetle);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulama açık dururken Claude'a kayıt söylenmiş olabilir.
    if (state == AppLifecycleState.resumed) _gelenKutusunuDenetle();
  }

  Future<void> _gelenKutusunuDenetle() async {
    if (_gelenKutusuIsleniyor) return;
    final ham = await _gelenKutusu.bekleyenler();
    if (!mounted || _gelenKutusuIsleniyor) return;
    setState(() => _hamOneriler = ham);
  }

  /// Claude'un önerilerini sesle kaydın onay ekranında açar. Kaydedilince
  /// öneriler gelen kutusundan silinir; vazgeçilirse bekler.
  Future<void> _claudeOnerileriniAc() async {
    final (oneriler, okunamayan) = _ayrilmis();
    if (oneriler.isEmpty) return;
    setState(() => _gelenKutusuIsleniyor = true);
    try {
      // Taslaklar onay ekranında değiştirilebilir; vazgeçilirse buluttaki hali
      // yeniden okunur.
      final taslaklar = [for (final o in oneriler) ...o.taslaklar];
      final ilgili = {for (final t in taslaklar) t.projeId};
      final projeler = widget.projeler.where((p) => p.durum != 'Tamamlandı' || ilgili.contains(p.id)).toList();
      final aciklamalar = [for (final o in oneriler) if (o.aciklama.isNotEmpty) '"${o.aciklama}"'];
      final ozet = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => SesliKayitSayfa(
            projeler: projeler,
            projeGunlukKayitlari: widget.projeGunlukKayitlari,
            onKayitEkle: (id, kayit) => widget.onGunlukKayitEkle(id, kayit),
            onKayitGuncelle: (id, i, kayit) => widget.onGunlukKayitGuncelle(id, i, kayit),
            baslangicTaslaklari: taslaklar,
            onayBasligi: "Claude'dan gelen kayıtlar",
            onayAciklamasi: "Claude'a söylediklerinden hazırlandı${aciklamalar.isEmpty ? '' : ': ${aciklamalar.join(', ')}'}. "
                'Kontrol et, gerekirse düzelt. Kaydetmezsen eklenmez.',
            geriKapatir: true,
          ),
        ),
      );
      if (!mounted) return;
      if (ozet != null) {
        await _gelenKutusu.sil([for (final o in oneriler) o.id, ...okunamayan], uygulandi: true);
        if (!mounted) return;
        setState(() {
          _ozetSurumu++;
          _hamOneriler = const {};
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kaydedildi: $ozet'), backgroundColor: Colors.green.shade700),
        );
      }
    } finally {
      if (mounted) setState(() => _gelenKutusuIsleniyor = false);
    }
    await _gelenKutusunuDenetle();
  }

  Future<void> _claudeOnerileriniSil() async {
    final sayi = _claudeOnerileri.fold<int>(0, (t, o) => t + o.taslaklar.length);
    final evet = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Claude'un kayıtları silinsin mi?"),
        content: Text('$sayi kayıt eklenmeden silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (evet != true || !mounted) return;
    setState(() => _gelenKutusuIsleniyor = true);
    await _gelenKutusu.sil(_hamOneriler.keys);
    if (!mounted) return;
    setState(() {
      _gelenKutusuIsleniyor = false;
      _hamOneriler = const {};
    });
    await _gelenKutusunuDenetle();
  }

  Widget _buildClaudeKarti() {
    final taslaklar = [for (final o in _claudeOnerileri) ...o.taslaklar];
    final adlar = <String, String>{for (final p in widget.projeler) p.id: p.ad};
    final satirlar = [
      for (final t in taslaklar)
        '${adlar[t.projeId] ?? (t.soylenenAd.isEmpty ? 'Şantiye seçilmedi' : t.soylenenAd)} · '
            '${t.tarih.day.toString().padLeft(2, '0')}.${t.tarih.month.toString().padLeft(2, '0')}',
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.deepPurple.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.deepPurple.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Claude'dan ${taslaklar.length} kayıt onay bekliyor",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ThemeColors.textPrimary(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(satirlar.join('\n'), style: TextStyle(color: ThemeColors.textSecondary(context), fontSize: 13, height: 1.4)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _gelenKutusuIsleniyor ? null : _claudeOnerileriniAc,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('İncele ve kaydet'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _gelenKutusuIsleniyor ? null : _claudeOnerileriniSil,
                child: const Text('Sil'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Aylık özet kartının anahtarı. Artırılınca kart yeniden kurulur ve
  /// hakedişleri diskten yeniden okur (proje sayfasından dönüş, yenileme).
  int _ozetSurumu = 0;

  String _formatTarih(DateTime tarih) {
    final aylar = [
      'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
      'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
    ];
    final gunler = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
    return '${tarih.day} ${aylar[tarih.month - 1]} ${tarih.year} ${gunler[tarih.weekday - 1]}';
  }

  /// Sayfa başındaki kısa tarih: "22 Aralık Salı" (yıl olmadan tek satıra sığar).
  String _baslikTarihi(DateTime t) => _formatTarih(t).replaceFirst(' ${t.year}', '');

  String _formatSaat(TimeOfDay saat) {
    return '${saat.hour.toString().padLeft(2, '0')}:${saat.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final aktifHatirlaticilar = widget.hatirlaticilar
        .where((h) => !h.tamamlandi)
        .toList()
      ..sort((a, b) {
        int cmp = a.tarih.compareTo(b.tarih);
        if (cmp != 0) return cmp;
        return (a.saat.hour * 60 + a.saat.minute).compareTo(b.saat.hour * 60 + b.saat.minute);
      });

    final tamamlananHatirlaticilar = widget.hatirlaticilar
        .where((h) => h.tamamlandi)
        .toList()
      ..sort((a, b) {
        int cmp = b.tarih.compareTo(a.tarih);
        if (cmp != 0) return cmp;
        return (b.saat.hour * 60 + b.saat.minute).compareTo(a.saat.hour * 60 + a.saat.minute);
      });

    // Sıradaki hatırlatıcı (Gelecekteki en yakın)
    final simdi = DateTime.now();
    Hatirlatici? sonrakiHatirlatici;
    if (aktifHatirlaticilar.isNotEmpty) {
      try {
        sonrakiHatirlatici = aktifHatirlaticilar.firstWhere(
          (h) => h.tarih.isAfter(simdi.subtract(const Duration(minutes: 1))),
          orElse: () => aktifHatirlaticilar.first, 
        );
      } catch (_) {}
    }

    final aktifProjeler = widget.projeler.where((p) => p.durum != 'Tamamlandı').toList();
    if (_acilisGorusmesiBekliyor && aktifProjeler.isNotEmpty) {
      _acilisGorusmesiBekliyor = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _gorusmeAc(aktifProjeler);
      });
    }
    final telefon = UstAda.kullanilir(context);
    final sayfa = LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 800;

        return RefreshIndicator(
          onRefresh: _yenile,
          color: Colors.orange,
          backgroundColor: ThemeColors.cardBackground(context),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Alttaki pay, arkasından kaydığı yüzen menünün yüksekliğidir.
            padding: EdgeInsets.fromLTRB(isMobile ? 16 : 30, telefon ? 8 : (isMobile ? 16 : 30), isMobile ? 16 : 30, isMobile ? 16 : 30) +
                EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          child: Center(
          child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Başlık: tarih ve bulut durumu (telefonda üst adada)
              if (!telefon) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _baslikTarihi(DateTime.now()),
                      style: TextStyle(
                        fontSize: isMobile ? 22 : 26,
                        letterSpacing: -0.2,
                        fontWeight: FontWeight.bold,
                        color: ThemeColors.textPrimary(context),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kayıtlarda ara',
                    icon: Icon(Icons.search, color: ThemeColors.icon(context)),
                    onPressed: _aramayiAc,
                  ),
                  _buildBulutGostergesi(),
                ],
              ),
              const SizedBox(height: 14),
              ],

              // Claude'un önerdiği, onay bekleyen kayıtlar
              if (_claudeOnerileri.isNotEmpty) ...[
                _buildClaudeKarti(),
                const SizedBox(height: 12),
              ],

              // Hangi şantiyenin bugünkü kaydı eksik?
              if (aktifProjeler.isEmpty)
                _bosKutu('Devam eden şantiye yok')
              else
                BugununKayitlari(
                  projeler: aktifProjeler,
                  kayitlar: widget.projeGunlukKayitlari,
                  onGir: (p) => _projeyiAc(p, sekme: 1),
                  onAc: _projeyiAc,
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => widget.onPageChange(1),
                  style: TextButton.styleFrom(foregroundColor: ThemeColors.vurgu(context)),
                  child: Text('Tüm projeler (${widget.projeler.length})'),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: aktifProjeler.isEmpty ? null : () => _sesleKayitSec(aktifProjeler),
                  icon: const Icon(Icons.mic, size: 24),
                  label: const Text('Sesle kayıt gir', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.black,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Tüm şantiyelerin aylık özeti
              if (widget.projeler.isNotEmpty) ...[
                AylikOzetKarti(
                  key: ValueKey(_ozetSurumu),
                  projeler: widget.projeler,
                  projeGunlukKayitlari: widget.projeGunlukKayitlari,
                ),
                const SizedBox(height: 26),
              ],

              // Sıradaki Hatırlatıcı Kartı (Varsa)
              if (sonrakiHatirlatici != null) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.orange.shade900, Colors.orange.shade700],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.notifications_active, color: Colors.white, size: 30),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sıradaki Hatırlatıcı',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              sonrakiHatirlatici.baslik,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              "${_formatTarih(sonrakiHatirlatici.tarih)}, ${_formatSaat(sonrakiHatirlatici.saat)}",
                              style: TextStyle(color: Colors.white, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 15),
              ],

              // Hatırlatıcılar Başlığı ve Ekle Butonu
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Hatırlatıcılar',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ThemeColors.textPrimary(context),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _hatirlaticiEkleDialog,
                    icon: Icon(Icons.add, size: 18),
                    label: const Text('Ekle'),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Colors.orange.withValues(alpha: 0.18),
                      foregroundColor: ThemeColors.vurgu(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Aktif Hatırlatıcılar Listesi
              if (aktifHatirlaticilar.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: ThemeColors.anaKart(context),
                    child: Text(
                      'Yaklaşan hatırlatıcı yok',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ThemeColors.textTertiary(context), fontSize: 16),
                    ),
                  )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero, // yüzen menünün payı listeye eklenmesin
                  itemCount: aktifHatirlaticilar.length,
                  itemBuilder: (context, index) {
                    final hatirlatici = aktifHatirlaticilar[index];
                    // Gerçek listedeki indexi bul
                    final realIndex = widget.hatirlaticilar.indexOf(hatirlatici);
                    
                    return Dismissible(
                      key: Key(hatirlatici.id),
                      background: Container(

                        padding: const EdgeInsets.only(left: 20),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            Icon(Icons.check, color: Colors.white),
                            SizedBox(width: 10),
                            Text("Tamamla", style: TextStyle(color: ThemeColors.textPrimary(context), fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
              secondaryBackground: Container(
                padding: const EdgeInsets.only(right: 20),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text("Sil", style: TextStyle(color: ThemeColors.textPrimary(context), fontWeight: FontWeight.bold)),
                            SizedBox(width: 10),
                            Icon(Icons.delete, color: ThemeColors.textPrimary(context)),
                          ],
                        ),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          // Tamamla
                          widget.onHatirlaticiTamamla(realIndex);
                          return false; // Listeden oto silinmemesi için (state update ile yenilenecek)
                        } else {
                          // Sil
                          return await showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              backgroundColor: ThemeColors.cardBackground(context),
                              title: Text('Silmek istediğinize emin misiniz?', style: TextStyle(color: ThemeColors.textPrimary(context))),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                  child: const Text('Sil'),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                      onDismissed: (direction) {
                        if (direction == DismissDirection.endToStart) {
                           widget.onHatirlaticiSil(realIndex);
                        }
                      },
                      child: _buildHatirlaticiKart(hatirlatici, realIndex),
                    );
                  },
                ),

              const SizedBox(height: 10),

              // Tamamlananlar Bölümü (Accordion / ExpansionTile)
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text(
                    "Tamamlanan Hatırlatıcılar (${tamamlananHatirlaticilar.length})",
                    style: TextStyle(color: ThemeColors.textSecondary(context), fontWeight: FontWeight.bold),
                  ),
                  leading: Icon(Icons.check_circle_outline, color: ThemeColors.textTertiary(context)),
                  collapsedIconColor: ThemeColors.textTertiary(context),
                  iconColor: Colors.orange,
                  initiallyExpanded: _showCompleted,
                  onExpansionChanged: (val) => setState(() => _showCompleted = val),
                  children: tamamlananHatirlaticilar.map((hatirlatici) {
                     final realIndex = widget.hatirlaticilar.indexOf(hatirlatici);
                     return ListTile(
                       title: Text(
                         hatirlatici.baslik,
                         style: TextStyle(
                           color: ThemeColors.textTertiary(context),
                           decoration: TextDecoration.lineThrough,
                         ),
                       ),
                       subtitle: Text(
                         "${_formatTarih(hatirlatici.tarih)}, ${_formatSaat(hatirlatici.saat)}",
                         style: TextStyle(color: ThemeColors.textTertiary(context).withValues(alpha: 0.7)),
                       ),
                       trailing: IconButton(
                         icon: Icon(Icons.refresh, color: Colors.green),
                         onPressed: () => widget.onHatirlaticiTamamla(realIndex), // Geri al
                       ),
                     );
                  }).toList(),
                ),
              ),
              
              const SizedBox(height: 20),
            ],
          ),
          ),
          ),
          ),
        );
      },
    );
    if (!telefon) return sayfa;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: StorageService.sonEsitleme,
      builder: (context, son, sayfa) {
        final (ikon, renk, metin, ipucu) = _bulutDurumu(son);
        return UstAda(
          baslik: 'Ana Sayfa',
          // Eşitlemede sorun varsa tarihin yerine o yazar.
          altBaslik: _yenileniyor ? 'Eşitleniyor' : (metin.isEmpty ? _baslikTarihi(DateTime.now()) : metin),
          altRenk: metin.isEmpty || _yenileniyor ? null : renk,
          eylemler: [
            UstAdaDugme(ipucu: 'Kayıtlarda ara', simge: Icons.search, onTap: _aramayiAc),
            UstAdaDugme(
                ipucu: ipucu, simge: ikon, renk: renk, bekliyor: _yenileniyor, onTap: _yenileniyor ? null : _yenile),
          ],
        ).ile(context, sayfa!);
      },
      child: sayfa,
    );
  }

  // --- Bulut göstergesi ve kayıt girişleri ---

  bool _yenileniyor = false;

  /// Buluttan eşitleyip ekranı yeniler (bulut düğmesi ve aşağı çekme).
  Future<void> _yenile() async {
    if (_yenileniyor) return;
    setState(() => _yenileniyor = true);
    try {
      await widget.onRefresh?.call();
    } finally {
      if (mounted) setState(() => _yenileniyor = false);
    }
  }

  /// Bulut durumunun simgesi, rengi, yazısı (yolundaysa boş) ve ipucu.
  (IconData, Color, String, String) _bulutDurumu(DateTime? son) {
    final ipucu = son == null
        ? 'Bulutla eşitlemek için dokun.'
        : 'Bulutla son eşitleme ${DateFormat('HH:mm').format(son)}. Dokunarak yenile.';
    if (StorageService.bulutKapali) {
      return (Icons.cloud_off, ThemeColors.textTertiary(context), 'Bulut kapalı', ipucu);
    }
    if (son == null) return (Icons.cloud_off, ThemeColors.uyari(context), 'Eşitlenmedi', ipucu);
    if (StorageService.sonEsitlemeEksik || StorageService.degradedCollections.isNotEmpty) {
      return (Icons.cloud_sync, ThemeColors.uyari(context), 'Eksik ${DateFormat('HH:mm').format(son)}', ipucu);
    }
    // Her şey yolunda: simge yeter, saati ipucunda.
    return (Icons.cloud_done, ThemeColors.iyi(context), '', ipucu);
  }

  Widget _buildBulutGostergesi() {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: StorageService.sonEsitleme,
      builder: (context, son, _) {
        final (ikon, renk, metin, ipucu) = _bulutDurumu(son);
        return Tooltip(
          message: ipucu,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _yenileniyor ? null : _yenile,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: metin.isEmpty && !_yenileniyor
                  ? null
                  : BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: renk.withValues(alpha: 0.5)),
                    ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_yenileniyor)
                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: renk))
                  else
                    Icon(ikon, size: metin.isEmpty ? 24 : 18, color: renk),
                  if (_yenileniyor || metin.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Text(_yenileniyor ? 'Eşitleniyor' : metin, style: TextStyle(color: renk, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Günü anlatıp yapay zekâya kayıtlara çevirtme. Kayıtlar onaydan sonra yazılır.
  Future<void> _sesliKayitAc(List<Proje> aktifProjeler) async {
    final ozet = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => SesliKayitSayfa(
          projeler: aktifProjeler,
          projeGunlukKayitlari: widget.projeGunlukKayitlari,
          onKayitEkle: (id, kayit) => widget.onGunlukKayitEkle(id, kayit),
          onKayitGuncelle: (id, i, kayit) => widget.onGunlukKayitGuncelle(id, i, kayit),
        ),
      ),
    );
    if (!mounted || ozet == null) return;
    setState(() => _ozetSurumu++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Kaydedildi: $ozet'), backgroundColor: Colors.green.shade700),
    );
  }

  /// Eller serbest kayıt görüşmesi.
  Future<void> _gorusmeAc(List<Proje> aktifProjeler) async {
    final ozet = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => SesliGorusmeSayfa(
          projeler: aktifProjeler,
          projeGunlukKayitlari: widget.projeGunlukKayitlari,
          onKayitEkle: (id, kayit) => widget.onGunlukKayitEkle(id, kayit),
          onKayitGuncelle: (id, i, kayit) => widget.onGunlukKayitGuncelle(id, i, kayit),
        ),
      ),
    );
    if (!mounted || ozet == null) return;
    setState(() => _ozetSurumu++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Kaydedildi: $ozet'), backgroundColor: Colors.green.shade700),
    );
  }

  /// Tüm şantiyelerin kayıtlarında arama; sonuca dokununca o günün kaydı açılır.
  void _aramayiAc() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KayitAramaSayfa(
          projeler: widget.projeler,
          projeGunlukKayitlari: widget.projeGunlukKayitlari,
          onSec: (proje, tarih) => _projeyiAc(proje, sekme: 1, tarih: tarih),
        ),
      ),
    );
  }

  Future<void> _projeyiAc(Proje proje, {int sekme = 0, DateTime? tarih}) async {
    final kayitlar = widget.projeGunlukKayitlari[proje.id] ?? <GunlukKayit>[];
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProjeDetaySayfa(
          proje: proje,
          gunlukKayitlar: kayitlar,
          onKayitEkle: (kayit) => widget.onGunlukKayitEkle(proje.id, kayit),
          onKayitGuncelle: (i, kayit) => widget.onGunlukKayitGuncelle(proje.id, i, kayit),
          projeGunlukKayitlari: widget.projeGunlukKayitlari,
          ekipler: widget.ekipler,
          baslangicSekmesi: sekme,
          acilisTarihi: tarih,
        ),
      ),
    );
    // Proje sayfasında hakediş girilmiş olabilir; özet yeniden okunur.
    if (mounted) setState(() => _ozetSurumu++);
  }

  /// Sesle girişin iki yolu: bir kerede anlatmak ya da soru-cevap.
  void _sesleKayitSec(List<Proje> aktifProjeler) {
    Widget secenek(BuildContext ctx, IconData simge, String ad, String aciklama, VoidCallback ac) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          leading: CircleAvatar(
              radius: 24, backgroundColor: Colors.orange, child: Icon(simge, color: Colors.black, size: 26)),
          title: Text(ad,
              style: TextStyle(color: ThemeColors.textPrimary(ctx), fontSize: 16, fontWeight: FontWeight.bold)),
          subtitle: Text(aciklama, style: TextStyle(color: ThemeColors.textSecondary(ctx), fontSize: 14)),
          onTap: () {
            Navigator.pop(ctx);
            ac();
          },
        );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThemeColors.cardBackground(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text('Sesle kayıt',
                  style: TextStyle(color: ThemeColors.textPrimary(ctx), fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            secenek(ctx, Icons.mic, 'Bir kerede anlat', 'Günü anlat, kayıtlar hazırlansın',
                () => _sesliKayitAc(aktifProjeler)),
            secenek(ctx, Icons.record_voice_over, 'Soru-cevap (eller serbest)', 'Uygulama sorar, sen sesle cevaplarsın',
                () => _gorusmeAc(aktifProjeler)),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _bosKutu(String metin) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: ThemeColors.anaKart(context),
      child: Text(metin, textAlign: TextAlign.center, style: TextStyle(color: ThemeColors.textTertiary(context), fontSize: 15)),
    );
  }


  Widget _buildHatirlaticiKart(Hatirlatici hatirlatici, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: ThemeColors.anaKart(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.notifications_outlined, color: Colors.orange),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hatirlatici.baslik,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: ThemeColors.textPrimary(context),
                            ),
                          ),
                        ),
                        if (hatirlatici.id.startsWith('cal_'))
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.blue.withValues(alpha: 0.5)),
                            ),
                            child: const Text(
                              'Takvim',
                              style: TextStyle(color: Colors.blue, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 5),
                    Text(
                      _formatTarih(hatirlatici.tarih),
                      style: TextStyle(color: ThemeColors.textSecondary(context), fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatSaat(hatirlatici.saat),
                      style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: ThemeColors.textTertiary(context)),
                color: ThemeColors.cardBackground(context),
                onSelected: (value) {
                  if (value == 'duzenle') {
                    _hatirlaticiDuzenleDialog(index, hatirlatici);
                  } else if (value == 'sil') {
                    widget.onHatirlaticiSil(index);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'duzenle',
                    child: Row(children: [Icon(Icons.edit, color: Colors.orange, size: 18), SizedBox(width: 10), Text('Düzenle', style: TextStyle(color: ThemeColors.textPrimary(context)))]),
                  ),
                  PopupMenuItem(
                    value: 'sil',
                    child: Row(children: [Icon(Icons.delete, color: Colors.red, size: 18), SizedBox(width: 10), Text('Sil', style: TextStyle(color: ThemeColors.textPrimary(context)))]),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 15),
          Divider(color: ThemeColors.border(context)),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => widget.onHatirlaticiTamamla(index),
                icon: Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Tamamla'),
                style: TextButton.styleFrom(foregroundColor: Colors.green),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _hatirlaticiEkleDialog() {
    final mesajController = TextEditingController();
    DateTime? secilenTarih;
    TimeOfDay? secilenSaat;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: ThemeColors.cardBackground(context),
          title: Text('Yeni Hatırlatıcı', style: TextStyle(color: ThemeColors.textPrimary(context))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: mesajController,
                  style: TextStyle(color: ThemeColors.textPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Hatırlatıcı Mesajı',
                    labelStyle: TextStyle(color: ThemeColors.textSecondary(context)),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: ThemeColors.textTertiary(context))),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.orange)),
                  ),
                ),
                const SizedBox(height: 15),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2030),
                      builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                    );
                    if (picked != null) setState(() => secilenTarih = picked);
                  },
                  icon: Icon(Icons.calendar_today),
                  label: Text(
                    secilenTarih == null
                        ? 'Tarih Seç'
                        : '${secilenTarih!.day}/${secilenTarih!.month}/${secilenTarih!.year}',
                  ),
                  style: OutlinedButton.styleFrom(foregroundColor: ThemeColors.textPrimary(context)),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.now(),
                      builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                    );
                    if (picked != null) setState(() => secilenSaat = picked);
                  },
                  icon: Icon(Icons.access_time),
                  label: Text(
                    secilenSaat == null
                        ? 'Saat Seç'
                        : '${secilenSaat!.hour.toString().padLeft(2, '0')}:${secilenSaat!.minute.toString().padLeft(2, '0')}',
                  ),
                  style: OutlinedButton.styleFrom(foregroundColor: ThemeColors.textPrimary(context)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (mesajController.text.isNotEmpty && secilenTarih != null && secilenSaat != null) {
                  final hatirlatici = Hatirlatici(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      baslik: mesajController.text,
                      aciklama: '',
                      tarih: secilenTarih!,
                      saat: secilenSaat!,
                    );
                  
                  widget.onHatirlaticiEkle(hatirlatici);
                  
                  // Bildirimi Zamanla
                  await NotificationService().scheduleNotification(
                    int.parse(hatirlatici.id) % 2147483647, // ID'yi int'e çevir
                    'Hatırlatıcı: ${hatirlatici.baslik}',
                    'Zamanı geldi!',
                    DateTime(
                      secilenTarih!.year,
                      secilenTarih!.month,
                      secilenTarih!.day,
                      secilenSaat!.hour,
                      secilenSaat!.minute,
                    ),
                  );

                  if (context.mounted) Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  void _hatirlaticiDuzenleDialog(int index, Hatirlatici hatirlatici) {
    final mesajController = TextEditingController(text: hatirlatici.baslik);
    DateTime? secilenTarih = hatirlatici.tarih;
    TimeOfDay? secilenSaat = hatirlatici.saat;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: ThemeColors.cardBackground(context),
          title: Text('Hatırlatıcıyı Düzenle', style: TextStyle(color: ThemeColors.textPrimary(context))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: mesajController,
                  style: TextStyle(color: ThemeColors.textPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Hatırlatıcı Mesajı',
                    labelStyle: TextStyle(color: ThemeColors.textSecondary(context)),
                  ),
                ),
                const SizedBox(height: 15),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: secilenTarih,
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2030),
                      builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                    );
                    if (picked != null) setState(() => secilenTarih = picked);
                  },
                  icon: Icon(Icons.calendar_today),
                  label: Text('${secilenTarih!.day}/${secilenTarih!.month}/${secilenTarih!.year}'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: secilenSaat!,
                      builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                    );
                    if (picked != null) setState(() => secilenSaat = picked);
                  },
                  icon: Icon(Icons.access_time),
                  label: Text('${secilenSaat!.hour.toString().padLeft(2, '0')}:${secilenSaat!.minute.toString().padLeft(2, '0')}'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (mesajController.text.isNotEmpty) {
                  widget.onHatirlaticiDuzenle(
                    index,
                    Hatirlatici(
                      id: hatirlatici.id,
                      baslik: mesajController.text,
                      aciklama: hatirlatici.aciklama,
                      tarih: secilenTarih!,
                      saat: secilenSaat!,
                      tamamlandi: hatirlatici.tamamlandi,
                    ),
                  );
                  Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Güncelle'),
            ),
          ],
        ),
      ),
    );
  }
}
