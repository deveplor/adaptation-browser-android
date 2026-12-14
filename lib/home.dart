part of 'main.dart';

class Mark extends CustomPainter {
  const Mark();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 24, s.height / 24);
    c.drawPath(
      Path()
        ..moveTo(1, 21)
        ..lineTo(10, 3)
        ..lineTo(14, 3)
        ..lineTo(23, 21)
        ..lineTo(17, 21)
        ..lineTo(12, 10)
        ..lineTo(7, 21)
        ..close(),
      Paint()..color = const Color(0xff526afa),
    );
    c.drawPath(
      Path()
        ..moveTo(9, 21)
        ..lineTo(12, 15)
        ..lineTo(15, 21)
        ..close(),
      Paint()..color = const Color(0xff45bb98),
    );
  }

  @override
  bool shouldRepaint(Mark old) => false;
}

extension Home on BrowserState {
  int get total =>
      p.map('counts').values.fold<int>(0, (a, b) => a + (b as int));
  Widget homepage() {
    final family = homeFamily(p);
    if (family == null) return homeContent();
    final theme = Theme.of(context);
    final text = theme.textTheme.apply(fontFamily: family);
    return Theme(
      data: theme.copyWith(
        textTheme: text,
        primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: family),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontFamily: family),
        child: Builder(builder: (ctx) => homeContent()),
      ),
    );
  }

  Widget homeContent() {
    final hour = DateTime.now().hour;
    final greeting = hour >= 17 ? 'Good evening.' : 'Welcome back.';
    final mode = p.mode;
    final discover = mode == 'Discover';
    final minimal = mode == 'Minimal';
    final branded = minimal || discover;
    bool show(String name) => mode == 'Custom'
        ? p.flag('show_$name', true)
        : name == 'shortcuts' || name == 'privacy' || mode == 'Productivity';
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        key: PageStorageKey(mode),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 610),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: minimal
                      ? (box.maxHeight - 18).clamp(0.0, double.infinity)
                      : 0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Privacy',
                          onPressed: privacy,
                          icon: Icon(
                            Icons.shield_outlined,
                            color: palette.primary,
                            size: 21,
                          ),
                        ),
                        if (!p.private)
                          IconButton(
                            tooltip: 'Profiles',
                            onPressed: profiles,
                            icon: CircleAvatar(
                              radius: 15,
                              backgroundColor: palette.primaryContainer,
                              child: Text(
                                p.displayName.characters.first.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Customize',
                          onPressed: customize,
                          icon: Icon(
                            Icons.auto_awesome_rounded,
                            color: palette.primary,
                            size: 21,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: settings,
                          icon: const Icon(Icons.settings_rounded, size: 21),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        if (!minimal)
                          SizedBox(
                            height: (box.maxHeight * (discover ? .12 : .04))
                                .clamp(8, 96),
                          ),
                        if (branded && !p.flag("showWall"))
                          const CustomPaint(
                            size: Size.square(64),
                            painter: Mark(),
                          )
                        else
                          GestureDetector(
                            onTap: wallpaper,
                            child: Landscape(
                              p.data['wall'] ?? 0,
                              p.data['photo'],
                            ),
                          ),
                        SizedBox(height: branded ? 10 : 22),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            branded ? 'Adaptation' : greeting,
                            style: TextStyle(
                              fontFamily: homeFamily(p),
                              fontSize: 44,
                              letterSpacing: homeFamily(p) == null ? -1.9 : 0,
                              height: 1.42,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                branded
                                    ? 'Explore without limits.'
                                    : 'Your web, your way.',
                                style: TextStyle(
                                  color: palette.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        homeSearch(),
                        const SizedBox(height: 20),
                        if (show('shortcuts'))
                          Wrap(
                            spacing: 8,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final entry in p.map('shortcuts').entries)
                                shortcut(entry.key, entry.value),
                              shortcut('Add', null),
                            ],
                          ),
                      ],
                    ),
                    if (minimal)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: TextButton.icon(
                          onPressed: privacy,
                          icon: Icon(
                            Icons.verified_user_outlined,
                            size: 16,
                            color: palette.primary,
                          ),
                          label: Text(
                            'Private by design',
                            style: TextStyle(
                              color: palette.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    if (discover && !p.private) ...[
                      const Divider(height: 40),
                      Row(
                        children: [
                          Text(
                            'Discover',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontFamily: homeFamily(p)),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Discover settings',
                            onPressed: customize,
                            icon: const Icon(Icons.tune_rounded, size: 20),
                          ),
                        ],
                      ),
                      if (!p.flag('news'))
                        Card.filled(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'BBC World News',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 19,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Show BBC News stories and images when you open Discover.',
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  icon: const Icon(Icons.newspaper_rounded),
                                  label: const Text('Enable news'),
                                  onPressed: () {
                                    p.data['news'] = true;
                                    news = null;
                                    changed();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    if (!branded && show('privacy'))
                      Padding(
                        padding: const EdgeInsets.only(top: 22),
                        child: Material(
                          color: palette.primaryContainer.withValues(
                            alpha: .52,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 19,
                              vertical: 7,
                            ),
                            leading: Icon(
                              Icons.verified_user_outlined,
                              color: palette.primary,
                            ),
                            title: const Text(
                              'Privacy overview',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('$total blocked requests'),
                            onTap: privacy,
                          ),
                        ),
                      ),
                    if (mode == 'Student') ...[
                      SwitchListTile(
                        title: const Text('Focus mode'),
                        subtitle: const Text(
                          'Limit social and video distractions',
                        ),
                        value: p.flag('focus'),
                        onChanged: (x) {
                          p.data['focus'] = x;
                          changed();
                        },
                      ),
                      ...links({
                        'Khan Academy': 'https://www.khanacademy.org',
                        'Google Scholar': 'https://scholar.google.com',
                        'Wikipedia': 'https://www.wikipedia.org',
                      }),
                    ],
                    if (mode == 'Developer')
                      ...links({
                        'Flutter docs': 'https://docs.flutter.dev',
                        'MDN Web Docs': 'https://developer.mozilla.org',
                        'Stack Overflow': 'https://stackoverflow.com',
                      }),
                    if (show('notes'))
                      ListTile(
                        leading: const Icon(Icons.edit_note),
                        title: const Text('Notes'),
                        subtitle: Text(
                          p.data['note'] ?? 'Tap to write',
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () async {
                          final v = await input(
                            'Notes',
                            p.data['note'] ?? '',
                            true,
                          );
                          if (v != null) {
                            p.data['note'] = v;
                            changed();
                          }
                        },
                      ),
                    if (show('tasks')) ...[
                      ListTile(
                        title: const Text('Tasks'),
                        trailing: const Icon(Icons.add),
                        onTap: () async {
                          final v = await input('Add task');
                          if (v != null && v.isNotEmpty) {
                            p.list('tasks').add(v);
                            changed();
                          }
                        },
                      ),
                      for (final t in p.list('tasks'))
                        ListTile(
                          title: Text(t),
                          leading: const Icon(Icons.radio_button_unchecked),
                          onTap: () {
                            p.list('tasks').remove(t);
                            changed();
                          },
                        ),
                    ],
                    if (show('recent') && !p.private) ...[
                      ListTile(
                        title: const Text('Recent websites'),
                        onTap: () => library('History'),
                      ),
                      ...links({
                        for (String s in p.list('history').take(4)) s: s,
                      }),
                    ],
                    if ((mode == 'Discover' || mode == 'Custom') &&
                        p.flag('news') &&
                        !p.private)
                      FutureBuilder<List<Story>>(
                        future: news ??= feed(worldFeed),
                        builder: (_, snapshot) {
                          if (snapshot.connectionState != ConnectionState.done)
                            return const LinearProgressIndicator();
                          final stories = snapshot.data ?? [];
                          return Column(
                            children: [
                              if (stories.isEmpty)
                                Text(
                                  snapshot.hasError
                                      ? 'Feed unavailable'
                                      : 'No readable stories',
                                ),
                              for (final story in stories) storyCard(story),
                              TextButton.icon(
                                onPressed: () {
                                  news = null;
                                  changed();
                                },
                                icon: const Icon(Icons.refresh),
                                label: const Text('Refresh news'),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget storyCard(Story story) {
    final placeholder = Container(
      height: 96,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [palette.primaryContainer, palette.tertiaryContainer],
        ),
      ),
      child: Center(
        child: Icon(Icons.public_rounded, color: palette.primary, size: 42),
      ),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      color: palette.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: InkWell(
        onTap: () => open(story.url),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (story.image != null)
              AspectRatio(
                aspectRatio: 1.95,
                child: Image.network(
                  story.image!,
                  fit: BoxFit.cover,
                  cacheWidth: 800,
                  errorBuilder: (_, _, _) => placeholder,
                ),
              )
            else
              placeholder,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text(
                story.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontFamily: homeFamily(p),
                  fontSize: 20,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 4, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      story.source,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontFamily: homeFamily(p),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Save story',
                    icon: Icon(
                      p.list('bookmarks').contains(story.url)
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                    onPressed: () {
                      final saved = p.list('bookmarks');
                      if (!saved.remove(story.url)) saved.insert(0, story.url);
                      changed();
                    },
                  ),
                  IconButton(
                    tooltip: 'Share story',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => native('share', story.url),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> links(Map<String, String> items) => [
    for (final e in items.entries)
      ListTile(
        title: Text(e.key, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.north_east, size: 17),
        onTap: () => open(e.value),
      ),
  ];
  Widget shortcut(String title, String? url) {
    final glyph = switch (title) {
      'Google' => const Text(
        'G',
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xff4285f4),
        ),
      ),
      'YouTube' => const Icon(
        Icons.smart_display_rounded,
        color: Colors.red,
        size: 28,
      ),
      'GitHub' => const Icon(Icons.code_rounded),
      _ => Icon(url == null ? Icons.add : Icons.public_rounded),
    };
    return SizedBox(
      width: ((MediaQuery.sizeOf(context).width - 68) / 4).clamp(55, 98),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onLongPress: url == null
            ? null
            : () async {
                if (await choose(title, ['Remove shortcut']) != null) {
                  p.map('shortcuts').remove(title);
                  changed();
                }
              },
        onTap: () async {
          if (url != null) {
            open(url);
            return;
          }
          final name = await input('Shortcut name');
          if (name == null || name.isEmpty) return;
          final s = await input('Website address');
          if (s == null || s.isEmpty) return;
          p.map('shortcuts')[name] = resolve(s, p.engine);
          changed();
        },
        child: Column(
          children: [
            CircleAvatar(
              radius: 27,
              backgroundColor: palette.surfaceContainerLowest,
              foregroundColor: palette.onSurface,
              child: glyph,
            ),
            const SizedBox(height: 7),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: homeFamily(p), fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
