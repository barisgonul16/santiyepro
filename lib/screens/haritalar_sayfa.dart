import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/json_utils.dart';
import '../services/konum_adi.dart';
import '../theme/theme_colors.dart';

class HaritalarSayfaPage extends StatefulWidget {
  final List<LocationItem> savedLocations;
  final Function(LocationItem) onAddLocation;
  final Function(int) onDeleteLocation;

  const HaritalarSayfaPage({
    super.key,
    required this.savedLocations,
    required this.onAddLocation,
    required this.onDeleteLocation,
  });

  @override
  State<HaritalarSayfaPage> createState() => _HaritalarSayfaPageState();
}

class LocationItem {
  String name;
  double latitude;
  double longitude;
  String type; // 'Ev', 'Şantiye', 'Diğer'

  LocationItem({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'type': type,
      };

  factory LocationItem.fromJson(Map<String, dynamic> json) {
    return LocationItem(
      name: jsonMetin(json['name'], 'İsimsiz Konum'),
      latitude: jsonOndalik(json['latitude']),
      longitude: jsonOndalik(json['longitude']),
      type: jsonMetin(json['type'], 'Diğer'),
    );
  }
}

String _koordinat(double d) {
  final s = d.toStringAsFixed(6);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

/// Konum paylaşılırken gönderilen metin: ad, haritada açma ve yol tarifi
/// bağlantıları, koordinat. Bağlantılar her telefonda (Google Haritalar ya da
/// tarayıcı) açılır.
String konumPaylasimMetni(LocationItem item) {
  final k = '${_koordinat(item.latitude)},${_koordinat(item.longitude)}';
  final tur = item.type == 'Diğer' ? '' : ' (${item.type})';
  return '📍 ${item.name}$tur\n'
      'Haritada aç: https://www.google.com/maps/search/?api=1&query=$k\n'
      'Yol tarifi: https://www.google.com/maps/dir/?api=1&destination=$k\n'
      'Koordinat: ${_koordinat(item.latitude)}, ${_koordinat(item.longitude)}';
}

/// Kartta adın altında yazan satır: "Karacabey · evden 38 km". İl, evle aynıysa
/// yazılmaz ([evIlce] evin "ilçe, il" metnidir).
/// Uzaklık, kayıtlı "Ev" konumundan kuş uçuşu hesaplanır. İkisi de yoksa
/// konumun türü yazılır.
String konumAciklamasi(LocationItem item, List<LocationItem> hepsi, String? ilce, {String? evIlce}) {
  final evler = hepsi.where((k) => k.type == 'Ev');
  final ev = evler.isEmpty ? null : evler.first;
  if (ilce != null && evIlce != null && item.type != 'Ev' && ilce.contains(', ')) {
    final il = ilce.split(', ').last;
    if (evIlce.split(', ').last == il) ilce = ilce.split(', ').first;
  }
  final parcalar = [
    ?ilce,
    if (ev != null && item.type != 'Ev')
      'evden ${KonumAdi.uzaklikMetni(KonumAdi.uzaklikKm(ev.latitude, ev.longitude, item.latitude, item.longitude))}',
  ];
  return parcalar.isEmpty ? item.type : parcalar.join(' · ');
}

class _HaritalarSayfaPageState extends State<HaritalarSayfaPage> {
  /// Konum → ilçe adı; geldikçe dolar.
  final Map<String, String> _ilceler = {};
  String _anahtar(LocationItem k) => '${k.latitude},${k.longitude}';

  @override
  void initState() {
    super.initState();
    _ilceleriAl();
  }

  @override
  void didUpdateWidget(HaritalarSayfaPage eski) {
    super.didUpdateWidget(eski);
    _ilceleriAl();
  }

  Future<void> _ilceleriAl() async {
    for (final k in List.of(widget.savedLocations)) {
      if (_ilceler.containsKey(_anahtar(k))) continue;
      final ad = await KonumAdi.ilce(k.latitude, k.longitude);
      if (!mounted) return;
      if (ad != null) setState(() => _ilceler[_anahtar(k)] = ad);
    }
  }

  /// Konumu telefonun paylaşma menüsüyle (WhatsApp, SMS, e-posta…) gönderir.
  /// Paylaşma açılamazsa metin panoya kopyalanır.
  Future<void> _paylas(LocationItem item) async {
    final metin = konumPaylasimMetni(item);
    try {
      await SharePlus.instance.share(ShareParams(text: metin, subject: item.name));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: metin));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Paylaşma açılamadı; konum panoya kopyalandı.')),
        );
      }
    }
  }

  void _addLocation() {
    final nameController = TextEditingController();
    final latController = TextEditingController();
    final lngController = TextEditingController();
    String selectedType = 'Diğer';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: ThemeColors.cardBackground(context),
            title: Text('Yeni Konum Ekle', style: TextStyle(color: ThemeColors.textPrimary(context))),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   TextField(
                    controller: nameController,
                    style: TextStyle(color: ThemeColors.textPrimary(context)),
                    decoration: InputDecoration(
                      labelText: 'Konum Adı',
                      labelStyle: TextStyle(color: ThemeColors.textSecondary(context)),
                    ),
                  ),
                  const SizedBox(height: 10),
                   DropdownButton<String>(
                    value: selectedType,
                    dropdownColor: ThemeColors.cardBackground(context),
                    isExpanded: true,
                    style: TextStyle(color: ThemeColors.textPrimary(context)),
                    items: ['Ev', 'Şantiye', 'Diğer']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedType = val);
                      }
                    },
                   ),
                  const SizedBox(height: 10),
                   Row(
                     children: [
                       Expanded(
                         child: TextField(
                          controller: latController,
                          keyboardType: TextInputType.text,
                          style: TextStyle(color: ThemeColors.textPrimary(context)),
                          decoration: InputDecoration(
                            labelText: 'Enlem (Lat)',
                            labelStyle: TextStyle(color: ThemeColors.textSecondary(context)),
                            hintText: '40.123',
                            hintStyle: TextStyle(color: ThemeColors.textTertiary(context)),
                          ),
                          onChanged: (value) {
                            // Google Maps koordinat formatını (Enlem, Boylam) akıllıca ayrıştır
                            // Virgül-boşluk (, ) veya çift boşluk ayrıştırıcıdır.
                            // Tek virgül decimal (ondalık) işareti olabilir (Örn: 40,123).
                            
                            List<String> parts = [];
                            if (value.contains(', ')) {
                              parts = value.split(', ');
                            } else if (value.contains('  ')) {
                              parts = value.split(RegExp(r' +'));
                            }
                            
                            if (parts.length >= 2) {
                              final latPart = parts[0].trim();
                              final lngPart = parts[1].trim();
                              
                              // Sayı formatına çevir (virgülü noktaya çevirerek kontrol et)
                              final latDouble = double.tryParse(latPart.replaceAll(',', '.'));
                              final lngDouble = double.tryParse(lngPart.replaceAll(',', '.'));
                              
                              if (latDouble != null && lngDouble != null) {
                                setDialogState(() {
                                  // Kullanıcının girdiği orijinal (virgüllü) hali de koruyabiliriz 
                                  // veya standart nokta formatına çekebiliriz.
                                  latController.text = latPart;
                                  lngController.text = lngPart;
                                });
                              }
                            }
                          },
                        ),
                       ),
                       const SizedBox(width: 15),
                       Expanded(
                         child: TextField(
                          controller: lngController,
                          keyboardType: TextInputType.text,
                          style: TextStyle(color: ThemeColors.textPrimary(context)),
                          decoration: InputDecoration(
                            labelText: 'Boylam (Lng)',
                            labelStyle: TextStyle(color: ThemeColors.textSecondary(context)),
                             hintText: '29.456',
                            hintStyle: TextStyle(color: ThemeColors.textTertiary(context)),
                          ),
                        ),
                       ),
                     ],
                   ),
                  const SizedBox(height: 10),
                  Text(
                    'İpucu: Google Maps\'te bir yere sağ tıklayıp koordinatları kopyalayabilirsiniz.',
                    style: TextStyle(color: ThemeColors.textTertiary(context), fontSize: 12),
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
                   final name = nameController.text.trim();
                   final latStr = latController.text.trim().replaceAll(',', '.');
                   final lngStr = lngController.text.trim().replaceAll(',', '.');
                   
                   final lat = double.tryParse(latStr);
                   final lng = double.tryParse(lngStr);

                   if (name.isNotEmpty && lat != null && lng != null) {
                      widget.onAddLocation(LocationItem(
                           name: name,
                           latitude: lat,
                           longitude: lng,
                           type: selectedType,
                         ));
                      Navigator.pop(context);
                   } else {
                     ScaffoldMessenger.of(context).showSnackBar(
                       const SnackBar(content: Text('Lütfen geçerli değerler giriniz')),
                     );
                   }
                },
                child: const Text('Kaydet'),
              ),
            ],
          );
        }
      ),
    );
  }

  /// Paylaş düğmesinin yanında yanlışlıkla silinmesin diye sorulur.
  Future<void> _deleteLocation(int index) async {
    final item = widget.savedLocations[index];
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konum silinsin mi?'),
        content: Text('"${item.name}" konumu listeden silinir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (onay == true && mounted) widget.onDeleteLocation(index);
  }

  Future<void> _openNavigation(LocationItem item) async {
    final urlString = 'https://www.google.com/maps/dir/?api=1&destination=${item.latitude},${item.longitude}';
    final uri = Uri.parse(urlString);

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Harita açılamadı.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final evler = widget.savedLocations.where((k) => k.type == 'Ev');
    final evIlce = evler.isEmpty ? null : _ilceler[_anahtar(evler.first)];
    return Container(
      padding: const EdgeInsets.all(14),
       color: ThemeColors.background(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sayfa adı üst çubukta yazıyor; burada yalnızca ekleme düğmesi var.
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 500 ? double.infinity : null,
            child: ElevatedButton.icon(
              onPressed: _addLocation,
              icon: const Icon(Icons.add_location_alt),
              label: const Text('Konum Ekle'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: widget.savedLocations.isEmpty
                ? Center(
                    child: Text(
                      'Henüz kayıtlı bir konum yok.',
                      style: TextStyle(color: ThemeColors.textTertiary(context), fontSize: 18),
                    ),
                  )
                : ListView.builder(
                    itemCount: widget.savedLocations.length,
                    itemBuilder: (context, index) {
                      final item = widget.savedLocations[index];
                      IconData icon;
                      Color color;
                      
                      switch (item.type) {
                        case 'Ev':
                          icon = Icons.home;
                          color = Colors.orangeAccent;
                          break;
                        case 'Şantiye':
                          icon = Icons.construction;
                          color = Colors.yellowAccent;
                          break;
                        default:
                          icon = Icons.place;
                          color = Colors.blueAccent;
                      }

                      return Card(
                         color: ThemeColors.cardBackground(context),
                         margin: const EdgeInsets.only(bottom: 12),
                         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                         child: ListTile(
                           onTap: () => _openNavigation(item), // Make whole card tappable
                           leading: Container(
                             padding: const EdgeInsets.all(10),
                             decoration: BoxDecoration(
                               color: color.withValues(alpha: 0.2),
                               shape: BoxShape.circle,
                             ),
                             child: Icon(icon, color: color),
                           ),
                           title: Text(
                             item.name,
                             style: TextStyle(color: ThemeColors.textPrimary(context), fontWeight: FontWeight.bold),
                           ),
                           subtitle: Text(
                             konumAciklamasi(item, widget.savedLocations, _ilceler[_anahtar(item)], evIlce: evIlce),
                             style: TextStyle(color: ThemeColors.textSecondary(context), fontSize: 14),
                           ),
                           trailing: Row(
                             mainAxisSize: MainAxisSize.min,
                             children: [
                               IconButton(
                                 tooltip: 'Konumu paylaş',
                                 icon: const Icon(Icons.share, color: Colors.tealAccent),
                                 onPressed: () => _paylas(item),
                               ),
                               IconButton(
                                 tooltip: 'Sil',
                                 icon: const Icon(Icons.delete, color: Colors.redAccent),
                                 onPressed: () => _deleteLocation(index),
                               ),
                             ],
                           ),
                         ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
