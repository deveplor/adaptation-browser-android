part of 'main.dart';

final privateGuard = GlobalKey<_PrivateGuardState>();

class PrivateGuard extends StatefulWidget {
  const PrivateGuard({required this.child, super.key});
  final Widget child;
  @override
  State<PrivateGuard> createState() => _PrivateGuardState();
}

class _PrivateGuardState extends State<PrivateGuard>
    with WidgetsBindingObserver {
  Timer? timer;
  final files = <String, Uint8List>{};
  bool fetching = false;
  int minutes = 5;
  bool covered = false, closeIdle = false;
  String? digest;
  final salt = List.generate(24, (_) => Random.secure().nextInt(256));
  int failures = 0;
  DateTime? retry;
  String? error;
  final code = TextEditingController();
  DateTime touched = DateTime.now();
  String hash(String pin) =>
      sha256.convert([...salt, ...utf8.encode(pin)]).toString();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    touch();
  }

  void touch() {
    if (covered) return;
    touched = DateTime.now();
    timer?.cancel();
    timer = Timer(Duration(minutes: minutes), idle);
  }

  void idle() {
    if (closeIdle) device.invokeMethod('exit');
    cover();
  }

  void cover() {
    if (!mounted || covered) return;
    timer?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => covered = true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !covered &&
        DateTime.now().difference(touched).inMinutes >= minutes)
      idle();
    if (state == AppLifecycleState.paused && digest != null && !closeIdle)
      cover();
  }

  void unlock() {
    if (retry != null && retry!.isAfter(DateTime.now())) return;
    if (digest != null && digest != hash(code.text)) {
      code.clear();
      failures++;
      if (failures % 5 == 0)
        retry = DateTime.now().add(const Duration(seconds: 30));
      setState(
        () => error = failures % 5 == 0 ? 'Wait 30 seconds' : 'Incorrect PIN',
      );
      return;
    }
    code.clear();
    failures = 0;
    error = null;
    setState(() => covered = false);
    touch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => touch(),
    onPointerMove: (_) => touch(),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: covered,
          child: ExcludeFocus(excluding: covered, child: widget.child),
        ),
        if (covered)
          Overlay.wrap(
            child: Scaffold(
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      children: [
                        const Icon(Icons.lock_outline_rounded, size: 44),
                        const SizedBox(height: 16),
                        const Text('Private session covered'),
                        if (digest != null)
                          TextField(
                            controller: code,
                            obscureText: true,
                            enableSuggestions: false,
                            autocorrect: false,
                            onSubmitted: (_) => unlock(),
                            decoration: InputDecoration(
                              hintText: 'Session PIN',
                              errorText: error,
                            ),
                          ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: unlock,
                          child: Text(digest == null ? 'Resume' : 'Unlock'),
                        ),
                        TextButton(
                          onPressed: () => device.invokeMethod('exit'),
                          child: const Text('Close private session'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

extension PrivateTools on BrowserState {
  Future<void> keepTemporary(String url) async {
    final guard = privateGuard.currentState!;
    if (guard.fetching || p.data['route'] != null) return;
    guard.fetching = true;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final bytes = BytesBuilder();
      final used = guard.files.values.fold<int>(0, (a, b) => a + b.length);
      await for (final chunk in (await fetch(
        client,
        url,
      )).timeout(const Duration(seconds: 20))) {
        if (used + bytes.length + chunk.length > 16 * 1024 * 1024)
          throw const FormatException();
        bytes.add(chunk);
      }
      guard.files[url] = bytes.takeBytes();
      toast('Saved in memory until this session ends');
    } catch (_) {
      toast('Download failed or session limit exceeded');
    } finally {
      guard.fetching = false;
      client.close(force: true);
    }
  }

  void sessionDownloads() {
    final files = privateGuard.currentState!.files;
    panel(
      'Private downloads',
      (update) => [
        const ListTile(
          subtitle: Text(
            '16 MB total in memory. Exported files remain after closing.',
          ),
        ),
        for (final entry in files.entries)
          ListTile(
            title: Text(
              entry.key,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('${entry.value.length} bytes'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                files.remove(entry.key);
                update();
              },
            ),
            onTap: () async {
              if (await choose('Save a permanent copy?', ['Save', 'Cancel']) ==
                  'Save') {
                await native('saveCopy', base64Encode(entry.value));
              }
            },
          ),
        ListTile(
          title: const Text('Android Downloads'),
          onTap: () => native('downloads'),
        ),
      ],
    );
  }

  Future<void> setPin() async {
    final guard = privateGuard.currentState!;
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String pin = '';
        return AlertDialog(
          title: const Text('Create a session PIN'),
          content: TextField(
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              hintText: 'At least six characters',
            ),
            onChanged: (s) => pin = s,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, pin),
              child: const Text('Set PIN'),
            ),
          ],
        );
      },
    );
    if (value == null) return;
    if (value.trim().length < 6) {
      toast('Use at least six characters');
      return;
    }
    guard.digest = guard.hash(value);
    guard.touch();
  }

  Future<void> route(VoidCallback update) async {
    if (!await WebViewFeature.isFeatureSupported(
      WebViewFeature.PROXY_OVERRIDE,
    )) {
      toast('Proxy override unavailable in this WebView');
      return;
    }
    if (p.tabs.any((t) => t.url.isNotEmpty) || p.flag('visited')) {
      toast('Choose a route before browsing in a fresh private window');
      return;
    }
    final choice = await choose('WebView only · requires a running proxy', [
      'Local Tor · 127.0.0.1:9050',
      'Custom SOCKS',
    ]);
    if (choice == null) return;
    final address = choice == 'Custom SOCKS'
        ? await input('SOCKS server IP and port', '127.0.0.1:9050')
        : '127.0.0.1:9050';
    if (address == null) return;
    final parts = address.split(':');
    final port = int.tryParse(parts.last) ?? 0;
    if (parts.length != 2 ||
        InternetAddress.tryParse(parts.first) == null ||
        port < 1 ||
        port > 65535) {
      toast('Enter IPv4 and port');
      return;
    }
    p.data['route'] = 'Connecting';
    update();
    try {
      await ProxyController.instance().setProxyOverride(
        settings: ProxySettings(
          proxyRules: [ProxyRule(url: 'socks://$address')],
          bypassRules: ['<-loopback>'],
        ),
      );
      p.data['route'] = address;
    } catch (_) {
      p.data['route'] = 'Failed';
    }
    update();
  }

  void protection() {
    final guard = privateGuard.currentState!;
    panel(
      'Protection',
      (update) => [
        const ListTile(
          leading: Icon(Icons.shield_outlined),
          title: Text('Private window'),
          subtitle: Text(
            'Separate WebView storage · no saved history · Android screen capture protection. Websites and your network can still identify you.',
          ),
        ),
        ListTile(
          title: const Text('WebView proxy'),
          subtitle: Text(p.data['route'] ?? 'Direct · WebView traffic only'),
          onTap: p.data['route'] == null ? () => route(update) : null,
        ),
        const ListTile(
          subtitle: Text(
            'No bundled Tor or VPN. DNS and real-time calls may use the device network. Downloads are disabled with a proxy.',
          ),
        ),
        ListTile(
          title: const Text('Idle timeout'),
          subtitle: Text('${guard.minutes} minutes'),
          onTap: () async {
            final v = await choose('Idle timeout in minutes', [
              '1',
              '5',
              '10',
              '15',
              '30',
            ]);
            if (v != null) {
              guard.minutes = int.parse(v);
              guard.touch();
              update();
            }
          },
        ),
        SwitchListTile(
          title: const Text('Close session on idle'),
          subtitle: const Text('Otherwise cover the browser'),
          value: guard.closeIdle,
          onChanged: (v) {
            guard.closeIdle = v;
            guard.touch();
            update();
          },
        ),
        ListTile(
          title: Text(
            guard.digest == null ? 'Set session PIN' : 'Session PIN active',
          ),
          subtitle: const Text('Without a PIN, anyone can dismiss the cover.'),
          onTap: guard.digest == null
              ? () async {
                  await setPin();
                  update();
                }
              : null,
        ),
        toggle('block', 'Block known trackers', update, true),
        toggle('deny', 'Deny camera and microphone requests', update, true),
        toggle('noScript', 'Disable JavaScript on next page', update),
        toggle('letterbox', 'Use a rounded viewport size', update),
        ListTile(title: const Text('Privacy dashboard'), onTap: privacy),
      ],
    );
  }
}
