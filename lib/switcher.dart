part of 'main.dart';

extension TabShelf on BrowserState {
  List<Widget> suggestions(VoidCallback update) {
    final sites = <String, List<PageTab>>{};
    for (final t in p.tabs) {
      if (t.group != 'General' || !secure(t.url)) continue;
      final host = Uri.parse(t.url).host.replaceFirst('www.', '');
      (sites[host] ??= []).add(t);
    }
    return [
      for (final item in sites.entries.where((e) => e.value.length > 1).take(3))
        Card(
          color: palette.secondaryContainer,
          child: ListTile(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: Text('Group ${item.value.length} tabs?'),
            subtitle: Text(
              item.key,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: TextButton(
              onPressed: () {
                for (final t in item.value) {
                  t.group = item.key;
                }
                update();
              },
              child: const Text('Group'),
            ),
          ),
        ),
    ];
  }

  Widget switcher(List<PageTab> tabs, VoidCallback update) {
    final grid = p.data['layout'] == null || p.data['layout'] == 'Grid';
    final stacked = p.data['layout'] == 'Stacked';
    Widget tile(PageTab t, int i) {
      final live = t == tab || t == companion;
      final name = t.url.isEmpty
          ? 'New tab'
          : Uri.tryParse(t.url)?.host ?? t.url;
      final title = Text(
        t.title.isEmpty ? name : t.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
      final status = Row(
        children: [
          Icon(
            live ? Icons.radio_button_checked : Icons.bedtime_outlined,
            size: 14,
            color: palette.primary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              t == tab
                  ? 'Current'
                  : t == companion
                  ? 'Split view'
                  : t.url.isEmpty
                  ? 'Ready'
                  : 'Sleeping',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      );
      final actions = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Move to group',
            icon: const Icon(Icons.folder_outlined, size: 20),
            onPressed: () async {
              final name = await input('Tab group', t.group);
              if (name != null && name.isNotEmpty) {
                t.group = name;
                update();
              }
            },
          ),
          if (!live && tab.url.isNotEmpty && t.url.isNotEmpty)
            IconButton(
              tooltip: 'Open beside current tab',
              icon: const Icon(Icons.vertical_split_outlined, size: 20),
              onPressed: () {
                Navigator.pop(context);
                showBeside(t);
              },
            ),
          IconButton(
            tooltip: 'Close tab',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () {
              if (t == tab) {
                switchTo(() => p.remove(p.index));
              } else {
                if (t == companion) endSplit();
                p.remove(p.tabs.indexOf(t));
              }
              update();
            },
          ),
        ],
      );
      return Card(
        elevation: stacked ? 3 : 0,
        clipBehavior: Clip.antiAlias,
        color: live
            ? palette.primaryContainer
            : stacked && i.isEven
            ? palette.surfaceContainerHighest
            : palette.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: live ? palette.primary : palette.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: () {
            Navigator.pop(context);
            if (t != tab) switchTo(() => p.index = p.tabs.indexOf(t));
          },
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 4, stacked ? 26 : 10),
            child: grid
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 42,
                        child: FittedBox(fit: BoxFit.scaleDown, child: actions),
                      ),
                      const Spacer(),
                      title,
                      const SizedBox(height: 7),
                      status,
                      const SizedBox(height: 5),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [title, const SizedBox(height: 4), status],
                        ),
                      ),
                      actions,
                    ],
                  ),
          ),
        ),
      );
    }

    if (grid)
      return GridView.extent(
        maxCrossAxisExtent: 260,
        mainAxisExtent: 158,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (int i = 0; i < tabs.length; i++) tile(tabs[i], i)],
      );
    if (!stacked)
      return Column(
        children: [for (int i = 0; i < tabs.length; i++) tile(tabs[i], i)],
      );
    final step = 68.0 + MediaQuery.textScalerOf(context).scale(14);
    return SizedBox(
      height: step * tabs.length + 24,
      child: Stack(
        children: [
          for (int i = 0; i < tabs.length; i++)
            Positioned(
              top: step * i,
              height: step + 24,
              left: i.isEven ? 0 : 9,
              right: i.isEven ? 9 : 0,
              child: tile(tabs[i], i),
            ),
        ],
      ),
    );
  }
}
