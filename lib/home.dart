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
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'morning'
        : hour < 17
        ? 'afternoon'
        : 'evening';
    final mode = p.mode;
    bool show(String name) => mode == 'Custom'
        ? p.flag('show_$name', true)
        : name == 'shortcuts' || name == 'privacy' || mode == 'Productivity';
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        key: const PageStorageKey('home'),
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
                  SizedBox(height: (box.maxHeight * .04).clamp(8, 42)),
                  GestureDetector(
                    onTap: wallpaper,
                    child: Landscape(p.data['wall'] ?? 0, p.data['photo']),
                  ),
                  const SizedBox(height: 22),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Good $greeting.',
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
                      const CustomPaint(size: Size.square(15), painter: Mark()),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          'Your web, your way.',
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
                  if (show('privacy'))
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
                          ? Column(children: links(snapshot.data!))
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
