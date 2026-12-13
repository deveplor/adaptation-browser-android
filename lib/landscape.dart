import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

Uint8List render(int theme) {
  final fn = DynamicLibrary.open('libadaptation.so')
      .lookupFunction<
        Void Function(Pointer<Uint8>, Int32),
        void Function(Pointer<Uint8>, int)
      >('render_mobile');
  final buffer = calloc<Uint8>(800 * 450 * 4);
  try {
    fn(buffer, theme);
    return Uint8List.fromList(buffer.asTypedList(800 * 450 * 4));
  } finally {
    calloc.free(buffer);
  }
}

class Landscape extends StatefulWidget {
  const Landscape(this.theme, this.photo, {super.key});
  final int theme;
  final String? photo;
  @override
  State<Landscape> createState() => _LandscapeState();
}

class _LandscapeState extends State<Landscape> {
  ui.Image? image;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(Landscape old) {
    super.didUpdateWidget(old);
    if (old.theme != widget.theme || old.photo != widget.photo) load();
  }

  void load() async {
    final theme = widget.theme;
    image?.dispose();
    image = null;
    if (theme < 1 || !Platform.isAndroid) return;
    final bytes = await compute(render, theme);
    ui.decodeImageFromPixels(bytes, 800, 450, ui.PixelFormat.rgba8888, (img) {
      if (mounted && widget.theme == theme) {
        setState(() => image = img);
      } else {
        img.dispose();
      }
    });
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const fallback = CustomPaint(painter: Ranges());
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: 1.85,
        child: widget.photo != null
            ? Image.file(
                File(widget.photo!),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : image == null
            ? fallback
            : RawImage(image: image, fit: BoxFit.cover),
      ),
    );
  }
}

class Ranges extends CustomPainter {
  const Ranges();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 360, s.height / 200);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 360, 200),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff7164ff), Color(0xffff92db), Color(0xffebb4ef)],
          stops: [0, .43, 1],
        ).createShader(const Rect.fromLTWH(0, 0, 360, 200)),
    );
    void hill(int color, Path p) => c.drawPath(
      p
        ..lineTo(360, 201)
        ..lineTo(0, 201)
        ..close(),
      Paint()..color = Color(color),
    );
    hill(
      0xff8264cc,
      Path()
        ..moveTo(0, 34)
        ..cubicTo(135, 16, 122, 151, 228, 102)
        ..lineTo(360, 41),
    );
    hill(
      0xff5669ce,
      Path()
        ..moveTo(0, 180)
        ..cubicTo(105, 170, 100, 105, 186, 85)
        ..cubicTo(240, 64, 267, 4, 360, 10),
    );
    hill(
      0xff4164bf,
      Path()
        ..moveTo(0, 155)
        ..cubicTo(245, 131, 220, 44, 360, 42),
    );
    hill(
      0xff204cb6,
      Path()
        ..moveTo(0, 0)
        ..cubicTo(105, 0, 75, 202, 360, 110),
    );
    hill(
      0xff1c317c,
      Path()
        ..moveTo(0, 66)
        ..quadraticBezierTo(86, 155, 160, 200)
        ..lineTo(360, 200),
    );
    hill(
      0xff293f97,
      Path()
        ..moveTo(142, 200)
        ..cubicTo(222, 181, 310, 119, 360, 52),
    );
  }

  @override
  bool shouldRepaint(Ranges old) => false;
}
