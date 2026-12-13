import 'package:flutter/material.dart' hide Adaptation;
import 'package:flutter_test/flutter_test.dart' hide matches;
import 'package:browser/model.dart';
import 'package:browser/main.dart';

void main() {
  testWidgets('private cover keeps navigation hidden until unlocked', (
    tester,
  ) async {
    await tester.pumpWidget(Adaptation(Profile(true), {}));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cover'));
    await tester.pumpAndSettle();
    expect(find.text('Private session covered'), findsOneWidget);
    expect(find.byTooltip('Tabs'), findsNothing);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tabs'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'news cards reject duplicate and insecure links and unrelated image hosts',
    () {
      final items = parseStories('''<rss xmlns:media="urn:media"><channel>
    <item><title>One</title><link>https://example.org/a</link><media:thumbnail url="https://tracker.example/a.jpg"/></item>
    <item><title>Two</title><link>https://example.org/a</link></item>
    <item><title>Three</title><link>http://example.org/b</link></item>
    </channel></rss>''', worldFeed);
      expect(items.single.title, 'One');
      expect(items.single.image, isNull);
      expect(
        searchLabel('https://www.google.com/search?q=blue+sky'),
        'blue sky',
      );
    },
  );
  test('secure navigation and domain boundaries', () {
    expect(resolve('http://example.org', 'Brave'), 'https://example.org');
    expect(secure('javascript:alert(1)'), false);
    expect(resolve('file:///data/private.txt', 'Google'), '');
    expect(resolve('javascript:alert(document.cookie)', 'Google'), '');
    expect(secure('https://user:password@example.org'), false);
    expect(secure('https://user@example.com'), false);
    expect(matches('a.example.com', {'example.com'}), true);
    expect(matches('notexample.com', {'example.com'}), false);
    expect(newer('v1.10.0', '1.9.0'), true);
    expect(newer('v2.0.0-beta', '1.9.0'), false);
  });
  test('private and auto-delete profiles never serialize visits', () {
    final p = Profile(true, {
      'history': ['secret'],
    });
    p.visit('https://example.org');
    expect(p.list('history'), isEmpty);
    expect(p.encode(), isNull);
    final normal = Profile(false);
    normal.add('https://example.org');
    normal.visit(normal.tab.url);
    normal.data['erase'] = true;
    expect(normal.encode(), isNot(contains('example.org')));
  });
  for (final size in [
    const Size(320, 640),
    const Size(412, 915),
    const Size(900, 1200),
  ]) {
    testWidgets('homepage, themes, tabs $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final p = Profile(false);
      expect(p.mode, 'Minimal');
      expect(p.flag('news'), false);
      for (final m in modes) {
        p.data['mode'] = m;
        p.data['theme'] = m == 'Custom' ? 'AMOLED' : 'System';
        await tester.pumpWidget(Adaptation(p, {}));
        await tester.pumpAndSettle();
        expect(find.text('Search or enter URL'), findsOneWidget);
        if (m == 'Minimal') {
          expect(find.text('Private by design'), findsOneWidget);
          expect(find.text('Adaptation'), findsOneWidget);
        }
        if (m == 'Discover') {
          expect(find.text('Enable news'), findsOneWidget);
          expect(find.text('Explore without limits.'), findsOneWidget);
          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();
          expect(find.text('Popular worldwide'), findsOneWidget);
          await tester.enterText(find.byType(TextField), 'ama');
          await tester.pumpAndSettle();
          expect(find.text('Amazon'), findsOneWidget);
          p.visit('https://www.google.com/search?q=blue+sky');
          p.list('bookmarks').add('https://blue.example.org/');
          await tester.enterText(find.byType(TextField), 'blue');
          await tester.pumpAndSettle();
          expect(find.text('blue sky'), findsOneWidget);
          expect(find.text('blue.example.org'), findsOneWidget);
          await tester.enterText(find.byType(TextField), '');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byTooltip('Tabs'));
      await tester.pumpAndSettle();
      expect(find.text('General'), findsOneWidget);
    });
  }
}
