import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('Adım Adım Çanakkale haritası açılır ve sembol detayı görüntülenir',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const AdimAdimCanakkaleApp(enableNetworkTiles: false),
    );
    await tester.pumpAndSettle();

    // Başlık ve örnek harita sembolleri ekranda olmalı
    expect(find.text('Adım Adım Çanakkale'), findsOneWidget);
    expect(find.text('Truva Atı'), findsOneWidget);
    expect(find.text('Çanakkale Saat Kulesi'), findsOneWidget);

    // Truva Atı sembolüne tıklandığında detay paneli açılmalı
    await tester.tap(find.text('Truva Atı'));
    await tester.pumpAndSettle();

    expect(find.text('Tarihçe'), findsOneWidget);
    expect(find.text('Sosyal ve Kültürel Önemi'), findsOneWidget);
    expect(find.text('Sonraki Durak'), findsOneWidget);

    // Uydu <-> Sokak Haritası geçişi çalışmalı
    expect(find.text('Uydu Görüntüsü: Esri World Imagery'), findsOneWidget);
    await tester.tap(find.text('Sokak Haritası'));
    await tester.pumpAndSettle();
    expect(
      find.text('Harita Verisi: © OpenStreetMap katkıda bulunanlar'),
      findsOneWidget,
    );
  });
}
