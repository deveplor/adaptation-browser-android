import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

const device = MethodChannel('adaptation/device');
const engines = {
  'Brave': 'https://search.brave.com/search?q=',
  'DuckDuckGo': 'https://duckduckgo.com/?q=',
  'Google': 'https://www.google.com/search?q=',
  'Bing': 'https://www.bing.com/search?q=',
  'Perplexity': 'https://www.perplexity.ai/search?q=',
};
const modes = [
  'Minimal',
  'Discover',
  'Productivity',
  'Student',
  'Developer',
  'Custom',
];
const wallpapers = [
  'Twilight',
  'Ocean',
  'Cosmic',
  'Forest',
  'Sunset',
  'Aurora',
];
const colors = [
  0xff4862ef,
  0xff197fb5,
  0xff8365cd,
  0xff238365,
  0xffb86143,
  0xff4377a6,
];
const defaults = {
  'Google': 'https://www.google.com',
  'YouTube': 'https://www.youtube.com',
  'GitHub': 'https://github.com',
};
bool secure(String s) {
  final u = Uri.tryParse(s);
  return u != null &&
      u.scheme == 'https' &&
      u.host.isNotEmpty &&
      u.userInfo.isEmpty &&
      !s.contains('\\');
}

String resolve(String input, String engine) {
  final s = input.trim();
  if (s.isEmpty) return '';
  if (RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(s) &&
      !s.startsWith('https://') &&
      !s.startsWith('http://') &&
      !RegExp(r'^[\w.-]+:\d+(/|$)').hasMatch(s))
    return '';
  if (!s.contains(RegExp(r'\s'))) {
    final url = s.startsWith('http://')
        ? 'https://${s.substring(7)}'
        : s.startsWith('https://')
        ? s
        : 'https://$s';
    if (secure(url) &&
        (Uri.parse(url).host.contains('.') || s.startsWith('https://')))
      return url;
  }
  return (engines[engine] ?? engines.values.first) +
      Uri.encodeQueryComponent(s);
}

bool matches(String host, Set<String> rules) {
  var value = host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
  while (value.isNotEmpty) {
    if (rules.contains(value)) return true;
    final i = value.indexOf('.');
    if (i < 0) break;
    value = value.substring(i + 1);
  }
  return false;
}

class PageTab {
  PageTab([this.url = '', this.group = 'General', this.desktop = false]);
  String url, group, title = '';
  bool desktop;
  int scroll = 0;
  String? selection;
  Map<String, dynamic> json() => {
    'url': url,
    'group': group,
    'desktop': desktop,
    'scroll': scroll,
  };
}

class Profile {
  Profile(this.private, [Map<String, dynamic>? saved])
    : data = private ? {} : saved ?? {} {
    if (data['layout'] == 'Compact') data['layout'] = 'List';
    final oldFeed = data.remove('rss');
    if (oldFeed != null && oldFeed != worldFeed) data['news'] = false;
    data.putIfAbsent('shortcuts', () => Map.of(defaults));
    for (final t in data['tabs'] ?? []) {
      if (t['url'] == '' || secure(t['url']))
        tabs.add(
          PageTab(t['url'], t['group'], t['desktop'])
            ..scroll = t['scroll'] ?? 0,
        );
    }
    if (tabs.isEmpty) tabs.add(PageTab());
    index = ((data['index'] ?? 0) as int).clamp(0, tabs.length - 1);
  }
  int? systemSeed;
  bool lowMemory = false, lowPower = false, slow = false, metered = true;
  bool get saving =>
      flag('saver') ||
      data['performance'] == 'Efficient' ||
      (flag('adaptive', true) && (lowPower || lowMemory));
  bool get dataSaver => flag('lightPages', true) && slow;
  bool get mayDownloadUpdate =>
      !private &&
      flag('autoUpdate', true) &&
      !metered &&
      !slow &&
      !lowPower &&
      !flag('saver');
  bool checkDue(int now) {
    final last = data['lastCheck'] as int? ?? 0;
    return !private &&
        flag('autoUpdate', true) &&
        (last == 0 ||
            now < last ||
            now - last >= const Duration(hours: 6).inMilliseconds);
  }

  bool showRelease = false;
  final loadedFonts = <String, String>{};
  bool needsSetup = false;
  String displayName = 'Personal';
  final bool private;
  final Map<String, dynamic> data;
  final tabs = <PageTab>[];
  int index = 0;
  PageTab get tab => tabs[index];
  String get mode => data['mode'] ?? 'Minimal';
  String get engine => data['engine'] ?? 'Brave';
  bool flag(String k, [bool fallback = false]) => data[k] ?? fallback;
  Map map(String k) => data.putIfAbsent(k, () => <String, dynamic>{});
  List list(String k) => data.putIfAbsent(k, () => []);
  void add([String url = '']) {
    tabs.add(PageTab(url, tab.group));
    index = tabs.length - 1;
  }

  void remove(int i) {
    tabs.removeAt(i);
    if (tabs.isEmpty) tabs.add(PageTab());
    if (i < index) index--;
    index = index.clamp(0, tabs.length - 1);
  }

  void visit(String url) {
    if (!private && secure(url) && !flag('erase')) {
      final h = list('history');
      h.remove(url);
      h.insert(0, url);
      if (h.length > 500) h.removeLast();
    }
  }

  String? encode() {
    if (private) return null;
    return jsonEncode({
      ...data,
      'index': index,
      'tabs': flag('erase') || !flag('restore', true)
          ? []
          : tabs.map((t) => t.json()).toList(),
      'history': flag('erase') ? [] : list('history'),
    });
  }
}

bool newer(String tag, String current) {
  List<int> parts(String v) =>
      v.replaceFirst(RegExp('^v'), '').split('.').map(int.parse).toList();
  if (!RegExp(r'^v?\d+\.\d+\.\d+$').hasMatch(tag)) return false;
  final a = parts(tag), b = parts(current);
  for (int i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

Future<HttpClientResponse> fetch(
  HttpClient client,
  String address, {
  bool release = false,
}) async {
  var url = Uri.parse(address);
  for (int i = 0; i < 6; i++) {
    if (!secure(url.toString()) ||
        release &&
            !(url.host == 'github.com' ||
                url.host == 'api.github.com' ||
                url.host.endsWith('.githubusercontent.com')))
      throw const FormatException('Unsafe URL');
    final req = await client.getUrl(url);
    req.followRedirects = false;
    final res = await req.close().timeout(const Duration(seconds: 25));
    if (res.statusCode == 200) return res;
    if (!res.isRedirect) throw HttpException('HTTP ${res.statusCode}');
    url = url.resolve(res.headers.value('location')!);
    await res.drain<void>();
  }
  throw const HttpException('Too many redirects');
}

Future<String> getText(String url, {bool release = false}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final bytes = BytesBuilder();
    await for (final chunk in (await fetch(
      client,
      url,
      release: release,
    )).timeout(const Duration(seconds: 20))) {
      bytes.add(chunk);
      if (bytes.length > 2000000)
        throw const FormatException('Response too large');
    }
    return utf8.decode(bytes.takeBytes());
  } finally {
    client.close(force: true);
  }
}

const worldFeed = 'https://feeds.bbci.co.uk/news/world/rss.xml';
typedef Story = ({String title, String url, String? image, String source});

List<Story> parseStories(String body, String feedUrl) {
  final xml = XmlDocument.parse(body);
  final result = <Story>[];
  final seen = <String>{};
  for (final item in xml.descendants.whereType<XmlElement>().where(
    (n) => n.name.local == 'item' || n.name.local == 'entry',
  )) {
    final link = item.getElement('link');
    final url = (link?.getAttribute('href') ?? link?.innerText ?? '').trim();
    final title = item.getElement('title')?.innerText.trim() ?? '';
    if (!secure(url) || title.isEmpty || !seen.add(url)) continue;
    String? image;
    for (final n in item.descendants.whereType<XmlElement>()) {
      if (!['thumbnail', 'content', 'enclosure'].contains(n.name.local))
        continue;
      final src = n.getAttribute('url') ?? '';
      if (!secure(src)) continue;
      final host = Uri.parse(src).host;
      if (host == Uri.parse(feedUrl).host ||
          (feedUrl == worldFeed && host.endsWith('.bbci.co.uk'))) {
        image = src;
        break;
      }
    }
    result.add((
      title: title,
      url: url,
      image: image,
      source: Uri.parse(url).host.replaceFirst('www.', ''),
    ));
    if (result.length == 12) break;
  }
  return result;
}

Future<List<Story>> feed(String url) async =>
    parseStories(await getText(url), url);

// Recognize result URLs only on known HTTPS origins. Never match host suffixes.
String? resultsEngine(String url) {
  if (!secure(url)) return null;
  final u = Uri.parse(url);
  if (u.port != 443) return null;
  final path = u.path;
  return switch (u.host) {
    'search.brave.com'
        when path == '/search' ||
            path == '/images' ||
            path == '/videos' ||
            path == '/news' =>
      'Brave',
    'google.com' ||
    'www.google.com' ||
    'www.google.co.in' ||
    'google.co.in' when path == '/search' => 'Google',
    'duckduckgo.com' || 'www.duckduckgo.com' || 'html.duckduckgo.com'
        when (path == '/' || path == '/html/') &&
            u.queryParameters.containsKey('q') =>
      'DuckDuckGo',
    'perplexity.ai' || 'www.perplexity.ai'
        when path == '/search' || path.startsWith('/search/') =>
      'Perplexity',
    'www.bing.com' || 'bing.com' when path == '/search' => 'Bing',
    _ => null,
  };
}

String? searchTerm(String url) {
  if (resultsEngine(url) == null) return null;
  final query = Uri.parse(url).queryParameters['q']?.trim();
  return query == null || query.isEmpty ? null : query;
}

String searchLabel(String url) =>
    searchTerm(url) ?? Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? url;

const repository = String.fromEnvironment(
  'REPOSITORY',
  defaultValue: 'deveplor/adaptation-browser-android',
);
Future<Map> latest() async => jsonDecode(
  await getText(
    'https://api.github.com/repos/$repository/releases/latest',
    release: true,
  ),
);
Future<void> verifiedDownload(
  Map release, {
  required bool Function() canInstall,
}) async {
  final apk = (release['assets'] as List).firstWhere(
    (a) => a['name'] == 'Adaptation.apk',
  );
  final tag = release['tag_name'];
  if (apk['browser_download_url'] !=
          'https://github.com/$repository/releases/download/$tag/Adaptation.apk' ||
      apk['size'] is! int ||
      apk['size'] <= 0 ||
      apk['size'] > 300000000)
    throw const FormatException('Unexpected asset');
  final hash = apk['digest'] as String;
  if (!RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(hash))
    throw const FormatException('Missing integrity digest');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final file = File('${await device.invokeMethod('folder')}/verified.apk');
  try {
    final res = await fetch(client, apk['browser_download_url'], release: true);
    var size = 0;
    await res
        .timeout(const Duration(seconds: 45))
        .map((chunk) {
          size += chunk.length;
          if (size > 300000000) throw const FormatException();
          return chunk;
        })
        .pipe(file.openWrite());
    if (size != apk['size'] ||
        'sha256:${await sha256.bind(file.openRead()).first}' != hash)
      throw const FormatException('Integrity check failed');
    if (canInstall())
      await device.invokeMethod('installUpdate', release['tag_name']);
  } finally {
    client.close(force: true);
    if (await file.exists()) await file.delete();
  }
}

String suggestedMode(List<int> info) => info.length < 3
    ? 'Balanced'
    : info[2] == 1 || info[0] < 4096 || info[1] <= 2
    ? 'Efficient'
    : 'Balanced';

void applyProtection(Profile profile, String level) {
  profile.data['privacyLevel'] = level;
  if (level == 'Custom') return;
  profile.data['block'] = level != 'Standard';
  profile.data['thirdPartyBlocked'] = level != 'Standard';
  profile.data['deny'] = level == 'Maximum';
}

class BrowserImport {
  final bookmarks = <String>{};
  final settings = <String, String>{};
  BrowserImport(String source) {
    void add(dynamic value) {
      if (value is String &&
          value.length <= 8192 &&
          secure(value) &&
          bookmarks.length < 10000)
        bookmarks.add(value);
    }

    if (source.trimLeft().startsWith('<')) {
      final anchors = RegExp(
        r'''<a\s+[^>]*?\bhref\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      );
      for (final m in anchors.allMatches(source)) {
        add(m[1]!.replaceAll('&amp;', '&'));
      }
    } else {
      final json = jsonDecode(source);
      void collect(dynamic node, int depth) {
        if (depth > 50) return;
        if (node is List) {
          for (final entry in node) {
            collect(entry, depth + 1);
          }
        } else if (node is Map) {
          add(node['url'] ?? node['uri']);
          collect(node['children'], depth + 1);
        } else {
          add(node);
        }
      }

      if (json is Map) {
        collect(json['bookmarks'] ?? json['children'], 0);
        if (json['roots'] is Map) {
          for (final root in (json['roots'] as Map).values) {
            collect(root, 0);
          }
        }
        final prefs = json['settings'] is Map ? json['settings'] : json;
        final provider = prefs['default_search_provider_data'];
        final template = provider is Map ? provider['template_url_data'] : null;
        final engine =
            prefs['engine'] ??
            prefs['searchEngine'] ??
            (template is Map ? template['short_name'] : null);
        for (final value in engines.keys) {
          if (value.toLowerCase() == engine?.toString().toLowerCase())
            settings['engine'] = value;
        }
        for (final theme in ['Light', 'Dark', 'System', 'AMOLED']) {
          if (prefs['theme']?.toString().toLowerCase() == theme.toLowerCase())
            settings['theme'] = theme;
        }
      } else if (json is List) {
        collect(json, 0);
      }
    }
    if (bookmarks.isEmpty && settings.isEmpty)
      throw const FormatException('No supported data');
  }
  void merge(Profile p) {
    if (p.private) return;
    p.data['bookmarks'] = {...p.list('bookmarks'), ...bookmarks}.toList();
    p.data.addAll(settings);
  }
}
