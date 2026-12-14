part of 'main.dart';

extension Spaces on BrowserState {
  Future<void> profiles() async {
    if (p.private) return;
    final info = await native('profiles');
    if (!mounted || info is! List) return;
    final active = info[0] as int;
    final names = List<String>.from(info[1]);
    Future<void> select(int index) async {
      timer?.cancel();
      save();
      await native('switchProfile', index.toString());
    }

    panel(
      'Profiles',
      (update) => [
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Each profile keeps separate tabs, bookmarks, history, preferences and website sign-ins on this device.',
          ),
        ),
        for (int i = 0; i < names.length; i++)
          ListTile(
            leading: CircleAvatar(
              child: Text(names[i].characters.first.toUpperCase()),
            ),
            title: Text(names[i], overflow: TextOverflow.ellipsis),
            subtitle: i == active ? const Text('Current profile') : null,
            trailing: i == active
                ? IconButton(
                    tooltip: 'Rename profile',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      final name = await input('Rename profile', names[i]);
                      if (name == null || name == names[i]) return;
                      if (!validName(name, names)) return;
                      if (await native('renameProfile', name) != null) {
                        names[i] = name;
                        p.displayName = name;
                        update();
                      }
                    },
                  )
                : const Icon(Icons.chevron_right_rounded),
            onTap: i == active ? null : () => select(i),
          ),
        if (names.length < 5)
          ListTile(
            leading: const Icon(Icons.person_add_alt_1_rounded),
            title: const Text('Create profile'),
            onTap: () async {
              final name = await input('New profile name');
              if (name == null || !validName(name, names)) return;
              final created = await native('newProfile', name);
              if (created is List)
                await select((created[1] as List).length - 1);
            },
          )
        else
          const ListTile(subtitle: Text('All five profile spaces are in use.')),
      ],
    );
  }

  bool validName(String name, List<String> names) {
    if (name.isEmpty ||
        name.length > 36 ||
        names.any((n) => n.toLowerCase() == name.toLowerCase())) {
      toast('Choose a unique name of 1–36 characters');
      return false;
    }
    return true;
  }
}

class FirstSetup extends StatefulWidget {
  const FirstSetup(this.profile, this.refresh, {super.key});
  final Profile profile;
  final VoidCallback refresh;
  @override
  State<FirstSetup> createState() => _FirstSetupState();
}

class _FirstSetupState extends State<FirstSetup> {
  Profile get p => widget.profile;
  Map<String, dynamic> get d => p.data;
  int step = 0;
  List<int> hardware = [];
  bool busy = false;
  BrowserImport? staged;
  String? message;
  static const titles = [
    'Welcome to Adaptation',
    'Make it yours',
    'Choose your privacy level',
    'Optimize your device',
    'Import browser data',
  ];
  static const notes = [
    'Your browser, your space. No account required.',
    'Preview a look and choose how your tabs appear.',
    'HTTPS stays on for every level. You can change these choices later.',
    'This check runs on your device. Hardware details stay here.',
    'Bring your bookmarks along or start fresh. This step is optional.',
  ];
  @override
  void initState() {
    super.initState();
    detect();
  }

  Future<void> detect() async {
    try {
      final info = await device.invokeListMethod<int>('hardware');
      if (mounted && info != null && info.length == 3) {
        setState(() {
          hardware = info;
          d.putIfAbsent('performance', () => suggestedMode(info));
        });
      }
    } on PlatformException {
      /* Balanced is the offline fallback. */
    }
  }

  void change(String key, dynamic value) {
    setState(() => d[key] = value);
    widget.refresh();
  }

  Widget choices(
    String label,
    String key,
    List<String> values, {
    String? fallback,
  }) {
    final current = d[key] ?? fallback ?? values.first;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final value in values)
                ChoiceChip(
                  label: Text(value),
                  selected: value == current,
                  onSelected: (_) => change(key, value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget tile(IconData icon, String title, String description) => Card.filled(
    margin: const EdgeInsets.only(top: 12),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text(description),
    ),
  );
  Future<void> pick() async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final raw = await device.invokeMethod<String>('importData');
      if (raw != null) staged = BrowserImport(raw);
    } catch (_) {
      message =
          'Choose a supported HTML or JSON export up to 8 million characters.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finish({bool skip = false}) async {
    if (busy) return;
    setState(() => busy = true);
    if (!skip) staged?.merge(p);
    d['setupComplete'] = true;
    try {
      await device.invokeMethod('save', p.encode());
      if (!mounted) return;
      p.needsSetup = false;
      widget.refresh();
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          message = 'Could not save setup. Please retry.';
        });
    }
  }

  List<Widget> page() {
    switch (step) {
      case 0:
        return [
          tile(
            Icons.person_outline_rounded,
            p.displayName,
            'Bookmarks, settings and browsing history stay in this local profile.',
          ),
          tile(
            Icons.shield_outlined,
            'Private by design',
            'Known trackers are blocked by default. Websites and your network can still see connections.',
          ),
          tile(
            Icons.visibility_off_outlined,
            'Incognito',
            'Use a separate temporary session without adding to your history.',
          ),
        ];
      case 1:
        return [
          if (p.flag('showWall')) Landscape(d['wall'] ?? 0, d['photo']),
          const Text('Wallpaper'),
          Wrap(
            spacing: 6,
            children: [
              for (final value in ['None', ...wallpapers])
                ChoiceChip(
                  label: Text(value),
                  selected: p.flag('showWall')
                      ? d['photo'] == null &&
                            wallpapers.indexOf(value) == d['wall']
                      : value == 'None',
                  onSelected: (_) {
                    d.remove('photo');
                    d['wall'] = value == 'None' ? 0 : wallpapers.indexOf(value);
                    change('showWall', value != 'None');
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Text('Accent color'),
          Wrap(
            children: [
              for (int i = 0; i < colors.length; i++)
                IconButton(
                  tooltip: [
                    'Blue',
                    'Ocean',
                    'Violet',
                    'Forest',
                    'Sunset',
                    'Teal',
                  ][i],
                  icon: CircleAvatar(
                    radius: 16,
                    backgroundColor: Color(colors[i]),
                    child: (d['seed'] ?? colors.first) == colors[i]
                        ? const Icon(Icons.check, size: 18, color: Colors.white)
                        : null,
                  ),
                  onPressed: () => change('seed', colors[i]),
                ),
            ],
          ),
          choices('Theme', 'theme', ['System', 'Light', 'Dark', 'AMOLED']),
          choices('Tab layout', 'layout', ['Grid', 'List', 'Stacked']),
        ];
      case 2:
        final level = d['privacyLevel'] ?? 'Balanced';
        return [
          for (final item in const {
            'Standard':
                'Allow third-party cookies and known tracker hosts for site compatibility.',
            'Balanced': 'Block known trackers and third-party cookies.',
            'Maximum': 'Also deny camera and microphone requests.',
            'Custom': 'Choose each control individually.',
          }.entries)
            Card(
              color: level == item.key
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              child: ListTile(
                title: Text(item.key),
                subtitle: Text(item.value),
                trailing: Icon(
                  level == item.key
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                ),
                onTap: () => setState(() => applyProtection(p, item.key)),
              ),
            ),
          if (level == 'Custom')
            for (final entry in const {
              'block': 'Block known trackers',
              'thirdPartyBlocked': 'Block third-party cookies',
              'deny': 'Deny camera and microphone',
            }.entries)
              SwitchListTile(
                title: Text(entry.value),
                value: p.flag(entry.key, entry.key != 'deny'),
                onChanged: (v) => change(entry.key, v),
              ),
        ];
      case 3:
        return [
          tile(
            Icons.memory_rounded,
            'Available RAM',
            hardware.isEmpty
                ? 'Unavailable'
                : '${(hardware[0] / 1024).toStringAsFixed(1)} GB',
          ),
          tile(
            Icons.developer_board_rounded,
            'Logical processors',
            hardware.isEmpty ? 'Unavailable' : '${hardware[1]}',
          ),
          choices('Recommended · ${suggestedMode(hardware)}', 'performance', [
            'Efficient',
            'Balanced',
            'Performance',
          ], fallback: suggestedMode(hardware)),
          const SizedBox(height: 12),
          const Text(
            'Efficient reduces image caching and disables WebView caching. Balanced and Performance allow larger image caches.',
          ),
        ];
      default:
        return [
          tile(
            Icons.bookmarks_outlined,
            'Bookmarks',
            'Choose a Chrome, Edge or Firefox HTML bookmark export, or a supported JSON file. Only HTTPS links are imported.',
          ),
          tile(
            Icons.tune_rounded,
            'Supported settings',
            'Recognized search engine and theme preferences from JSON. No passwords or cookies.',
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: busy ? null : pick,
            icon: const Icon(Icons.folder_open_rounded),
            label: const Text('Choose file'),
          ),
          if (staged != null) ...[
            Text(
              '${staged!.bookmarks.length} bookmarks · ${staged!.settings.values.join(" · ")}',
            ),
            TextButton(
              onPressed: () => setState(() => staged = null),
              child: const Text('Remove import'),
            ),
          ],
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const CustomPaint(size: Size.square(32), painter: Mark()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Step ${step + 1} of 5',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      if (step == 0)
                        TextButton(
                          onPressed: busy ? null : () => finish(skip: true),
                          child: const Text('Skip setup'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (step + 1) / 5,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(step),
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            titles[step],
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            notes[step],
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 18),
                          ...page(),
                          if (message != null)
                            Text(
                              message!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      if (step > 0)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  step--;
                                  message = null;
                                }),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                      Expanded(
                        child: FilledButton(
                          onPressed: busy
                              ? null
                              : () {
                                  if (step == 4) {
                                    finish();
                                  } else {
                                    setState(() => step++);
                                  }
                                },
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52),
                          ),
                          child: Text(
                            step == 4
                                ? (staged == null
                                      ? 'Start browsing'
                                      : 'Import and start')
                                : 'Continue',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
