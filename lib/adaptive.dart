part of 'main.dart';

extension Workspace on BrowserState {
  void endSplit() {
    companion?.selection = null;
    companion = null;
    sideWeb = null;
    sideFailed = false;
    fraction = .5;
    changed();
  }

  Future<void> splitPrompt() async {
    if (companion != null) {
      endSplit();
      return;
    }
    if (tab.url.isEmpty) {
      toast('Open a website first');
      return;
    }
    final value = await input('Open beside this page');
    if (value != null && mounted) split(value);
  }

  void split(String value) {
    final url = resolve(value, p.engine);
    if (!secure(url) ||
        blocked(Uri.parse(url).host) ||
        tab.url.isEmpty ||
        ['Failed', 'Connecting'].contains(p.data['route'])) {
      toast('Cannot open this page in split view');
      return;
    }
    if (p.private) p.data['visited'] = true;
    showBeside(PageTab(url, tab.group));
  }

  void showBeside(PageTab t) {
    if (t == tab ||
        tab.url.isEmpty ||
        !secure(t.url) ||
        blocked(Uri.parse(t.url).host))
      return;
    if (!p.tabs.contains(t)) p.tabs.add(t);
    companion = t;
    sideFailed = false;
    sideWeb = null;
    hidden = false;
    changed();
  }

  void scrollBar(int old, int y) {
    if (!p.flag('hideBar') || tab.url.isEmpty) return;
    if (y < 16 || y < old - 4) {
      if (hidden) {
        hidden = false;
        refreshUI();
      }
    } else if (y > old + 5 && y > 70 && !hidden) {
      hidden = true;
      refreshUI();
    }
  }

  Widget dock() {
    final hide = hidden && p.flag('hideBar') && tab.url.isNotEmpty;
    return AnimatedSize(
      duration: p.saving ? Duration.zero : const Duration(milliseconds: 180),
      child: hide
          ? GestureDetector(
              onTap: () {
                hidden = false;
                refreshUI();
              },
              behavior: HitTestBehavior.opaque,
              child: Center(
                heightFactor: 1,
                child: Container(
                  width: 52,
                  height: 5,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: palette.outline,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            )
          : Padding(
              padding: floating
                  ? const EdgeInsets.fromLTRB(10, 4, 10, 8)
                  : EdgeInsets.zero,
              child: Align(
                heightFactor: 1,
                alignment: reach ? Alignment.centerRight : Alignment.center,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: reach
                        ? 286
                        : floating
                        ? 450
                        : double.infinity,
                  ),
                  child: nav(),
                ),
              ),
            ),
    );
  }

  Widget workspace(Widget primary, Widget bar, bool start) => LayoutBuilder(
    builder: (ctx, box) {
      final wide =
          box.maxWidth >= 640 ||
          box.maxWidth > box.maxHeight * 1.6 && box.maxWidth > 530;
      final axis = wide ? Axis.horizontal : Axis.vertical;
      final size = wide ? box.maxWidth : box.maxHeight;
      final second = companion;
      final tiny = box.maxHeight < 185;
      final minimum = wide ? (270 / size).clamp(.3, .5) : .32;
      final ratio = fraction.clamp(minimum, 1 - minimum);
      final available = wide || second == null
          ? box.maxHeight
          : (box.maxHeight - 14) * ratio;
      final toolbar = available >= 88
          ? bar
          : ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: (available / 88).clamp(0, 1),
                child: bar,
              ),
            );
      final main = Column(
        children: [
          if (!start && !lowerAddress) toolbar,
          Expanded(key: const ValueKey('page'), child: primary),
          if (!start && lowerAddress) toolbar,
        ],
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          Flex(
            direction: axis,
            children: [
              Expanded(flex: (ratio * 100).round(), child: main),
              if (second != null) ...[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) {
                    fraction = (ratio + (wide ? d.delta.dx : d.delta.dy) / size)
                        .clamp(minimum, 1 - minimum);
                    refreshUI();
                  },
                  child: ColoredBox(
                    color: palette.surfaceContainerHigh,
                    child: SizedBox(
                      width: wide ? 14 : null,
                      height: wide ? null : 14,
                      child: Center(
                        child: Container(
                          width: wide ? 4 : 38,
                          height: wide ? 38 : 4,
                          decoration: BoxDecoration(
                            color: palette.outline,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 100 - (ratio * 100).round(),
                  child: Column(
                    children: [
                      if (!tiny || wide && box.maxHeight >= 48)
                        Row(
                          children: [
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextButton.icon(
                                onPressed: () async {
                                  final value = await input(
                                    'Second page',
                                    second.url,
                                  );
                                  if (mounted &&
                                      value != null &&
                                      value.isNotEmpty &&
                                      companion == second)
                                    split(value);
                                },
                                icon: const Icon(Icons.vertical_split_rounded),
                                label: Text(
                                  Uri.tryParse(second.url)?.authority ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Back in second page',
                              onPressed: () => sideWeb?.goBack(),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            IconButton(
                              tooltip: 'Expand second page',
                              onPressed: () => switchTo(
                                () => p.index = p.tabs.indexOf(second),
                              ),
                              icon: const Icon(
                                Icons.open_in_full_rounded,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Exit split view',
                              onPressed: endSplit,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      Expanded(
                        child: sideFailed
                            ? Center(
                                child: IconButton(
                                  tooltip: 'Retry',
                                  onPressed: () {
                                    sideFailed = false;
                                    changed();
                                  },
                                  icon: const Icon(Icons.refresh),
                                ),
                              )
                            : sidePage(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (p.flag('edges') && !start)
            for (final left in [true, false])
              Positioned(
                left: left ? 0 : null,
                right: left ? null : 0,
                top: 60,
                bottom: 60,
                width: 16,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (left && v > 180) back();
                    if (!left && v < -180) web?.goForward();
                  },
                ),
              ),
        ],
      );
    },
  );

  static const shortcuts = ['Forward', 'Bookmarks', 'New tab', 'Split view'];
  void recordUse(String action) {
    if (!shortcuts.contains(action) || !p.flag('adaptiveNav')) return;
    final counts = p.map('buttonUse');
    counts[action] = (counts[action] ?? 0) + 1;
    changed();
  }

  String get secondButton {
    final manual = p.data['nav'] as String? ?? 'Forward';
    if (!p.flag('adaptiveNav')) return manual;
    final counts = p.map('buttonUse');
    return shortcuts.fold<String>(
      manual,
      (a, b) => (counts[b] ?? 0) > (counts[a] ?? 0) ? b : a,
    );
  }

  Future<void> sample() async {
    if (!mounted || !foreground) return;
    try {
      final state = await device.invokeMapMethod<String, dynamic>('conditions');
      if (!mounted || state == null) return;
      final wasSavingData = p.dataSaver;
      final before = p.saving;
      final color = p.systemSeed;
      p.lowMemory = state['memory'] == true;
      p.lowPower = state['power'] == true;
      p.slow = state['slow'] == true;
      p.metered = state['metered'] != false;
      p.systemSeed = state['accent'];
      if (before != p.saving || color != p.systemSeed) widget.retheme();
      if (before != p.saving && foreground) startMonitor();
      if (wasSavingData != p.dataSaver) await applyImages();
      if (!p.private && foreground && mounted && p.flag('autoUpdate', true)) {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (p.checkDue(now)) {
          await updates(automatic: true);
        }
      }
    } on PlatformException {
      /* Keep the user's current settings. */
    }
  }

  void controls() => panel(
    'Browsing controls',
    (update) => [
      ListTile(
        leading: Icon(Icons.tune_rounded, color: palette.primary),
        title: const Text('Navigation'),
        subtitle: Text(
          reach ? 'One-handed layout' : (p.data['toolbar'] ?? 'Bottom'),
        ),
      ),
      if (reach)
        const ListTile(
          leading: Icon(Icons.swipe_down_rounded),
          title: Text('Both bars are within reach'),
          subtitle: Text('Turn off one-handed mode to choose other positions.'),
        ),
      if (!reach)
        option('toolbar', 'Toolbar position', [
          'Bottom',
          'Floating',
          'Top',
        ], update),
      if (!reach)
        option('address', 'Address and search bar', ['Top', 'Bottom'], update),
      toggle('reach', 'One-handed mode', update),
      toggle('hideBar', 'Hide toolbar on scroll', update),
      toggle('edges', 'Edge swipes for back and forward', update),
      toggle('adaptiveNav', 'Show most used shortcut', update),
      SwitchListTile(
        title: const Text('Dynamic colours'),
        subtitle: const Text('Use Android wallpaper colours on Android 12+'),
        value: p.flag('dynamic'),
        onChanged: (v) {
          p.data['dynamic'] = v;
          widget.retheme();
          update();
        },
      ),
      ListTile(
        leading: Icon(Icons.battery_saver_outlined, color: palette.primary),
        title: const Text('Power and data'),
        subtitle: Text(
          p.saving
              ? 'Saving power'
              : p.dataSaver
              ? 'Images paused'
              : 'Balanced',
        ),
      ),
      toggle('adaptive', 'Adapt to battery and memory', () {
        widget.retheme();
        update();
      }, true),
      toggle('saver', 'Battery saver', () {
        widget.retheme();
        update();
      }),
      toggle('lightPages', 'Pause images on slow networks', () {
        update();
        applyImages();
      }, true),
      const ListTile(
        subtitle: Text(
          'Inactive tabs sleep automatically. Returning to a tab reloads the page and restores its scroll position.',
        ),
      ),
    ],
  );
  Future<void> applyImages() async {
    for (final c in [web, sideWeb]) {
      if (c == null) continue;
      final settings = await c.getSettings();
      if (settings != null)
        await c.setSettings(
          settings: settings..loadsImagesAutomatically = !p.dataSaver,
        );
    }
  }
}
