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
  final address = TextEditingController(), focus = FocusNode();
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
  String scope = 'All';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    address.text = tab.url;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    address.dispose();
    focus.dispose();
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
    focus.unfocus();
    scope = 'All';
    web = null;
    _finder = null;
    revision++;
    failed = false;
    finding = false;
    progress = 100;
    action();
    address.text = tab.url;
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
    focus.unfocus();
    address.text = url;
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
          if (!focus.hasFocus) address.text = t.url;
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
          if (!focus.hasFocus) address.text = t.url;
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

  Widget suggestions() => ListenableBuilder(
    listenable: Listenable.merge([focus, address]),
    builder: (_, _) {
      if (!focus.hasFocus) return const SizedBox.shrink();
      final q =
          address.selection.isValid &&
              address.selection.start == 0 &&
              address.selection.end == address.text.length
          ? ''
          : address.text.trim().toLowerCase();
      final sources = [
        'All',
        'Bookmarks',
        if (!p.private && !p.flag('erase')) 'History',
        'Web',
      ];
      final selected = sources.contains(scope) ? scope : 'All';
      final rows = <Widget>[];
      final seen = <String>{};
      void result(String label, String target, IconData icon, String source) {
        rows.add(
          ListTile(
            leading: CircleAvatar(
              radius: 17,
              backgroundColor: palette.primaryContainer.withValues(alpha: .52),
              child: Icon(icon, size: 18, color: palette.primary),
            ),
            title: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              source,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            trailing: IconButton(
              tooltip: 'Fill search field',
              icon: const Icon(Icons.north_west_rounded, size: 18),
              onPressed: () {
                address.value = TextEditingValue(
                  text: target,
                  selection: TextSelection.collapsed(offset: target.length),
                );
                focus.requestFocus();
              },
            ),
            onTap: () => open(target),
          ),
        );
      }

      if (q.isNotEmpty && (selected == 'All' || selected == 'Web')) {
        result(
          address.text.trim(),
          address.text.trim(),
          Icons.search_rounded,
          p.engine,
        );
      }
      for (final group in ['Bookmarks', 'History']) {
        if (!sources.contains(group) ||
            (selected != 'All' && selected != group))
          continue;
        int count = 0;
        for (final url in p.list(group.toLowerCase()).whereType<String>()) {
          if (!secure(url) || seen.contains(url)) continue;
          final label = searchLabel(url);
          if (!label.toLowerCase().contains(q) &&
              !url.toLowerCase().contains(q))
            continue;
          seen.add(url);
          result(
            label,
            url,
            group == 'History'
                ? Icons.history_rounded
                : Icons.bookmark_outline_rounded,
            '$group · ${url.substring(8)}',
          );
          if (++count >= (selected == 'All' ? 3 : 30)) break;
        }
      }
      if (selected == 'Web' || selected == 'All') {
        final terms = popular.where(
          (s) => s.toLowerCase().contains(q) && s.toLowerCase() != q,
        );
        if (terms.isNotEmpty) {
          rows.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 8, 6),
              child: Text(
                'Popular worldwide',
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: palette.primary),
              ),
            ),
          );
          for (final term in terms) {
            result(term, term, Icons.trending_up_rounded, p.engine);
          }
        }
      }
      return TextFieldTapRegion(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          constraints: BoxConstraints(
            maxHeight:
                ((MediaQuery.sizeOf(context).height -
                            MediaQuery.viewInsetsOf(context).bottom) *
                        .38)
                    .clamp(0, 330),
          ),
          child: Material(
            color: palette.surfaceContainerLowest,
            elevation: 4,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: ListView(
              primary: false,
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      for (final name in sources)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            showCheckmark: false,
                            side: BorderSide.none,
                            selectedColor: palette.primaryContainer,
                            backgroundColor: palette.surfaceContainerLow,
                            shape: const StadiumBorder(),
                            label: Text(name),
                            selected: selected == name,
                            onSelected: (_) {
                              setState(() => scope = name);
                              focus.requestFocus();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('No matching ${selected.toLowerCase()}'),
                  ),
                ...rows,
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget search({bool start = false}) {
    final below = start || p.flag('top');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!below) suggestions(),
        Container(
          constraints: const BoxConstraints(minHeight: 54),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: palette.outlineVariant.withValues(alpha: .45),
            ),
          ),
          child: TextField(
            controller: address,
            focusNode: focus,
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            scrollPadding: const EdgeInsets.only(bottom: 180),
            onTapOutside: (_) => focus.unfocus(),
            textInputAction: TextInputAction.go,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            onTap: () => address.selection = TextSelection(
              baseOffset: 0,
              extentOffset: address.text.length,
            ),
            onSubmitted: open,
            decoration: InputDecoration(
              hintText: 'Search or enter URL',
              contentPadding: EdgeInsets.zero,
              isDense: true,
              prefixIconConstraints: const BoxConstraints.tightFor(
                width: 48,
                height: 48,
              ),
              suffixIconConstraints: const BoxConstraints.tightFor(
                width: 48,
                height: 48,
              ),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              prefixIcon: Icon(
                start ? Icons.search_rounded : Icons.lock_outline_rounded,
                size: 21,
              ),
              suffixIcon: start && !p.private
                  ? ValueListenableBuilder(
                      valueListenable: address,
                      builder: (_, value, _) => IconButton(
                        tooltip: value.text.isEmpty ? 'Voice search' : 'Search',
                        icon: Icon(
                          value.text.isEmpty
                              ? Icons.mic_none_rounded
                              : Icons.arrow_forward_rounded,
                          color: palette.primary,
                        ),
                        onPressed: () async {
                          if (value.text.isNotEmpty) {
                            open(value.text);
                            return;
                          }
                          final text = await native('voice');
                          if (mounted && text is String && text.isNotEmpty) {
                            address.text = text;
                            focus.requestFocus();
                          }
                        },
                      ),
                    )
                  : IconButton(
                      tooltip: start ? 'Search' : 'Reload',
                      icon: Icon(
                        start
                            ? Icons.arrow_forward_rounded
                            : Icons.refresh_rounded,
                        color: palette.primary,
                      ),
                      onPressed: () => start
                          ? open(address.text)
                          : failed
                          ? switchTo(() {})
                          : web?.reload(),
                    ),
            ),
          ),
        ),
        if (below) suggestions(),
      ],
    );
  }

  Widget nav() {
    final options = <String, (IconData, VoidCallback)>{
      'Back': (Icons.arrow_back_rounded, back),
      'Forward': (
        Icons.arrow_forward_rounded,
        () {
          web?.goForward();
        },
      ),
      'Home': (Icons.home_rounded, home),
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
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: palette.surfaceContainerLowest,
          border: Border(
            top: BorderSide(
              color: palette.outlineVariant.withValues(alpha: .45),
            ),
          ),
        ),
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
                  foregroundColor: k == 'Home' && tab.url.isEmpty
                      ? palette.primary
                      : palette.onSurfaceVariant,
                  backgroundColor: k == 'Home' && tab.url.isEmpty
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
                            color: palette.onSurfaceVariant,
                            width: 1.8,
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
                    : Icon(options[k]!.$1, size: 23),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final start = tab.url.isEmpty, top = p.flag('top');
    final bar = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: search(),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) back();
      },
      child: Scaffold(
        bottomNavigationBar: SafeArea(top: false, child: nav()),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (!start && top) bar,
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
              if (!start && !top) bar,
            ],
          ),
        ),
      ),
    );
  }
}
