import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:browser/main.dart' as app;
import 'package:browser/model.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android journey', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    late app.BrowserState state;
    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      // Let adb capture the composed display, including native WebView layers.
      debugPrint('CAPTURE_SCREEN=$name');
      await tester.pump(const Duration(seconds: 2));
    }

    Future<void> tap(Finder f) async {
      debugPrint('Tapping $f');
      await tester.ensureVisible(f.first);
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }

    Future<void> close() async {
      Navigator.of(state.context).pop();
      await tester.pumpAndSettle();
    }

    if (find.text('Welcome to Adaptation').evaluate().isNotEmpty) {
      for (final name in ['welcome', 'personalize', 'privacy', 'device']) {
        await shot('00-$name');
        await tap(find.text('Continue'));
      }
      await shot('00-import');
      await tap(find.text('Start browsing'));
      for (
        int i = 0;
        i < 50 && find.byType(app.Browser).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    state = tester.state<app.BrowserState>(find.byType(app.Browser));
    await shot('01-home');
    await tap(find.byTooltip('Profiles'));
    await shot('08-profiles');
    await close();
    await tap(find.byTooltip('Settings'));
    await shot('02-settings');
    await tap(find.text('Theme'));
    await tap(find.text('AMOLED'));
    await close();
    await shot('03-amoled');
    await tap(find.byTooltip('Customize'));
    await tap(find.text('Homepage mode'));
    await tap(find.text('Student'));
    await close();
    await shot('04-student');
    await tap(find.byTooltip('Tabs'));
    await tap(find.text('New tab').first);
    expect(state.p.tabs.length, 2);
    await tap(find.byTooltip('Tabs'));
    await shot('05-tabs');
    await close();
    await tap(find.byTooltip('Privacy'));
    await shot('06-privacy');
    await close();
    state.open('https://example.org/');
    for (int i = 0; i < 100 && state.web == null; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final c = state.web!;
    await c.stopLoading();
    await c.loadData(
      data:
          '<html><body><article><h1>Reading fixture</h1><p>Safe local content</p></article></body></html>',
    );
    bool ready = false;
    for (int i = 0; i < 80 && !ready; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      ready =
          await c.evaluateJavascript(
            source:
                "document.querySelector('article')?.innerText.includes('Safe local content')",
          ) ==
          true;
    }
    expect(ready, true);
    await tap(find.byTooltip('Menu'));
    await tap(find.text('Bookmark page'));
    expect(state.p.list('bookmarks'), isNotEmpty);
    await tap(find.byTooltip('Menu'));
    await tap(find.text('Reader'));
    for (
      int i = 0;
      i < 50 && find.byType(SelectableText).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot('07-reader');
    expect(find.byType(SelectableText), findsOneWidget);
    await close();
    state.home();
    await tester.pumpAndSettle();
    final private = Profile(true);
    private.visit('https://example.com');
    expect(private.encode(), isNull);
    expect(await device.invokeMethod('private'), false);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
