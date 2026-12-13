part of 'main.dart';

class Mark extends CustomPainter {
  const Mark();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 24, s.height / 24);
    final ink = Paint()
      ..color = const Color(0xff6385f7)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;
    c.drawCircle(const Offset(12, 12), 10.5, ink);
    c.drawPath(
      Path()
        ..moveTo(5, 17)
        ..lineTo(12, 4)
        ..lineTo(19, 17)
        ..moveTo(8, 12)
        ..lineTo(16, 12),
      ink..strokeWidth = 2,
    );
    c.drawCircle(
      const Offset(19, 17),
      2,
      Paint()..color = const Color(0xff9166eb),
    );
  }

  @override
  bool shouldRepaint(Mark old) => false;
}

extension Home on BrowserState {
  int get total =>
      p.map('counts').values.fold<int>(0, (a, b) => a + (b as int));
  Widget homepage() {
    final hour = DateTime.now().hour;
    final greeting = hour >= 17 ? 'Good evening.' : 'Welcome back.';
    final mode = p.mode;
    final discover = mode == 'Discover';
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
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Privacy',
                        onPressed: privacy,
                        icon: Icon(
                          Icons.verified_user_outlined,
                          color: palette.primary,
                          size: 21,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Customize',
                        onPressed: customize,
                        icon: Icon(
                          Icons.auto_awesome_outlined,
                          color: palette.primary,
                          size: 21,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Settings',
                        onPressed: settings,
                        icon: const Icon(Icons.settings_outlined, size: 21),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: (box.maxHeight * (discover ? .12 : .04)).clamp(
                      8,
                      96,
                    ),
                  ),
                  if (discover)
                    const CustomPaint(size: Size.square(64), painter: Mark())
                  else
                    GestureDetector(
                      onTap: wallpaper,
                      child: Landscape(p.data['wall'] ?? 0, p.data['photo']),
                    ),
                  SizedBox(height: discover ? 10 : 22),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      discover ? 'Adaptation' : greeting,
                      style: const TextStyle(
                        fontSize: 44,
                        letterSpacing: -1.9,
                        height: 1.18,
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
                          discover
                              ? 'Explore without limits.'
                              : 'Your web, your way.',
                          style: TextStyle(color: palette.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  search(start: true),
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
                  if (discover) ...[
                    const Divider(height: 40),
                    Row(
                      children: [
                        Text(
                          'Discover',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Discover settings',
                          onPressed: customize,
                          icon: const Icon(Icons.tune_rounded, size: 20),
                        ),
                      ],
                    ),
                    if (!p.flag('news') || p.data['rss'] == null) ...[
                      feature(
                        'Exploring the future of space technology',
                        'Science',
                        'https://www.nasa.gov/technology/',
                        Icons.rocket_launch_rounded,
                      ),
                      feature(
                        'The next generation of computing',
                        'Technology',
                        'https://www.ibm.com/quantum',
                        Icons.memory_rounded,
                      ),
                    ],
                  ],
                  if (!discover && show('privacy'))
                    Padding(
                      padding: const EdgeInsets.only(top: 22),
                      child: Material(
                        color: palette.primaryContainer.withValues(alpha: .52),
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
                      p.data['rss'] != null)
                    FutureBuilder(
                      future: news ??= feed(p.data['rss']),
                      builder: (_, snapshot) => snapshot.hasError
                          ? TextButton(
                              onPressed: () {
                                news = null;
                                changed();
                              },
                              child: const Text('Feed unavailable - Retry'),
                            )
                          : snapshot.hasData
                          ? Column(
                              children: [
                                for (final item in snapshot.data!.entries)
                                  feature(
                                    item.key,
                                    Uri.tryParse(item.value)?.host ?? 'RSS',
                                    item.value,
                                    Icons.article_outlined,
                                  ),
                              ],
                            )
                          : const LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget feature(
    String title,
    String category,
    String url,
    IconData icon,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 6),
    leading: Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: RadialGradient(
          center: const Alignment(0, 1),
          radius: 1.15,
          colors: [
            icon == Icons.memory_rounded
                ? const Color(0xff139ca1)
                : const Color(0xff346ded),
            const Color(0xff081530),
          ],
        ),
      ),
      child: Icon(icon, color: Colors.white, size: 28),
    ),
    title: Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
    ),
    subtitle: Text(
      category == Uri.tryParse(url)?.host
          ? category
          : '$category · ${Uri.tryParse(url)?.host.replaceFirst("www.", "") ?? ""}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    onTap: () => open(url),
  );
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
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
