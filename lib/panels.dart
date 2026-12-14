part of 'main.dart';

extension Panels on BrowserState {
  Future<String?> input(String title, [String text = '', bool notes = false]) {
    var value = text;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLines: notes ? 6 : 1,
          onChanged: (s) => value = s,
          onFieldSubmitted: notes ? null : (s) => Navigator.pop(ctx, s.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<String?> choose(String title, List<String> choices) =>
      showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .78,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                ),
                for (final v in choices)
                  ListTile(title: Text(v), onTap: () => Navigator.pop(ctx, v)),
              ],
            ),
          ),
        ),
      );
  Future<void> panel(
    String title,
    List<Widget> Function(VoidCallback) content,
  ) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (_, refresh) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .82,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  title,
                  style: Theme.of(ctx).textTheme.headlineSmall,
                ),
              ),
              ...content(() {
                changed();
                if (ctx.mounted) refresh(() {});
              }),
            ],
          ),
        ),
      ),
    ),
  );
  Widget toggle(
    String k,
    String title,
    VoidCallback update, [
    bool initial = false,
  ]) => SwitchListTile(
    title: Text(title),
    value: p.flag(k, initial),
    onChanged: (x) {
      p.data[k] = x;
      update();
    },
  );
  Widget option(
    String key,
    String title,
    List<String> values,
    VoidCallback update, [
    String? fallback,
  ]) => ListTile(
    title: Text(title),
    subtitle: Text(p.data[key] ?? fallback ?? values.first),
    trailing: const Icon(Icons.chevron_right),
    onTap: () async {
      final value = await choose(title, values);
      if (value == null) return;
      p.data[key] = value;
      update();
      widget.retheme();
    },
  );
  void settings() => panel(
    'Settings',
    (update) => [
      option(
        'theme',
        'Theme',
        ['System', 'Light', 'Dark', 'AMOLED'],
        update,
        p.private ? 'Dark' : 'System',
      ),
      fontEntry(update),
      ListTile(
        leading: const Icon(Icons.tune_rounded),
        title: const Text('Browsing controls'),
        onTap: controls,
      ),
      ListTile(title: const Text('Customize homepage'), onTap: customize),
      if (!p.private) ...[
        ListTile(
          title: const Text('Profiles'),
          subtitle: Text(p.displayName),
          onTap: profiles,
        ),
        ListTile(
          title: const Text('Setup guide'),
          onTap: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            timer?.cancel();
            save();
            p.needsSetup = true;
            widget.retheme();
          },
        ),
        option('performance', 'Performance', [
          'Balanced',
          'Efficient',
          'Performance',
        ], update),
      ],
      option('layout', 'Tab layout', ['Grid', 'List', 'Stacked'], update),
      option('engine', 'Search engine', engines.keys.toList(), update),
      option('nav', 'Second navigation button', [
        'Forward',
        'Bookmarks',
        'New tab',
        'Split view',
      ], update),
      if (!p.private)
        toggle('restore', 'Restore tabs on startup', update, true),
      ListTile(title: const Text('Privacy and permissions'), onTap: privacy),
      ListTile(title: const Text('Share a file'), onTap: () => native('file')),
      if (!p.private) ...[
        ListTile(
          leading: const Icon(Icons.folder_copy_outlined),
          title: const Text('Bookmarks and history backup'),
          onTap: backup,
        ),
        SwitchListTile(
          title: const Text('Automatic updates'),
          subtitle: const Text(
            'Check GitHub every 6 hours while open. Download on unmetered networks. Android may ask for approval.',
          ),
          value: p.flag('autoUpdate', true),
          onChanged: (v) {
            p.data['autoUpdate'] = v;
            update();
          },
        ),
        ListTile(
          leading: const Icon(Icons.system_update_rounded),
          title: const Text('Check for updates'),
          onTap: updates,
        ),
      ],
      ListTile(
        leading: const Icon(Icons.auto_awesome_outlined),
        title: const Text('What’s new'),
        trailing: const Text(releaseVersion),
        onTap: whatsNew,
      ),
      ListTile(
        title: const Text('About Adaptation'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          final version = await native('version');
          if (!mounted) return;
          showAboutDialog(
            context: context,
            applicationName: 'Adaptation',
            applicationVersion: version ?? releaseVersion,
            applicationIcon: const CustomPaint(
              size: Size.square(44),
              painter: Mark(),
            ),
            children: [const Text('Explore without limits.')],
          );
        },
      ),
    ],
  );
  void customize() => panel(
    'Customize homepage',
    (update) => [
      option('mode', 'Homepage mode', modes, update),
      fontEntry(update),
      ListTile(title: const Text('Wallpaper and colors'), onTap: wallpaper),
      toggle('showWall', 'Show wallpaper above search', update),
      if (p.mode == 'Custom')
        for (final k in ['shortcuts', 'privacy', 'notes', 'tasks', 'recent'])
          toggle('show_$k', k[0].toUpperCase() + k.substring(1), update, true),
      if (!p.private && (p.mode == 'Discover' || p.mode == 'Custom'))
        SwitchListTile(
          title: const Text('BBC World News'),
          subtitle: const Text('Headlines and images from BBC News'),
          value: p.flag('news'),
          onChanged: (x) {
            news = null;
            p.data['news'] = x;
            update();
          },
        ),
      const ListTile(
        subtitle: Text('Long press a shortcut on the homepage to remove it.'),
      ),
    ],
  );
  Future<void> wallpaper() async {
    final name = await choose('Wallpaper', [
      ...wallpapers,
      if (!p.private) 'Choose photo',
    ]);
    if (name == null) return;
    if (name == 'Choose photo') {
      final result = await native('picture');
      if (result == null) return;
      p.data['photo'] = result[0];
      await FileImage(File(result[0])).evict();
      p.data['seed'] = result[1];
      p.data['wall'] = 0;
    } else {
      p.data.remove('photo');
      p.data['wall'] = wallpapers.indexOf(name);
      p.data['seed'] = colors[wallpapers.indexOf(name)];
    }
    p.data['showWall'] = true;
    changed(true);
  }

  void privacy() => panel(
    'Privacy overview',
    (update) => [
      ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: Text('$total blocked requests'),
        subtitle: const Text(
          'Counts intercepted requests only. Some ads and trackers can still load.',
        ),
      ),
      toggle('block', 'Block known trackers and ad hosts', update, true),
      if (!p.private)
        SwitchListTile(
          title: const Text('Auto-delete browsing data'),
          subtitle: const Text(
            'Stop saving tabs and history. Clear cookies, WebView storage and cache at next startup.',
          ),
          value: p.flag('erase'),
          onChanged: (x) {
            p.data['erase'] = x;
            if (x) p.list('history').clear();
            update();
          },
        ),
      ListTile(
        title: const Text('Clear browsing data now'),
        onTap: () async {
          if (await choose(
                'Close tabs and clear history, cookies and storage?',
                ['Clear', 'Cancel'],
              ) !=
              'Clear')
            return;
          switchTo(() {
            p.tabs
              ..clear()
              ..add(PageTab());
            p.index = 0;
            p.list('history').clear();
            p.map('counts').clear();
            p.map('permissions').clear();
          });
          await WidgetsBinding.instance.endOfFrame;
          await clearWeb();
          update();
        },
      ),
      const ListTile(
        title: Text('Site permissions'),
        subtitle: Text(
          'Camera and microphone require Android approval. Tap a decision to reset it, then reload the page.',
        ),
      ),
      for (final e in p.map('permissions').entries)
        ListTile(
          title: Text(e.key),
          subtitle: Text(e.value),
          trailing: const Icon(Icons.close),
          onTap: () {
            p.map('permissions').remove(e.key);
            update();
          },
        ),
      for (final e in p.map('counts').entries)
        ListTile(title: Text(e.key), trailing: Text('${e.value}')),
    ],
  );
  void library(String title) => panel(title, (update) {
    final rows = p.list(title.toLowerCase());
    return [
      if (title == 'Bookmarks')
        ListTile(
          title: const Text('Import shared links'),
          onTap: () async {
            final raw = await input('Paste one HTTPS link per line', '', true);
            if (raw == null) return;
            for (final line in raw.split('\n').take(500)) {
              final url = line.trim();
              if (secure(url) && !rows.contains(url)) rows.add(url);
            }
            update();
          },
        ),
      if (title == 'Bookmarks' && rows.isNotEmpty)
        ListTile(
          title: const Text('Share bookmark list'),
          onTap: () => native('share', rows.join('\n')),
        ),
      if (rows.isEmpty) const ListTile(title: Text('Nothing here yet')),
      for (final s in rows)
        ListTile(
          title: Text(s, maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: () {
            Navigator.pop(context);
            open(s);
          },
          trailing: IconButton(
            onPressed: () {
              rows.remove(s);
              update();
            },
            icon: const Icon(Icons.close),
          ),
        ),
    ];
  });
  void grid() => panel(
    'Tabs',
    (update) => [
      SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
            value: 'Grid',
            label: Text('Grid'),
            icon: Icon(Icons.grid_view_rounded),
          ),
          ButtonSegment(
            value: 'List',
            label: Text('List'),
            icon: Icon(Icons.view_list_outlined),
          ),
          ButtonSegment(
            value: 'Stacked',
            label: Text('Stacked'),
            icon: Icon(Icons.layers_outlined),
          ),
        ],
        selected: {p.data['layout'] ?? 'Grid'},
        onSelectionChanged: (v) {
          p.data['layout'] = v.first;
          update();
        },
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              switchTo(() => p.add());
            },
            icon: const Icon(Icons.add),
            label: const Text('New tab'),
          ),
          if (!p.private)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                native('openPrivate');
              },
              child: const Text('Private window'),
            ),
        ],
      ),
      ...suggestions(update),
      for (final group in p.tabs.map((t) => t.group).toSet()) ...[
        ListTile(title: Text(group)),
        switcher(p.tabs.where((e) => e.group == group).toList(), update),
      ],
    ],
  );
  Future<void> menu() async {
    final choice = await choose('Browse', [
      'New tab',
      if (!p.private) 'Private window',
      if (tab.url.isNotEmpty) ...[
        companion == null ? 'Split view' : 'Exit split view',
        'Bookmark page',
        'Share page',
        if (!p.private) 'Share article for analysis',
        'Find in page',
        'Reader',
        tab.desktop ? 'Mobile site' : 'Desktop site',
      ],
      'Bookmarks',
      if (!p.private) 'History',
      'Downloads',
      'Privacy',
      'Settings',
    ]);
    if (choice != null) recordUse(choice);
    switch (choice) {
      case 'Split view':
      case 'Exit split view':
        await splitPrompt();
      case 'New tab':
        switchTo(() => p.add());
      case 'Private window':
        await native('openPrivate');
      case 'Bookmarks':
      case 'History':
        library(choice!);
      case 'Bookmark page':
        final b = p.list('bookmarks');
        if (!b.contains(tab.url)) b.insert(0, tab.url);
        changed();
        toast('Bookmarked');
      case 'Share page':
        await native('share', tab.url);
      case 'Share article for analysis':
        final current = web;
        if (current == null) return;
        final excerpt = await current.evaluateJavascript(
          source:
              "(document.querySelector('article,main')||document.body).innerText.slice(0,12000)",
        );
        if (excerpt is! String || excerpt.isEmpty || current != web) return;
        final reviewed = await input('Review before sharing', excerpt, true);
        if (reviewed != null && reviewed.isNotEmpty)
          await native('share', reviewed);
      case 'Find in page':
        finding = true;
        changed();
      case 'Reader':
        final text = await web?.evaluateJavascript(
          source:
              "(document.querySelector('article,main')||document.body).innerText.slice(0,200000)",
        );
        if (text is! String || text.isEmpty) {
          toast('No readable text found');
          return;
        }
        double size = 19;
        panel(
          'Reader',
          (update) => [
            Slider(
              value: size,
              min: 14,
              max: 32,
              onChanged: (v) {
                size = v;
                update();
              },
            ),
            SelectableText(
              text,
              style: TextStyle(
                fontSize: size,
                height: 1.6,
                fontFamily: 'serif',
              ),
            ),
          ],
        );
      case 'Mobile site':
      case 'Desktop site':
        switchTo(() => tab.desktop = !tab.desktop);
      case 'Downloads':
        if (p.private) {
          sessionDownloads();
        } else {
          await native('downloads');
        }
      case 'Settings':
        settings();
      case 'Privacy':
        privacy();
    }
  }

  Future<void> backup() async {
    final action = await choose('Bookmarks and history · plain text file', [
      'Save a private copy',
      'Merge from file',
    ]);
    if (action == null || p.private) return;
    if (action == 'Save a private copy') {
      final done = await native(
        'backup',
        jsonEncode({
          for (final key in ['bookmarks', 'history']) key: p.list(key),
        }),
      );
      if (done == true) toast('Backup saved');
      return;
    }
    final raw = await native('restore');
    if (raw is! String) return;
    try {
      final data = jsonDecode(raw) as Map;
      final imported = {
        for (final k in ['bookmarks', 'history'])
          k: (data[k] as List).whereType<String>().where(secure).toList(),
      };
      for (final k in imported.keys) {
        if (k == 'history' && p.flag('erase')) continue;
        p.data[k] = {
          ...p.list(k),
          ...imported[k]!,
        }.take(k == 'history' ? 500 : 10000).toList();
      }
      changed();
      toast('Links merged');
    } catch (_) {
      toast('Invalid backup file');
    }
  }

  Future<void> updates({bool automatic = false}) async {
    if (updating || p.private) return;
    updating = true;
    try {
      final version = await device.invokeMethod<String>('version');
      if (version == null) return;
      if (automatic) {
        p.data['lastCheck'] = DateTime.now().millisecondsSinceEpoch;
        save();
      }
      final release = await latest();
      if (!mounted || !foreground || automatic && !p.flag('autoUpdate', true))
        return;
      final tag = release['tag_name'];
      if (release['draft'] != false || release['prerelease'] != false) return;
      p.data['lastCheck'] = DateTime.now().millisecondsSinceEpoch;
      save();
      if (!newer(tag, version)) {
        if (!automatic) toast('Already up to date');
        return;
      }
      if (automatic && !p.mayDownloadUpdate) {
        toast('Update $tag available in Settings');
        return;
      }
      if (!automatic &&
          await choose('$tag\n${release['body'] ?? ''}', [
                'Update now',
                'Later',
              ]) !=
              'Update now')
        return;
      if (!mounted || !foreground) return;
      if (await device.invokeMethod<bool>('canInstall') != true) {
        if (!mounted || !foreground) return;
        final result = await choose(
          'Adaptation $tag is available. Android needs permission to install updates from this app. After allowing it, tap Check for updates.',
          ['Open Android settings', 'Later'],
        );
        if (result == 'Open Android settings') await native('installSettings');
        return;
      }
      if (!mounted || !foreground || automatic && !p.mayDownloadUpdate) return;
      toast('Downloading and verifying $tag');
      await verifiedDownload(
        release,
        canInstall: () =>
            mounted && foreground && (!automatic || p.mayDownloadUpdate),
      );
    } catch (_) {
      if (!automatic) toast('Update unavailable or verification failed.');
    } finally {
      updating = false;
    }
  }
}
