import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/screens/about/about_screen.dart';

void main() {
  testWidgets('FASBEC logo is centered in a sponsor-sized tile', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    final Finder fasbecLogo = find.byWidgetPredicate(
      (Widget widget) => widget is Image && widget.semanticLabel == 'FASBEC',
    );
    await tester.scrollUntilVisible(
      fasbecLogo,
      200,
      scrollable: find.byType(Scrollable).first,
    );

    final Finder fasbecTile = find
        .ancestor(of: fasbecLogo, matching: find.byType(ClipRRect))
        .first;
    final Size fasbecTileSize = tester.getSize(fasbecTile);
    final Offset fasbecTileCenter = tester.getCenter(fasbecTile);
    expect(
      fasbecTileCenter.dx,
      closeTo(
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
        1,
      ),
    );

    final Finder sponsorLogo = find.byWidgetPredicate(
      (Widget widget) =>
          widget is Image && widget.semanticLabel == 'Spotlight Initiative',
    );
    await tester.scrollUntilVisible(
      sponsorLogo,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final Finder sponsorTile = find
        .ancestor(of: sponsorLogo, matching: find.byType(ClipRRect))
        .first;

    expect(tester.getSize(sponsorTile), fasbecTileSize);
    expect(tester.takeException(), isNull);
  });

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
