part of 'main.dart';

const releaseVersion = '1.1.0.0';
const bundledFonts = [
  'Arimo',
  'Tinos',
  'DancingScript',
  'Pacifico',
  'PlayfairDisplay',
  'Outfit',
];
const _choices = <String, (String?, String)>{
  'System': (null, 'Default'),
  'Outfit': ('Outfit', 'Modern'),
  'Playfair Display': ('PlayfairDisplay', 'Editorial'),
  'Dancing Script': ('DancingScript', 'Cursive'),
  'Pacifico': ('Pacifico', 'Brush script'),
  'Arial': ('Arimo', 'Arimo fallback'),
  'Times New Roman': ('Tinos', 'Tinos fallback'),
  'Custom font': (null, 'From this device'),
};
const _imports = {
  'Arial': 'arial',
  'Times New Roman': 'times',
  'Custom font': 'custom',
};
String? homeFamily(Profile p) {
  final name = p.data['homeFont'];
  return p.loadedFonts[name] ?? _choices[name]?.$1;
}

Future<void> _register(Profile p, String name, Uint8List bytes) async {
  final family = 'Home${sha256.convert(bytes)}';
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
  p.loadedFonts[name] = family;
}

Future<void> restoreFonts(Profile p) async {
  if (p.private) return;
  for (final entry in _imports.entries) {
    if (!p.flag('imported_${entry.value}')) continue;
    try {
      final bytes = await device.invokeMethod<Uint8List>(
        'readFont',
        entry.value,
      );
      if (bytes != null) await _register(p, entry.key, bytes);
    } catch (_) {
      /* Keep the offline fallback if a device font is unavailable. */
    }
  }
}

extension Appearance on BrowserState {
  Widget fontEntry(VoidCallback update) => ListTile(
    leading: const Icon(Icons.text_fields_rounded),
    title: const Text('Homepage font'),
    subtitle: Text(p.data['homeFont'] ?? 'System'),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () async {
      await fontPicker();
      if (mounted) update();
    },
  );
  Future<void> fontPicker() async {
    String selected = p.data['homeFont'] ?? 'System';
    bool busy = false;
    final result = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final scheme = Theme.of(ctx).colorScheme;
          String? family(String name) =>
              p.loadedFonts[name] ?? _choices[name]?.$1;
          Future<void> import(String name) async {
            if (busy) return;
            refresh(() => busy = true);
            try {
              final slot = _imports[name]!;
              final bytes = await device.invokeMethod<Uint8List>(
                'pickFont',
                slot,
              );
              if (bytes == null || !ctx.mounted) return;
              await _register(p, name, bytes);
              p.data['imported_$slot'] = true;
              selected = name;
              changed();
            } catch (_) {
              if (ctx.mounted)
                await showDialog<void>(
                  context: ctx,
                  builder: (d) => AlertDialog(
                    title: const Text('Couldn’t load font'),
                    content: const Text(
                      'Choose a valid TTF or OTF file up to 8 MB.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
            } finally {
              if (ctx.mounted) refresh(() => busy = false);
            }
          }

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .85,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      children: [
                        Text(
                          'Homepage font',
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            gradient: LinearGradient(
                              colors: [
                                scheme.primaryContainer,
                                scheme.tertiaryContainer,
                              ],
                            ),
                          ),
                          child: Column(
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Adaptation',
                                  style: TextStyle(
                                    fontFamily: family(selected),
                                    fontSize: 38,
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                              Text(
                                'Explore without limits.',
                                style: TextStyle(
                                  fontFamily: family(selected),
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final entry in _choices.entries)
                          if (entry.key != 'Custom font' || !p.private)
                            Material(
                              color: selected == entry.key
                                  ? scheme.secondaryContainer
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(18),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                leading: Icon(
                                  selected == entry.key
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined,
                                  color: selected == entry.key
                                      ? scheme.primary
                                      : scheme.outline,
                                  size: 21,
                                ),
                                title: Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontFamily: family(entry.key),
                                    fontSize: 19,
                                  ),
                                ),
                                subtitle: Text(
                                  p.loadedFonts.containsKey(entry.key)
                                      ? 'Imported'
                                      : entry.value.$2,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                trailing:
                                    _imports.containsKey(entry.key) &&
                                        !p.private
                                    ? IconButton(
                                        tooltip: 'Import ${entry.key}',
                                        onPressed: busy
                                            ? null
                                            : () => import(entry.key),
                                        icon: const Icon(
                                          Icons.file_upload_outlined,
                                        ),
                                      )
                                    : null,
                                onTap: busy
                                    ? null
                                    : () {
                                        if (entry.key == 'Custom font' &&
                                            !p.loadedFonts.containsKey(
                                              entry.key,
                                            )) {
                                          import(entry.key);
                                        } else {
                                          refresh(() => selected = entry.key);
                                        }
                                      },
                              ),
                            ),
                        if (!p.private)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'Use the upload buttons to add licensed Arial, Times New Roman or another TTF or OTF file up to 8 MB.',
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: busy
                              ? null
                              : () => Navigator.pop(ctx, selected),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Apply font'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result != null && mounted) {
      p.data['homeFont'] = result;
      changed();
      save();
    }
  }

  Future<void> whatsNew() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 410),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xffd7efff),
                  Color(0xffeef7ff),
                  Color(0xffdfebff),
                ],
              ),
            ),
            child: CustomPaint(
              painter: const _BluePaper(),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const CustomPaint(
                          size: Size.square(36),
                          painter: Mark(),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'ADAPTATION',
                          style: TextStyle(
                            letterSpacing: 1.6,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xff294886),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xff31567a),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'What’s new',
                      style: TextStyle(
                        fontSize: 33,
                        letterSpacing: -1.1,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff132e55),
                      ),
                    ),
                    const Text(
                      'Version $releaseVersion',
                      style: TextStyle(
                        color: Color(0xff375caa),
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final item in const [
                      (
                        Icons.vertical_split_rounded,
                        'Browse side by side',
                        'Open two sites and drag the divider to make room.',
                      ),
                      (
                        Icons.text_fields_rounded,
                        'Make home your own',
                        'Try a new typeface or import a favourite font.',
                      ),
                      (
                        Icons.layers_outlined,
                        'Switch tabs your way',
                        'Choose a grid, list or stack and group related tabs.',
                      ),
                      (
                        Icons.swipe_down_rounded,
                        'Keep controls in reach',
                        'Float the toolbar or switch to one-handed mode.',
                      ),
                      (
                        Icons.system_update_rounded,
                        'Verified updates',
                        'Check GitHub for signed releases automatically.',
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xd9ffffff),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                item.$1,
                                size: 22,
                                color: const Color(0xff335cc9),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.$2,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                      color: Color(0xff17375e),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.$3,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.35,
                                      color: Color(0xff3d5676),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xff315ad0),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Got it'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted && !p.private) {
      p.data['seenRelease'] = releaseVersion;
      save();
    }
  }
}

class _BluePaper extends CustomPainter {
  const _BluePaper();
  @override
  void paint(Canvas c, Size s) {
    final dots = Paint()..color = const Color(0x164974aa);
    for (double x = 4; x < s.width; x += 9) {
      for (double y = 4; y < s.height; y += 9) {
        c.drawCircle(Offset(x, y), .65, dots);
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0x38ffffff);
    for (double i = 0; i < 19; i++) {
      c.drawCircle(Offset(s.width + 16, -5), 62 + i * 6, line);
    }
  }

  @override
  bool shouldRepaint(_BluePaper old) => false;
}
