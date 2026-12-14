import 'dart:io';
import 'dart:ui' as ui;
import 'package:browser/main.dart';
import 'package:browser/model.dart';
import 'package:browser/landscape.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Use deterministic sample pages because Flutter widget tests have no Android WebView.
class _Browser extends Browser {
  _Browser(Profile profile) : super(profile, {}, () {});
  @override
  BrowserState createState() => _Fixture();
}

class _Fixture extends BrowserState {
  @override
  Widget website() => ColoredBox(
    key: const ValueKey('article'),
    color: Colors.white,
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Row(
          children: [
            Icon(Icons.landscape_rounded, color: Color(0xff324fa7)),
            SizedBox(width: 8),
            Text(
              'Field notes',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Spacer(),
            Icon(Icons.menu_rounded),
          ],
        ),
        const SizedBox(height: 24),
        const ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          child: AspectRatio(
            aspectRatio: 2.1,
            child: CustomPaint(painter: Ranges()),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'THE OUTDOORS     /     5 MIN READ',
          style: TextStyle(
            letterSpacing: 1.6,
            fontSize: 11,
            color: palette.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'A quiet weekend in the mountains',
          style: TextStyle(
            fontSize: 33,
            height: 1.14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'We left the village just before sunrise. Above the last stand of cedar trees, the trail turned east and the whole valley came into view.',
          style: TextStyle(fontSize: 17, height: 1.6, color: Color(0xff454b59)),
        ),
      ],
    ),
  );
  @override
  Widget sidePage() => ColoredBox(
    key: const ValueKey('guide'),
    color: const Color(0xfffffbf3),
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Row(
          children: [
            Icon(Icons.explore_outlined, color: Color(0xff236954)),
            SizedBox(width: 8),
            Text(
              'Trail guide',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        const SizedBox(height: 34),
        const Text(
          'Ridge walk',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        const Text('8.4 km   /   3 hours   /   Moderate'),
        const SizedBox(height: 20),
        for (final row in [
          ('08:00', 'Village trailhead', 'Follow the path along the stream.'),
          ('09:15', 'Cedar grove', 'Take the upper fork at the bridge.'),
          ('10:00', 'East lookout', 'Stop for a view of the valley.'),
          ('11:00', 'Return to the village', 'Descend via the forest loop.'),
        ])
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: const Color(0xffe5efe5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.$1,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xff236954),
                  ),
                ),
                Text(
                  row.$2,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                  ),
                ),
                Text(row.$3),
              ],
            ),
          ),
      ],
    ),
  );
}

void main() {
  test('Updates skip private, metered, low battery and recent checks', () {
    final p = Profile(false);
    const now = 100000000;
    expect(Profile(true).checkDue(now), false);
    expect(p.checkDue(now), true);
    expect(p.mayDownloadUpdate, false);
    p.metered = false;
    expect(p.mayDownloadUpdate, true);
    p.lowPower = true;
    expect(p.mayDownloadUpdate, false);
    p.data['lastCheck'] = now;
    expect(p.checkDue(now + 1000), false);
    expect(p.checkDue(now + const Duration(hours: 6).inMilliseconds), true);
    p.data['autoUpdate'] = false;
    expect(p.checkDue(now * 2), false);
  });
  test('Adaptive limits respect profile settings', () {
    final p = Profile(false, {'layout': 'Compact'});
    expect(p.data['layout'], 'List');
    p.lowMemory = true;
    p.slow = true;
    expect(p.saving, true);
    expect(p.dataSaver, true);
    p.data['adaptive'] = false;
    p.data['lightPages'] = false;
    expect(p.saving, false);
    expect(p.dataSaver, false);
  });
  testWidgets('Split, rotate, collapse, switch layout and group tabs', (
    t,
  ) async {
    final font = Platform.environment['PREVIEW_FONT'];
    final old = debugDisableShadows;
    if (font != null) {
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = old);
      final loader = FontLoader('Roboto')
        ..addFont(
          Future.value(ByteData.sublistView(File(font).readAsBytesSync())),
        );
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1100, 720);
    addTearDown(t.view.reset);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(device, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    final key = GlobalKey();
    Future<void> capture(String name) async {
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (font == null) return;
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await box.toImage(pixelRatio: 1.5);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/previews').createSync(recursive: true);
        File(
          'build/previews/$name.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    final p = Profile(false);
    p.data['toolbar'] = 'Floating';
    p.tab.url = 'https://field.example/notes';
    p.tab.title = 'A quiet weekend';
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorSchemeSeed: const Color(0xff4862ef),
            scaffoldBackgroundColor: const Color(0xfff5f7fb),
          ),
          home: _Browser(p),
        ),
      ),
    );
    final state = t.state<_Fixture>(find.byType(_Browser));
    state.split('https://trails.example/ridge');
    await capture('split-tablet');
    final a = find.byKey(const ValueKey('article')),
        b = find.byKey(const ValueKey('guide'));
    expect(t.getTopLeft(b).dx, greaterThan(t.getTopLeft(a).dx));
    t.view.physicalSize = const Size(402, 874);
    state.fraction = .57;
    state.refreshUI();
    await capture('split-phone');
    expect(t.getTopLeft(b).dy, greaterThan(t.getTopLeft(a).dy));
    await t.tap(find.byTooltip('Exit split view'));
    await t.pumpAndSettle();
    expect(b, findsNothing);
    expect(p.tabs.length, 2);
    p.data['reach'] = true;
    p.data['hideBar'] = true;
    p.data['edges'] = true;
    p.data['dynamic'] = true;
    state.refreshUI();
    await capture('one-hand');
    expect(
      t.getTopLeft(find.byKey(const ValueKey('website-address'))).dy,
      greaterThan(t.getBottomLeft(a).dy - 1),
    );
    state.scrollBar(0, 100);
    await t.pumpAndSettle();
    expect(find.byTooltip('Menu'), findsNothing);
    state.scrollBar(100, 40);
    await t.pumpAndSettle();
    state.controls();
    await capture('controls');
    Navigator.of(state.context).pop();
    await t.pumpAndSettle();
    p.tabs[1].title = 'Ridge walk';
    p.tabs.addAll([
      PageTab('https://field.example/map')..title = 'Valley map',
      PageTab('https://weather.example')..title = 'Weather forecast',
    ]);
    for (final mode in ['Stacked', 'List', 'Grid']) {
      p.data['layout'] = mode;
      await t.tap(find.byTooltip('Tabs'));
      await capture('tabs-$mode');
      expect(find.text('Group 2 tabs?'), findsOneWidget);
      if (mode == 'Grid') {
        await t.tap(find.text('Group'));
        await t.pumpAndSettle();
        expect(p.tab.group, 'field.example');
      }
      Navigator.of(state.context).pop();
      await t.pumpAndSettle();
    }
    state.settings();
    await t.pumpAndSettle();
    await t.drag(find.text('Settings'), const Offset(0, -1200));
    await t.pumpAndSettle();
    await capture('updates');
    Navigator.of(state.context).pop();
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    debugDisableShadows = old;
  });
}
