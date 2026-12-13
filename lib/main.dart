import 'dart:async';
import 'dart:typed_data' show BytesBuilder;
import 'dart:math' show Random;
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'model.dart';
import 'landscape.dart';
part 'home.dart';
part 'search.dart';
part 'photo.dart';
part 'panels.dart';
part 'private.dart';
part 'setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final secret = await device.invokeMethod<bool>('private') ?? false;
  final raw = await device.invokeMethod<String>('read');
  final profile = Profile(secret, raw == null ? null : jsonDecode(raw));
  if (!secret) {
    final catalog = await device.invokeListMethod<dynamic>('profiles');
    if (catalog != null) profile.displayName = catalog[1][catalog[0]];
    profile.needsSetup = raw == null;
  }
  if (profile.flag('erase')) await clearWeb();
  final rules = (await rootBundle.loadString(
    'assets/trackers.txt',
  )).split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toSet();
  runApp(Adaptation(profile, rules));
}

Future<void> clearWeb() async {
  await CookieManager.instance().deleteAllCookies();
  await WebStorageManager.instance().deleteAllData();
  await InAppWebViewController.clearAllCache();
}

class Adaptation extends StatelessWidget {
  Adaptation(this.profile, this.rules, {super.key});
  final Profile profile;
  final Set<String> rules;
  final refresh = ValueNotifier(0);
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: refresh,
    builder: (_, _, _) {
      final theme =
          profile.data['theme'] ?? (profile.private ? 'Dark' : 'System');
      final seed = Color(
        profile.data['seed'] ?? (profile.private ? 0xff9665df : colors.first),
      );
      PaintingBinding.instance.imageCache.maximumSizeBytes =
          switch (profile.data['performance']) {
            'Efficient' => 32 << 20,
            'Performance' => 128 << 20,
            _ => 64 << 20,
          };
      ThemeData style(Brightness brightness) {
        final scheme = ColorScheme.fromSeed(
          seedColor: seed,
          brightness: brightness,
        );
        return ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: theme == 'AMOLED'
              ? Colors.black
              : brightness == Brightness.light
              ? const Color(0xfff5f7fb)
              : scheme.surface,
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: scheme.surfaceContainerLow,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide.none,
            ),
          ),
        );
      }

      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Adaptation',
        builder: (_, child) => profile.private
            ? PrivateGuard(key: privateGuard, child: child!)
            : child!,
        theme: style(Brightness.light),
        darkTheme: style(Brightness.dark),
        themeMode: theme == 'System'
            ? ThemeMode.system
            : theme == 'Light'
            ? ThemeMode.light
            : ThemeMode.dark,
        home: profile.needsSetup
            ? FirstSetup(profile, () => refresh.value++)
            : Browser(profile, rules, () => refresh.value++),
      );
    },
  );
}

class Browser extends StatefulWidget {
  const Browser(this.profile, this.rules, this.retheme, {super.key});
  final Profile profile;
  final Set<String> rules;
  final VoidCallback retheme;
  @override
  State<Browser> createState() => BrowserState();
}

class BrowserState extends State<Browser> with WidgetsBindingObserver {
  Profile get p => widget.profile;
  PageTab get tab => p.tab;
  ColorScheme get palette => Theme.of(context).colorScheme;
  FindInteractionController? _finder;
  FindInteractionController get find => _finder ??= FindInteractionController();
  InAppWebViewController? web;
  Timer? timer;
  int progress = 100, revision = 0;
  bool failed = false, finding = false, updating = false;
  @override
  void didHaveMemoryPressure() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    save();
  }

  Future<List<Story>>? news;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (p.data['performance'] == 'Efficient')
        PaintingBinding.instance.imageCache.clear();
      save();
      web?.pause();
    }
    if (state == AppLifecycleState.resumed) {
      web?.resume();
      if (mounted && tab.url.isEmpty) setState(() {});
    }
  }

  void save() {
    final raw = p.encode();
    if (raw != null) device.invokeMethod('save', raw);
  }

  void changed([bool theme = false]) {
    if (!mounted) return;
    setState(() {});
    if (theme) widget.retheme();
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 350), save);
  }

  void toast(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<dynamic> native(String method, [String? arg]) async {
    try {
      return await device.invokeMethod(method, arg);
    } catch (_) {
      toast('Android could not complete this action.');
    }
  }

  void switchTo(void Function() action) {
    web = null;
    _finder = null;
    revision++;
    failed = false;
    finding = false;
    progress = 100;
    action();
    changed();
  }

  void open(String value) {
    if (p.private) {
      if (['Failed', 'Connecting'].contains(p.data['route'])) {
        toast('Proxy unavailable. Close this session to reset.');
        return;
      }
      p.data['visited'] = true;
    }
    final url = resolve(value, p.engine);
    if (url.isEmpty) return;
    if (blocked(Uri.parse(url).host)) {
      toast('Blocked by your privacy or focus settings');
      return;
    }
    if (searchTerm(url) != null) p.visit(url);
    if (web == null || failed) {
      switchTo(() {
        tab.url = url;
        tab.scroll = 0;
      });
    } else {
      web!.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    }
  }

  bool blocked(String host) =>
      (p.flag('block', true) && matches(host, widget.rules)) ||
      (p.flag('focus') &&
          matches(host, {
            'youtube.com',
            'instagram.com',
            'facebook.com',
            'reddit.com',
            'tiktok.com',
            'x.com',
          }));
  void home() => switchTo(() {
    tab.url = '';
    tab.title = '';
    tab.scroll = 0;
  });
  Future<void> back() async {
    if (finding) {
      setState(() => finding = false);
      await find.clearMatches();
      return;
    }
    final c = web;
    if (c != null && await c.canGoBack()) {
      await c.goBack();
      return;
    }
    if (tab.url.isNotEmpty) {
      home();
      return;
    }
    if (p.tabs.length > 1) {
      switchTo(() => p.remove(p.index));
      return;
    }
    save();
    if (p.private) {
      await native('exit');
    } else {
      SystemNavigator.pop();
    }
  }

  Future<PermissionResponse> permission(
    InAppWebViewController c,
    PermissionRequest req,
  ) async {
    final origin = req.origin.toString();
    PermissionResponse deny() => PermissionResponse(
      resources: req.resources,
      action: PermissionResponseAction.DENY,
    );
    if (p.flag('deny', p.private) ||
        c != web ||
        !secure(origin) ||
        !secure(tab.url) ||
        Uri.parse(origin).origin != Uri.tryParse(tab.url)?.origin)
      return deny();
    for (final resource in req.resources) {
      final name = resource == PermissionResourceType.CAMERA
          ? 'CAMERA'
          : resource == PermissionResourceType.MICROPHONE
          ? 'RECORD_AUDIO'
          : null;
      if (name == null) return deny();
      final key = '$origin / $name';
      if (p.map('permissions')[key] == 'Block') return deny();
      if (p.map('permissions')[key] != 'Allow') {
        final choice = await choose('$origin requests $name', [
          'Allow once',
          'Allow',
          'Block',
        ]);
        if (choice == null ||
            web != c ||
            !secure(tab.url) ||
            Uri.parse(tab.url).origin != Uri.parse(origin).origin)
          return deny();
        if (choice != 'Allow once') {
          p.map('permissions')[key] = choice;
          changed();
        }
        if (choice == 'Block') return deny();
      }
      if (await native('permission', name) != true ||
          c != web ||
          !secure(tab.url) ||
          Uri.parse(tab.url).origin != Uri.parse(origin).origin)
        return deny();
    }
    return PermissionResponse(
      resources: req.resources,
      action: PermissionResponseAction.GRANT,
    );
  }

  Widget website() {
    final t = tab, epoch = revision;
    bool alive() => mounted && epoch == revision;
    return InAppWebView(
      key: ValueKey(epoch),
      findInteractionController: find,
      initialUrlRequest: URLRequest(url: WebUri(t.url)),
      initialSettings: InAppWebViewSettings(
        useShouldOverrideUrlLoading: true,
        useShouldInterceptRequest: true,
        useOnDownloadStart: true,
        useOnRenderProcessGone: true,
        safeBrowsingEnabled: true,
        thirdPartyCookiesEnabled:
            !p.private && !p.flag('thirdPartyBlocked', true),
        allowFileAccess: false,
        allowContentAccess: false,
        allowFileAccessFromFileURLs: false,
        allowUniversalAccessFromFileURLs: false,
        javaScriptCanOpenWindowsAutomatically: false,
        geolocationEnabled: false,
        cacheEnabled: !p.private && p.data['performance'] != 'Efficient',
        loadsImagesAutomatically: true,
        javaScriptEnabled: !p.flag('noScript'),
        incognito: p.private,
        preferredContentMode: t.desktop
            ? UserPreferredContentMode.DESKTOP
            : UserPreferredContentMode.MOBILE,
      ),
      onRenderProcessGone: (c, detail) async {
        if (alive())
          setState(() {
            failed = true;
            progress = 100;
            web = null;
          });
      },
      onWebViewCreated: (c) {
        if (alive()) web = c;
      },
      onPermissionRequest: permission,
      shouldOverrideUrlLoading: (c, action) async {
        final u = action.request.url;
        if (u == null || !secure(u.toString()) || blocked(u.host)) {
          if (action.isForMainFrame) toast('Navigation blocked');
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      shouldInterceptRequest: (c, r) async {
        if (!blocked(r.url.host)) return null;
        if (alive()) {
          final counts = p.map('counts');
          counts[r.url.host] = (counts[r.url.host] ?? 0) + 1;
          changed();
        }
        return WebResourceResponse(
          contentType: 'text/plain',
          contentEncoding: 'utf-8',
          data: Uint8List(0),
          statusCode: 403,
          reasonPhrase: 'Blocked',
          headers: {},
        );
      },
      onLoadStart: (c, u) {
        if (alive() && u != null) {
          if (t.url != u.toString()) t.scroll = 0;
          t.url = u.toString();
          setState(() {
            failed = false;
            progress = 0;
          });
        }
      },
      onUpdateVisitedHistory: (c, u, _) {
        if (alive() && u != null && secure(u.toString())) {
          if (t.url != u.toString()) t.scroll = 0;
          t.url = u.toString();
          syncSearchBar(c, t.url);
          changed();
        }
      },
      onTitleChanged: (c, s) {
        if (alive()) t.title = s ?? '';
      },
      onProgressChanged: (c, n) {
        if (alive()) setState(() => progress = n);
      },
      onScrollChanged: (c, x, y) {
        if (alive()) t.scroll = y;
      },
      onLoadStop: (c, u) async {
        if (!alive() || failed || u == null) return;
        syncSearchBar(c, u.toString());
        p.visit(u.toString());
        progress = 100;
        changed();
        if (t.scroll > 0) await c.scrollTo(x: 0, y: t.scroll);
      },
      onReceivedError: (c, r, e) {
        if (alive() && r.isForMainFrame == true)
          setState(() {
            failed = true;
            progress = 100;
          });
      },
      onDownloadStartRequest: (c, r) async {
        final u = r.url.toString();
        if (p.private && p.data['route'] != null) {
          toast('Downloads unavailable with a proxy');
          return;
        }
        if (!alive() || !secure(u)) {
          toast('Requires a direct HTTPS download');
          return;
        }
        final choice = await choose(
          'Android Downloads remain after this session.',
          [if (p.private) 'Keep in memory', 'Save', 'Cancel'],
        );
        if (choice == 'Keep in memory') {
          await keepTemporary(u);
        } else if (choice == 'Save') {
          final id = await native('download', u);
          if (id != null) toast('Download queued');
        }
      },
    );
  }

  // Global Google query highlights, July 2025 to June 2026.
  // https://wearesocial.com/wp-content/uploads/2026/10/Digital-2027-Global-Overview.pdf#page=160
  static const popular = [
    'YouTube',
    'Amazon',
    'Facebook',
    'Translate',
    'Instagram',
    'WhatsApp Web',
  ];

  Widget nav() {
    final options = <String, (IconData, VoidCallback)>{
      'Back': (Icons.arrow_back_rounded, back),
      'Forward': (
        Icons.arrow_forward_rounded,
        () {
          web?.goForward();
        },
      ),
      'Home': (
        tab.url.isEmpty ? Icons.home_rounded : Icons.home_outlined,
        home,
      ),
      'Bookmarks': (Icons.bookmark_border, () => library('Bookmarks')),
      'New tab': (Icons.add, () => switchTo(() => p.add())),
      'Tabs': (Icons.tab_outlined, grid),
      'Menu': (Icons.more_horiz_rounded, menu),
    };
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        if (d.primaryVelocity!.abs() > 130)
          switchTo(
            () => p.index =
                (p.index + (d.primaryVelocity! < 0 ? 1 : -1)) % p.tabs.length,
          );
      },
      behavior: HitTestBehavior.opaque,
      child: Material(
        color: palette.surfaceContainerLowest,
        elevation: 8,
        shadowColor: palette.shadow.withValues(alpha: .24),
        surfaceTintColor: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final k in [
                    'Back',
                    p.data['nav'] ?? 'Forward',
                    'Home',
                    'Tabs',
                    'Menu',
                  ])
                    IconButton(
                      tooltip: k,
                      onPressed: options[k]!.$2,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: k == 'Home'
                            ? palette.primary
                            : palette.onSurface,
                        backgroundColor: k == 'Home'
                            ? palette.primaryContainer.withValues(alpha: .65)
                            : null,
                      ),
                      icon: k == 'Tabs'
                          ? Container(
                              width: 23,
                              height: 23,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: palette.onSurface,
                                  width: 1.85,
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                p.tabs.length > 99 ? '99+' : '${p.tabs.length}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          : Icon(options[k]!.$1, size: 25),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final start = tab.url.isEmpty;
    final engine = resultsEngine(tab.url);
    final bar = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: engine == null ? 6 : 10,
      ),
      child: engine == null
          ? _AddressBar(
              key: ValueKey(tab.url),
              url: tab.url,
              onGo: open,
              onReload: () {
                if (failed) {
                  switchTo(() {});
                } else {
                  web?.reload();
                }
              },
            )
          : resultsBar(engine),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) back();
      },
      child: Scaffold(
        bottomNavigationBar: nav(),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SizedBox(child: start ? null : bar),
              if (p.private)
                Material(
                  color: palette.secondaryContainer,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: protection,
                          icon: const Icon(Icons.shield_outlined),
                          label: const Text('Protection'),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cover',
                        onPressed: () => privateGuard.currentState?.cover(),
                        icon: const Icon(Icons.visibility_off_rounded),
                      ),
                      IconButton(
                        tooltip: 'Close private session',
                        onPressed: () => native('exit'),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
              if (finding)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Find in page',
                        ),
                        onChanged: (s) => find.findAll(find: s),
                      ),
                    ),
                    IconButton(
                      onPressed: () => find.findNext(forward: false),
                      icon: const Icon(Icons.expand_less),
                    ),
                    IconButton(
                      onPressed: () => find.findNext(forward: true),
                      icon: const Icon(Icons.expand_more),
                    ),
                    IconButton(onPressed: back, icon: const Icon(Icons.close)),
                  ],
                ),
              SizedBox(
                height: 2,
                child: progress < 100
                    ? LinearProgressIndicator(value: progress / 100)
                    : null,
              ),
              Expanded(
                child: start
                    ? homepage()
                    : failed
                    ? Center(
                        child: FilledButton.icon(
                          onPressed: () => switchTo(() {}),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Page unavailable - Retry'),
                        ),
                      )
                    : p.private && p.flag('letterbox')
                    ? LayoutBuilder(
                        builder: (_, box) {
                          final w = box.maxWidth, h = box.maxHeight;
                          return Center(
                            child: SizedBox(
                              width: w < 200 ? w : (w ~/ 200) * 200.0,
                              height: h < 100 ? h : (h ~/ 100) * 100.0,
                              child: website(),
                            ),
                          );
                        },
                      )
                    : website(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
