import 'dart:io';
import 'dart:ui' as ui;
import 'dart:convert';
import 'package:browser/main.dart';
import 'package:browser/model.dart';
import 'package:flutter/material.dart' hide Adaptation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('New release, font preview and profile persistence', (t) async {
    final font = Platform.environment['PREVIEW_FONT'];
    final old = debugDisableShadows;
    if (font != null) {
      debugDisableShadows = false;
      await (FontLoader('Roboto')..addFont(
            Future.value(ByteData.sublistView(File(font).readAsBytesSync())),
          ))
          .load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
    for (final family in bundledFonts) {
      await (FontLoader(family)..addFont(
            rootBundle.load('assets/fonts/${family.toLowerCase()}.ttf'),
          ))
          .load();
    }
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(device, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(device, null));
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 915);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> capture(String name) async {
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (font == null) return;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/previews').createSync(recursive: true);
        File(
          'build/previews/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    final p = Profile(false)..showRelease = true;
    await t.pumpWidget(RepaintBoundary(key: key, child: Adaptation(p, {})));
    await capture('whats-new');
    expect(find.text('Version 1.1.0.0'), findsOneWidget);
    await t.tap(find.text('Got it'));
    await t.pumpAndSettle();
    expect(p.data['seenRelease'], releaseVersion);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    await t.tap(find.text('Homepage font'));
    await t.pumpAndSettle();
    await t.tap(find.text('Dancing Script'));
    await capture('fonts');
    await t.drag(find.text('Pacifico'), const Offset(0, -360));
    await capture('fonts-import');
    expect(find.text('Times New Roman'), findsOneWidget);
    await t.tap(find.text('Apply font'));
    await t.pumpAndSettle();
    final browser = t.state<BrowserState>(find.byType(Browser));
    Navigator.pop(browser.context);
    await capture('cursive');
    final saved = Profile(false, jsonDecode(p.encode()!));
    expect(homeFamily(saved), 'DancingScript');
    expect(saved.data['seenRelease'], releaseVersion);
    expect(find.text('What’s new'), findsNothing);
    p.data['theme'] = 'Dark';
    p.data['homeFont'] = 'Playfair Display';
    browser.widget.retheme();
    await capture('editorial');
    t.view.physicalSize = const Size(320, 640);
    for (final name in ['Arial', 'Times New Roman', 'Pacifico', 'Outfit']) {
      p.data['homeFont'] = name;
      browser.refreshUI();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    browser.whatsNew();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    debugDisableShadows = old;
  });
}
