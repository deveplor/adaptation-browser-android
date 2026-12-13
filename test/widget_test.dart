import 'package:flutter/material.dart' hide Adaptation;
import 'package:flutter_test/flutter_test.dart' hide matches;
import 'package:browser/model.dart';
import 'package:browser/main.dart';

void main() {
  test('result bar is scoped to known HTTPS search origins', () {
    for (final entry in engines.entries) {
      final url = entry.value + 'mountain+trails';
      expect(resultsEngine(url), entry.key);
      expect(searchTerm(url), 'mountain trails');
    }
    expect(
      resultsEngine('https://www.google.com.example.org/search?q=x'),
      isNull,
    );
    expect(resultsEngine('https://www.google.com/accounts?q=x'), isNull);
    expect(
      resultsEngine('https://www.perplexity.ai/search/thread'),
      'Perplexity',
    );
    expect(resultsEngine('http://duckduckgo.com/?q=x'), isNull);
  });
  testWidgets('private search hides history and submits a typed query', (
    tester,
  ) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              submitted = await Navigator.push<String>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      SearchPage(profile: Profile(true), current: ''),
                ),
              );
            },
            child: const Text('Open search'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open search'));
    await tester.pumpAndSettle();
    expect(find.text('History'), findsNothing);
    expect(find.text('Searches'), findsNothing);
    expect(find.text('Bookmarks'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'northern lights');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(submitted, resolve('northern lights', 'Brave'));
  });
  test('import merges HTTPS links and supported preferences only', () {
    final p = Profile(false, {
      'bookmarks': ['https://keep.example'],
    });
    BrowserImport(
      '<A HREF="https://new.example">New</A><a href="javascript:alert(1)">x</a>',
    ).merge(p);
    BrowserImport(
      '{"roots":{"bar":{"children":[{"url":"https://new.example"}]}},"theme":"Dark","engine":"Google","deny":false}',
    ).merge(p);
    expect(p.list('bookmarks'), [
      'https://keep.example',
      'https://new.example',
    ]);
    expect(p.engine, 'Google');
    expect(p.data['theme'], 'Dark');
    expect(p.data.containsKey('deny'), false);
    expect(suggestedMode([1200, 8, 0]), 'Efficient');
    expect(suggestedMode([5500, 8, 0]), 'Balanced');
    applyProtection(p, 'Maximum');
    expect(p.flag('deny'), true);
    applyProtection(p, 'Standard');
    expect(p.flag('thirdPartyBlocked'), false);
  });
  testWidgets('five steps save once and reveal the profile button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    int saves = 0;
    messenger.setMockMethodCallHandler(device, (call) async {
      if (call.method == 'hardware') return [1600, 4, 0];
      if (call.method == 'save') saves++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    final p = Profile(false)..needsSetup = true;
    await tester.pumpWidget(Adaptation(p, {}));
    await tester.pumpAndSettle();
    for (int i = 1; i <= 4; i++) {
      expect(find.text('Step $i of 5'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Start browsing'));
    await tester.pumpAndSettle();
    expect(p.data['performance'], 'Efficient');
    expect(saves, 1);
    expect(find.byTooltip('Profiles'), findsOneWidget);
  });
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
          await tester.tap(find.text('Search or enter URL'));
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
          await tester.pageBack();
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
