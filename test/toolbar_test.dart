import 'package:browser/main.dart' as app;
import 'package:browser/model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fixture extends app.Browser {
  _Fixture(Profile profile) : super(profile, {}, () {});
  @override
  app.BrowserState createState() => _State();
}

class _State extends app.BrowserState {
  @override
  Widget website() =>
      const ColoredBox(key: ValueKey('content'), color: Colors.white);
}

void main() {
  for (final width in [320.0, 390.0, 720.0]) {
    testWidgets('Website and results use exclusive toolbars at $width', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 800);
      t.view.padding = const FakeViewPadding(bottom: 32, top: 24);
      addTearDown(t.view.reset);
      final p = Profile(false);
      p.data['top'] = false;
      p.tab.url = 'https://example.org/a/long/address?name=example';
      await t.pumpWidget(MaterialApp(home: _Fixture(p)));
      await t.pumpAndSettle();
      final browser = t.state<_State>(find.byType(_Fixture));
      final address = find.byKey(const ValueKey('website-address'));
      final results = find.byKey(const ValueKey('results-search'));
      final content = find.byKey(const ValueKey('content'));
      void checkBars(Finder bar) {
        expect(
          t.getBottomLeft(bar).dy,
          lessThanOrEqualTo(t.getTopLeft(content).dy),
        );
        for (final button in ['Back', 'Forward', 'Home', 'Tabs', 'Menu']) {
          final bounds = t.getRect(find.byTooltip(button));
          expect(bounds.top, greaterThanOrEqualTo(t.getBottomLeft(content).dy));
          expect(bounds.bottom, lessThanOrEqualTo(768));
        }
      }

      expect(results, findsNothing);
      expect(find.byTooltip('Upload photo'), findsNothing);
      checkBars(address);
      await t.tap(address);
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        p.tab.url,
      );
      await t.tap(find.byTooltip('Cancel editing'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Reload'), findsOneWidget);
      browser.switchTo(
        () => p.tab.url = 'https://search.brave.com/search?q=San+Francisco',
      );
      await t.pumpAndSettle();
      expect(address, findsNothing);
      expect(find.byTooltip('Reload'), findsNothing);
      checkBars(results);
      await t.tap(find.text('San Francisco'));
      await t.pumpAndSettle();
      expect(find.byType(app.SearchPage), findsOneWidget);
    });
  }
}
