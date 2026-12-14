part of 'main.dart';

// The native bar stays outside web content. Hide only provider search controls
// on recognized result pages. Keep filters, results, login and consent UI intact.
const _resultSelectors = {
  'Google':
      'form[action="/search"]:has([name="q"]), form[role="search"]:has([name="q"])',
  'Brave':
      'form[action="/search"]:has([name="q"]), #searchform:has(input[name="q"]), #search-form:has(input[name="q"]), form:has(#searchbox)',
  'DuckDuckGo':
      '#search_form, #search_form_homepage, form[role="search"]:has([name="q"]), form:has(#searchbox_input)',
  'Perplexity':
      'form:has(textarea[placeholder*="Ask" i]), form:has(#ask-input), form:has([contenteditable="true"][role="textbox"])',
  'Bing': '#sb_form',
};

extension SearchEntry on BrowserState {
  Future<void> syncSearchBar(
    InAppWebViewController controller,
    String url,
  ) async {
    if (p.flag('noScript') || controller != web) return;
    final engine = resultsEngine(url);
    final selector = _resultSelectors[engine];
    if (selector == null &&
        !engines.values.any(
          (base) => Uri.parse(base).host == Uri.tryParse(url)?.host,
        ))
      return;
    try {
      await controller.evaluateJavascript(
        source:
            """
        (() => {
          if (location.href !== ${jsonEncode(url)}) return;
          const id = 'adaptation-results-style';
          document.getElementById(id)?.remove();
          const selector = ${jsonEncode(selector)};
          if (!selector || !document.head) return;
          const sheet = document.createElement('style');
          sheet.id = id;
          sheet.textContent = selector + ' { display:none !important }';
          document.head.appendChild(sheet);
        })();
      """,
      );
    } on PlatformException {
      /* The tab can close while the document loads. */
    }
  }

  Future<void> openSearch({bool photo = false, bool voice = false}) async {
    final url = tab.url;
    final picked = photo ? await native('pickSearchImage') : null;
    if (!mounted || (photo && picked is! Uint8List)) return;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => SearchPage(
          profile: p,
          current: url,
          initialImage: picked,
          voice: voice,
          blocked: blocked,
        ),
      ),
    );
    if (mounted && result != null) open(result);
  }

  Widget resultsBar(String engine) {
    final query = searchTerm(tab.url) ?? 'Search $engine';
    final host = Uri.parse(tab.url).host;
    final tint = palette.primary;
    return DecoratedBox(
      key: const ValueKey('results-search'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        boxShadow: [
          BoxShadow(
            color: tint.withValues(alpha: .09),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: palette.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(23),
          side: BorderSide(color: tint.withValues(alpha: .15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openSearch(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.primaryContainer.withValues(alpha: .48),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const CustomPaint(
                    size: Size.square(24),
                    painter: Mark(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    button: true,
                    hint: 'Edit search',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          query,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            letterSpacing: -.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(Icons.search_rounded, size: 14, color: tint),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                host,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 1,
                  height: 24,
                  color: palette.outlineVariant.withValues(alpha: .65),
                ),
                IconButton(
                  tooltip: 'Upload photo',
                  onPressed: () => openSearch(photo: true),
                  icon: Icon(
                    Icons.image_search_rounded,
                    size: 22,
                    color: palette.onSurfaceVariant,
                  ),
                ),
                if (!p.private)
                  IconButton(
                    tooltip: 'Voice search',
                    onPressed: () => openSearch(voice: true),
                    padding: EdgeInsets.zero,
                    icon: CircleAvatar(
                      radius: 19,
                      backgroundColor: tint,
                      child: Icon(
                        Icons.mic_rounded,
                        color: palette.onPrimary,
                        size: 21,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget homeSearch() {
    const label = 'Search or enter URL';
    return Material(
      color: palette.surfaceContainerLowest,
      shape: StadiumBorder(
        side: BorderSide(color: palette.outlineVariant.withValues(alpha: .6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openSearch(),
        child: Row(
          children: [
            SizedBox(
              width: p.private
                  ? 48
                  : (MediaQuery.sizeOf(context).width - 306).clamp(42.0, 96.0),
              child: const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: Icon(Icons.search_rounded, size: 21),
                ),
              ),
            ),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Center(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Upload photo',
              onPressed: () => openSearch(photo: true),
              icon: Icon(
                Icons.add_photo_alternate_outlined,
                color: palette.primary,
                size: 21,
              ),
            ),
            if (!p.private)
              IconButton(
                tooltip: 'Voice search',
                onPressed: () => openSearch(voice: true),
                icon: Icon(
                  Icons.mic_none_rounded,
                  color: palette.primary,
                  size: 22,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Keep the live URL separate from the search editor. The full address
// becomes editable on tap and is discarded when focus leaves the field.
class _AddressBar extends StatefulWidget {
  const _AddressBar({
    super.key,
    required this.url,
    required this.onGo,
    required this.onReload,
  });
  final String url;
  final ValueChanged<String> onGo;
  final VoidCallback onReload;
  @override
  State<_AddressBar> createState() => _AddressBarState();
}

class _AddressBarState extends State<_AddressBar> {
  bool editing = false;
  late final field = TextEditingController(text: widget.url);
  final focus = FocusNode();
  @override
  void initState() {
    super.initState();
    focus.addListener(onFocus);
  }

  void onFocus() {
    if (focus.hasFocus) {
      field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: field.text.length,
      );
    } else {
      editing = false;
      field.text = widget.url;
    }
    setState(() {});
  }

  @override
  void dispose() {
    focus.removeListener(onFocus);
    focus.dispose();
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final uri = Uri.tryParse(widget.url);
    final hasOrigin = uri != null && secure(widget.url);
    final host = hasOrigin ? uri.authority : widget.url;
    final tail = hasOrigin
        ? '${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}${uri.hasFragment ? '#${uri.fragment}' : ''}'
        : '';
    return Material(
      key: const ValueKey('website-address'),
      color: scheme.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: focus.hasFocus ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Copy address',
            icon: Icon(Icons.link_rounded, color: scheme.primary),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: widget.url));
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Address copied'),
                    duration: Duration(seconds: 1),
                  ),
                );
            },
          ),
          Expanded(
            child: editing
                ? TextField(
                    controller: field,
                    focusNode: focus,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    decoration: const InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onTapOutside: (_) => focus.unfocus(),
                    onSubmitted: (text) {
                      focus.unfocus();
                      if (text.trim().isNotEmpty) widget.onGo(text);
                    },
                  )
                : Semantics(
                    button: true,
                    label: 'Edit address',
                    value: widget.url,
                    child: InkWell(
                      onTap: () {
                        setState(() => editing = true);
                      },
                      child: Container(
                        height: 50,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: host,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (tail != '/')
                                TextSpan(
                                  text: tail,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                          textDirection: TextDirection.ltr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
          ),
          if (focus.hasFocus)
            IconButton(
              tooltip: 'Cancel editing',
              onPressed: focus.unfocus,
              icon: const Icon(Icons.close_rounded),
            )
          else
            IconButton(
              tooltip: 'Reload',
              onPressed: widget.onReload,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.profile,
    required this.current,
    this.initialImage,
    this.blocked,
    this.voice = false,
  });
  final Profile profile;
  final String current;
  final Uint8List? initialImage;
  final bool Function(String)? blocked;
  final bool voice;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final field = TextEditingController();
  final focus = FocusNode();
  Profile get p => widget.profile;
  String get provider => resultsEngine(widget.current) ?? p.engine;
  String scope = 'All';
  Uint8List? image;
  late String photoEngine;
  bool busy = false;
  bool get historyAllowed => !p.private && !p.flag('erase');
  @override
  void initState() {
    super.initState();
    photoEngine = provider;
    image = widget.initialImage;
    if (image == null && !widget.voice) {
      field.text =
          searchTerm(widget.current) ??
          (resultsEngine(widget.current) == null ? widget.current : '');
      field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: field.text.length,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.voice) pick(false);
    });
  }

  @override
  void dispose() {
    if (image != null) {
      MemoryImage(image!).evict();
    }
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  void notify(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> pick(bool photo) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = await device.invokeMethod(
        photo ? 'pickSearchImage' : 'voice',
      );
      if (!mounted) {
        return;
      }
      if (result is Uint8List) {
        if (image != null) MemoryImage(image!).evict();
        final replacing = image != null;
        image = result;
        if (!replacing &&
            field.selection.isValid &&
            field.selection.start == 0 &&
            field.selection.end == field.text.length)
          field.clear();
      }
      if (result is String) fill(result);
    } on PlatformException {
      notify(
        photo
            ? 'Could not open this image. Try another photo.'
            : 'Voice search is unavailable on this device.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
        focus.requestFocus();
      }
    }
  }

  void changeProvider(String engine) => setState(() => photoEngine = engine);
  void removePhoto() {
    MemoryImage(image!).evict();
    setState(() => image = null);
    focus.requestFocus();
  }

  void fill(String text) {
    field.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    focus.requestFocus();
  }

  Future<void> submit([String? value]) async {
    if (busy) return;
    final query = (value ?? field.text).trim();
    if (image != null) {
      if (query.isEmpty) {
        focus.requestFocus();
        return;
      }
      final destination = photoSites[photoEngine]!;
      if (p.flag('noScript') ||
          ['Failed', 'Connecting'].contains(p.data['route']) ||
          widget.blocked?.call(Uri.parse(destination.url).host) == true) {
        notify(
          'Photo search is unavailable with the current privacy or network settings.',
        );
        return;
      }
      focus.unfocus();
      if (p.private) p.data['visited'] = true;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _PhotoResults(
            site: destination,
            bytes: image!,
            query: query,
            profile: p,
            blocked: widget.blocked,
          ),
        ),
      );
      return;
    }
    if (query.isEmpty) return;
    final destination = resolve(query, provider);
    if (destination.isEmpty) {
      notify('Enter a query or an HTTPS address');
      return;
    }
    Navigator.pop(context, destination);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          image != null
              ? 'Photo search'
              : p.private
              ? 'Private search'
              : 'Search',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: Text(
              image == null ? provider : (p.private ? 'Private' : 'Adaptation'),
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: field,
              builder: (_, value, _) {
                if (image != null) return photoComposer(value);
                final selected =
                    value.selection.isValid &&
                    value.selection.start == 0 &&
                    value.selection.end == value.text.length;
                final q = selected ? '' : value.text.trim().toLowerCase();
                final groups = [
                  'All',
                  if (historyAllowed) 'Searches',
                  'Bookmarks',
                  if (historyAllowed) 'History',
                  'Web',
                ];
                final items = <Widget>[];
                void heading(String label) {
                  items.add(
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 18, 4, 6),
                      child: Text(
                        label,
                        style: Theme.of(
                          context,
                        ).textTheme.labelLarge?.copyWith(color: scheme.primary),
                      ),
                    ),
                  );
                }

                void row(
                  String title,
                  String detail,
                  String target,
                  IconData icon,
                ) {
                  items.add(
                    ListTile(
                      contentPadding: const EdgeInsets.only(left: 4),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: scheme.surfaceContainerHigh,
                        child: Icon(
                          icon,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      subtitle: Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        tooltip: 'Fill search field',
                        icon: const Icon(Icons.north_west_rounded, size: 18),
                        onPressed: () => fill(target),
                      ),
                      onTap: () => submit(target),
                    ),
                  );
                }

                if (image == null) {
                  if (q.isNotEmpty && (scope == 'Web' || scope == 'All'))
                    row(
                      value.text.trim(),
                      'Search or open with ${provider}',
                      value.text,
                      Icons.search_rounded,
                    );
                  final seen = <String>{};
                  for (final group in groups.where(
                    (g) => g != 'All' && g != 'Web',
                  )) {
                    if (scope != 'All' && group != scope) continue;
                    int shown = 0;
                    final previous = group == 'Searches';
                    final saved = group == 'Bookmarks';
                    for (final url
                        in p
                            .list(saved ? 'bookmarks' : 'history')
                            .whereType<String>()) {
                      if (!secure(url)) continue;
                      final term = searchTerm(url);
                      if (previous && term == null) continue;
                      final title = searchLabel(url);
                      if (!title.toLowerCase().contains(q) &&
                          (previous || !url.toLowerCase().contains(q)))
                        continue;
                      if (!seen.add(previous ? title.toLowerCase() : url))
                        continue;
                      if (previous &&
                          scope == 'All' &&
                          !p.list('bookmarks').contains(url))
                        seen.add(url);
                      if (shown++ == 0)
                        heading(previous ? 'Recent searches' : group);
                      row(
                        title,
                        previous ? resultsEngine(url)! : url.substring(8),
                        previous ? title : url,
                        previous
                            ? Icons.manage_search_rounded
                            : saved
                            ? Icons.bookmark_border_rounded
                            : Icons.history_rounded,
                      );
                      if (scope == 'All' && shown >= 4) break;
                    }
                  }
                  if (scope == 'All' || scope == 'Web') {
                    final popular = BrowserState.popular.where(
                      (s) =>
                          s.toLowerCase().contains(q) && q != s.toLowerCase(),
                    );
                    if (popular.isNotEmpty) heading('Popular worldwide');
                    for (final term in popular) {
                      row(term, provider, term, Icons.trending_up_rounded);
                    }
                  }
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: 1 + items.length,
                  itemBuilder: (_, index) {
                    if (index != 0) return items[index - 1];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: field,
                          focusNode: focus,
                          autofocus: !widget.voice,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.search,
                          onSubmitted: submit,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: scheme.surfaceContainerLowest,
                            prefixIcon: const Icon(Icons.search_rounded),
                            hintText: 'Search or enter URL',
                            suffixIcon: value.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: field.clear,
                                  ),
                          ),
                        ),
                        if (busy) const LinearProgressIndicator(),
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Upload photo',
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                              onPressed: busy ? null : () => pick(true),
                            ),
                            if (!p.private)
                              IconButton(
                                tooltip: 'Voice search',
                                icon: const Icon(Icons.mic_none_rounded),
                                onPressed: busy ? null : () => pick(false),
                              ),
                            const Spacer(),
                            FilledButton.icon(
                              onPressed: busy || value.text.trim().isEmpty
                                  ? null
                                  : () => submit(),
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                              ),
                              label: Text('Search'),
                            ),
                          ],
                        ),
                        ...[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final group in groups)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(group),
                                      selected: scope == group,
                                      showCheckmark: false,
                                      shape: const StadiumBorder(),
                                      side: BorderSide.none,
                                      backgroundColor:
                                          scheme.surfaceContainerHigh,
                                      onSelected: (_) =>
                                          setState(() => scope = group),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (items.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: Text(
                                  'No matching ${scope.toLowerCase()}',
                                ),
                              ),
                            ),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
