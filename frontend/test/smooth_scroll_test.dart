import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/widgets/smooth_scroll_view.dart';

void main() {
  group('SmoothWheelScrollWrapper & ScrollRevealSection', () {
    testWidgets(
      'glides smoothly across multiple frames on mouse wheel scroll and settles cleanly',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SmoothWheelScrollView(
                controller: controller,
                smoothness: 8.5,
                wheelMultiplier: 1.0,
                child: const SizedBox(width: 800, height: 3000),
              ),
            ),
          ),
        );

        expect(controller.offset, 0.0);

        final center = tester.getCenter(find.byType(SingleChildScrollView));
        final pointer = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(pointer.hover(center));
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 200)));

        // İlk karede anında 200px zıplamak yerine kademeli süzülmeye başlamalı
        await tester.pump(const Duration(milliseconds: 16));
        final firstStep = controller.offset;
        expect(firstStep, greaterThan(0.0));
        expect(firstStep, lessThan(200.0));

        // İkinci karede ilerlemeye devam etmeli
        await tester.pump(const Duration(milliseconds: 32));
        expect(controller.offset, greaterThan(firstStep));
        expect(controller.offset, lessThan(200.0));

        // Yeterli süre sonunda hedefe oturup ticker'ı durdurmalı (pumpAndSettle takılmamalı)
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(200.0, 0.5));
      },
    );

    testWidgets(
      'accumulates rapid wheel ticks and clamps to maxScrollExtent',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SmoothWheelScrollView(
                controller: controller,
                wheelMultiplier: 1.0,
                child: const SizedBox(width: 800, height: 900),
              ),
            ),
          ),
        );

        final maxExtent = controller.position.maxScrollExtent;
        expect(maxExtent, greaterThan(0));

        final center = tester.getCenter(find.byType(SingleChildScrollView));
        final pointer = TestPointer(2, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(pointer.hover(center));
        for (var i = 0; i < 6; i++) {
          await tester.sendEventToBinding(pointer.scroll(const Offset(0, 120)));
          await tester.pump(const Duration(milliseconds: 16));
        }

        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(maxExtent, 0.5));
      },
    );

    testWidgets(
      'ScrollRevealSection reveals smoothly when scrolled into viewport',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                controller: controller,
                child: Column(
                  children: [
                    const SizedBox(height: 1200),
                    ScrollRevealSection(
                      scrollController: controller,
                      duration: const Duration(milliseconds: 240),
                      child: const SizedBox(
                        height: 120,
                        child: Text('Alt Bölüm'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Başlangıçta viewport altında olduğu için henüz tam görünür değil
        final opacityBefore = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('Alt Bölüm'),
            matching: find.byType(Opacity),
          ),
        );
        expect(opacityBefore.opacity, 0.0);

        // Kaydırınca görünür olup animasyon tamamlandığında Opacity katmanını kaldırmalı
        controller.jumpTo(900);
        await tester.pumpAndSettle();

        expect(
          find.ancestor(
            of: find.text('Alt Bölüm'),
            matching: find.byType(Opacity),
          ),
          findsNothing,
        );
        expect(find.text('Alt Bölüm'), findsOneWidget);
      },
    );
  });
}
