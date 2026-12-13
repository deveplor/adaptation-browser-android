import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:browser/main.dart' as app;
import 'package:browser/model.dart';

void main() {
  final font = Platform.environment['PREVIEW_FONT'];
  testWidgets('render local previews', (t) async {
    final loader = FontLoader('Roboto')
      ..addFont(
        Future.value(ByteData.sublistView(File(font!).readAsBytesSync())),
      );
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final profile = Profile(false);
    for (final theme in ['Light', 'Dark']) {
      profile.data['theme'] = theme;
      await t.pumpWidget(
        RepaintBoundary(key: key, child: app.Adaptation(profile, {})),
      );
      await t.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/previews').createSync(recursive: true);
        File(
          'build/previews/$theme.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  }, skip: font == null);
}
