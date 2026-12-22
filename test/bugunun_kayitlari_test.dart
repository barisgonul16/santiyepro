import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santiyepro/models/gunluk_kayit.dart';
import 'package:santiyepro/models/proje.dart';
import 'package:santiyepro/widgets/bugunun_kayitlari.dart';

final _simdi = DateTime(2026, 12, 22, 17, 30);

Proje _proje(String id, String ad, {bool hatirlat = true}) => Proje(
    id: id, ad: ad, aciklama: '', baslangicTarihi: DateTime(2026, 1, 1), toplamGun: 100, kayitHatirlatma: hatirlat);

GunlukKayit _kayit(int gunOnce, {int kalipci = 0, int demirci = 0}) =>
    GunlukKayit(tarih: DateTime(2026, 12, 22 - gunOnce, 9), kalipci: kalipci, demirci: demirci);

void main() {
  test('durum: bugün girilen, eksik, durgun; durgunlar sona alınır, sıra korunur', () {
    final d = BugunDurumu.hesapla([
      _proje('durmus', 'ilave işler'),
      _proje('eksik', 'Gera makina'),
      _proje('girildi', 'Vatanpress'),
      _proje('yeni', 'Yeni şantiye'),
      _proje('kapali', 'Hatırlatması kapalı', hatirlat: false),
      _proje('kapaliGirildi', 'Kapalı ama girildi', hatirlat: false),
    ], {
      'durmus': [_kayit(80)],
      'eksik': [_kayit(6), _kayit(5)],
      'girildi': [_kayit(1), _kayit(0, kalipci: 6)],
      'kapali': [_kayit(2)],
      'kapaliGirildi': [_kayit(0)],
    }, _simdi);
    expect(d.map((x) => x.proje.id), ['eksik', 'girildi', 'yeni', 'kapaliGirildi', 'durmus', 'kapali']);
    expect(d.map((x) => x.girildi), [false, true, false, true, false, false]);
    expect(d.map((x) => x.gunFarki), [5, 1, null, null, 80, 2]);
  });

  test('ileri tarihli kayıt "bugün girildi" sayılmaz, son kayıt da sayılmaz', () {
    final d = BugunDurumu.hesapla([_proje('a', 'A')], {
      'a': [_kayit(-1, kalipci: 3), _kayit(4)],
    }, _simdi).single;
    expect((d.girildi, d.gunFarki), (false, 4));
  });

  test('tarih ve ekip yazısı son kayıttan gelir', () {
    (String, String) y(List<GunlukKayit> k) {
      final d = BugunDurumu.hesapla([_proje('a', 'A')], {'a': k}, _simdi).single;
      return (BugununKayitlari.tarih(d), BugununKayitlari.ekip(d));
    }

    expect(y([_kayit(1, kalipci: 2), _kayit(0, kalipci: 6, demirci: 3)]), ('bugün', '6 kalıpçı, 3 demirci'));
    expect(y([_kayit(0)]), ('bugün', ''));
    expect(y([_kayit(1, demirci: 4)]), ('dün', '4 demirci'));
    expect(y([_kayit(5, kalipci: 7), _kayit(6, kalipci: 1)]), ('17 Ara', '7 kalıpçı'));
    expect(y([_kayit(80)]), ('3 Eki', ''));
    expect(y([]), ('kayıt yok', ''));
  });

  Future<(List<String>, List<String>)> ciz(
      WidgetTester tester, List<Proje> projeler, Map<String, List<GunlukKayit>> kayitlar) async {
    final girilen = <String>[], acilan = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: BugununKayitlari(
            projeler: projeler,
            kayitlar: kayitlar,
            simdi: _simdi,
            onGir: (p) => girilen.add(p.id),
            onAc: (p) => acilan.add(p.id),
          ),
        ),
      ),
    ));
    return (girilen, acilan);
  }

  testWidgets('sayaç durgun şantiyeyi saymaz; eksik satır formu, diğerleri projeyi açar', (tester) async {
    final (girilen, acilan) = await ciz(tester, [
      _proje('v', 'Vatanpress'),
      _proje('g', 'Gera makina'),
      _proje('i', 'ilave işler'),
    ], {
      'v': [_kayit(0, kalipci: 6)],
      'g': [_kayit(5)],
      'i': [_kayit(80)],
    });
    expect(find.text('1 / 2 girildi'), findsOneWidget);
    expect(find.text('Gir'), findsNothing);
    for (final t in ['bugün', '17 Ara', '3 Eki']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.tap(find.text('Gera makina'));
    await tester.tap(find.text('ilave işler'));
    await tester.tap(find.text('Vatanpress'));
    expect(girilen, ['g']);
    expect(acilan, ['i', 'v']);
  });

  testWidgets('hepsi girilince "Hepsi girildi"; yalnızca durgun şantiye varsa sayaç yok', (tester) async {
    await ciz(tester, [_proje('v', 'Vatanpress'), _proje('i', 'ilave')], {
      'v': [_kayit(0)],
      'i': [_kayit(80)],
    });
    expect(find.text('Hepsi girildi'), findsOneWidget);
    await ciz(tester, [_proje('i', 'ilave')], {
      'i': [_kayit(80)],
    });
    expect(find.textContaining('girildi'), findsNothing);
  });
}
