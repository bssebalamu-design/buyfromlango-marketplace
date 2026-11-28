import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/screens/about/about_screen.dart';

void main() {
  testWidgets('about slideshow advances automatically', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.scrollUntilVisible(
      find.byType(PageView),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    PageView pageView = tester.widget<PageView>(find.byType(PageView));
    expect(pageView.controller?.page, 0);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 650));

    pageView = tester.widget<PageView>(find.byType(PageView));
    expect(pageView.controller?.page, 1);
  });

  for (final Size size in <Size>[const Size(390, 844), const Size(1400, 900)]) {
    testWidgets('about slideshow fits ${size.width}px screens', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
      await tester.scrollUntilVisible(
        find.byType(PageView),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      final Size slideshowSize = tester.getSize(find.byType(PageView));
      expect(slideshowSize.width, lessThanOrEqualTo(size.width - 32));
      expect(slideshowSize.width, lessThanOrEqualTo(960));
      expect(slideshowSize.width / slideshowSize.height, closeTo(1.5, 0.01));
      expect(tester.takeException(), isNull);
    });
  }
}
