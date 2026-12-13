part of 'main.dart';

typedef _PhotoSite = ({String name, String url});
const photoSites = <String, _PhotoSite>{
  'Brave': (name: 'Ask Brave', url: 'https://search.brave.com/ask'),
  'Google': (name: 'Google Gemini', url: 'https://gemini.google.com/app'),
  'DuckDuckGo': (name: 'Duck.ai', url: 'https://duck.ai/'),
  'Perplexity': (name: 'Perplexity', url: 'https://www.perplexity.ai/'),
  'Bing': (name: 'Microsoft Copilot', url: 'https://copilot.microsoft.com/'),
};

extension _PhotoComposer on _SearchPageState {
  Future<void> chooseEngine() async {
    final next = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Text(
                'Search this photo with',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final entry in photoSites.entries)
              ListTile(
                title: Text(entry.key),
                subtitle: Text(entry.value.name),
                leading: const Icon(Icons.travel_explore_rounded),
                trailing: entry.key == photoEngine
                    ? const Icon(Icons.check_circle_rounded)
                    : null,
                onTap: () => Navigator.pop(ctx, entry.key),
              ),
          ],
        ),
      ),
    );
    if (mounted && next != null) changeProvider(next);
  }

  Widget photoComposer(TextEditingValue value) {
    final scheme = Theme.of(context).colorScheme;
    final site = photoSites[photoEngine]!;
    final compact = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: Image.memory(
                  image!,
                  width: double.infinity,
                  height: compact ? 132 : 244,
                  fit: BoxFit.contain,
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  tooltip: 'Remove photo',
                  onPressed: busy ? null : removePhoto,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 10,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: busy ? null : () => pick(true),
                  icon: const Icon(Icons.photo_library_outlined, size: 17),
                  label: const Text('Change photo'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Material(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(23),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your question',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                TextField(
                  controller: field,
                  focusNode: focus,
                  autofocus: true,
                  minLines: 1,
                  maxLines: 4,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.search,
                  onSubmitted: submit,
                  style: const TextStyle(fontSize: 18),
                  decoration: InputDecoration(
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    hintText: 'Ask about this photo',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    suffixIcon: p.private
                        ? null
                        : IconButton(
                            tooltip: 'Voice search',
                            onPressed: busy ? null : () => pick(false),
                            icon: Icon(
                              Icons.mic_none_rounded,
                              color: scheme.primary,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Material(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(22),
          child: ListTile(
            onTap: busy ? null : chooseEngine,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            leading: CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.travel_explore_rounded, color: scheme.primary),
            ),
            title: Text(
              site.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              Uri.parse(site.url).host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.expand_more_rounded),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
          onPressed: busy || value.text.trim().isEmpty ? null : () => submit(),
          label: Text('Search with $photoEngine'),
          icon: const Icon(Icons.image_search_rounded),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: scheme.onSurfaceVariant,
                size: 17,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your photo and question will open in ${site.name} inside Adaptation. The site may require sign-in or confirmation.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PhotoResults extends StatefulWidget {
  const _PhotoResults({
    required this.site,
    required this.bytes,
    required this.query,
    required this.profile,
    this.blocked,
  });
  final _PhotoSite site;
  final Uint8List bytes;
  final String query;
  final Profile profile;
  final bool Function(String)? blocked;
  @override
  State<_PhotoResults> createState() => _PhotoResultsState();
}

class _PhotoResultsState extends State<_PhotoResults> {
  bool started = false;
  String status = 'Opening search…';
  int generation = 0;
  String host = '';
  void report(String message) {
    if (mounted) setState(() => status = message);
  }

  bool allowed(String url) =>
      secure(url) && widget.blocked?.call(Uri.parse(url).host) != true;

  // No data is placed in a URL, stored on disk by Adaptation or sent to
  // login/redirect pages. Check the exact origin and path inside the frame too.
  Future<void> deliver(InAppWebViewController c, String url) async {
    if (started || !mounted) return;
    final actual = Uri.tryParse(url);
    final selected = Uri.parse(widget.site.url);
    // Duck.ai can redirect to the dedicated chat view on DuckDuckGo.
    final chatRedirect =
        selected.host == 'duck.ai' &&
        secure(url) &&
        actual?.origin == 'https://duckduckgo.com' &&
        actual?.path == '/' &&
        actual?.queryParameters['ia'] == 'chat';
    final site = chatRedirect ? Uri.parse('https://duckduckgo.com/') : selected;
    if (!allowed(url) ||
        actual == null ||
        actual.origin != site.origin ||
        actual.path != site.path) {
      report('Open the provider’s start page to continue. No attachment sent.');
      return;
    }
    final ticket = generation;
    final guard =
        'location.origin===${jsonEncode(site.origin)} && location.pathname===${jsonEncode(site.path)} && self===top';
    const editor =
        'textarea:not([disabled]), [contenteditable="true"][role="textbox"], .ProseMirror[contenteditable="true"], .ql-editor[contenteditable="true"]';
    final find =
        'Array.from(document.querySelectorAll(${jsonEncode(editor)})).find(e=>e.getClientRects().length)';
    try {
      for (int i = 0; i < 12; i++) {
        if (!mounted || ticket != generation || started) return;
        final ready = await c.evaluateJavascript(
          source: 'Boolean(($guard) && ($find))',
        );
        if (ready == true) break;
        if (i == 11) {
          report(
            'No compatible photo field found. Sign in or go back to choose another provider.',
          );
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
      if (!mounted || ticket != generation || started) return;
      started = true;
      report('Preparing photo and question…');
      final result = await c.evaluateJavascript(
        source:
            '''
        (() => {
          if (!($guard)) return false;
          const field=$find;
          if (!field || (field.value || field.innerText || '').trim()) return false;
          const form=field.closest('form') || field.parentElement.parentElement;
          const input=form.querySelector('input[type=file]:not([disabled])[accept*="image"]')
             || document.querySelector('input[type=file]:not([disabled])[accept*="image"]');
          const query=${jsonEncode(widget.query)};
          field.focus();
          if (field.tagName==='TEXTAREA') {
            Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set.call(field,query);
            field.dispatchEvent(new Event('input',{bubbles:true}));
          } else {
            document.execCommand('insertText',false,query);
          }
          if ((field.value || field.innerText || '').trim()!==query) return false;
          const transfer=new DataTransfer();
          const bytes=Uint8Array.from(atob('${base64Encode(widget.bytes)}'),v=>v.charCodeAt(0));
          transfer.items.add(new File([bytes],'adaptation-photo.jpg',{type:'image/jpeg'}));
          const attachments='img[src^="blob:"], img[src^="data:image/jpeg"], [aria-label*="remove image" i], [aria-label*="remove attachment" i], [aria-label*="remove file" i]';
          const before=new Set(form.querySelectorAll(attachments));
          if(input){
            input.files=transfer.files;
            input.dispatchEvent(new Event('change',{bubbles:true}));
          }else{
            field.dispatchEvent(new ClipboardEvent('paste',{clipboardData:transfer,bubbles:true,cancelable:true}));
          }
          // Never send a text-only question if the provider rejected the image.
          let attempts=0;
          const timer=setInterval(()=>{
            if(!($guard)||!field.isConnected||++attempts>40){clearInterval(timer);return;}
            if ((field.value||field.innerText||'').trim()!==query){clearInterval(timer);return;}
            if(![...form.querySelectorAll(attachments)].some(n=>!before.has(n)))return;
            if(form.querySelector('[aria-busy=true], [role=progressbar]'))return;
            const button=form.querySelector('button[aria-label="Send" i], button[aria-label="Send message" i], button[aria-label="Submit" i], button[data-testid="send-button"]');
            if(!button || button.disabled || button.getAttribute('aria-disabled')==='true'||!button.getClientRects().length)return;
            clearInterval(timer);
            button.click();
          },400);
          return true;
        })()
      ''',
      );
      if (!mounted || ticket != generation) return;
      report(
        result == true
            ? 'If the provider asks, confirm the attachment and press Send.'
            : 'Could not attach the photo here. Go back to choose another provider.',
      );
    } on PlatformException {
      report('This provider could not open the photo. Go back to try another.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.site.name, style: const TextStyle(fontSize: 17)),
          Text(host, style: const TextStyle(fontSize: 12)),
        ],
      ),
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
              child: Text(status),
            ),
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(widget.site.url)),
              initialSettings: InAppWebViewSettings(
                safeBrowsingEnabled: true,
                thirdPartyCookiesEnabled: false,
                allowFileAccess: false,
                allowContentAccess: false,
                geolocationEnabled: false,
                cacheEnabled: !widget.profile.private,
                useShouldOverrideUrlLoading: true,
                useShouldInterceptRequest: true,
                javaScriptCanOpenWindowsAutomatically: false,
              ),
              shouldOverrideUrlLoading: (_, action) async =>
                  allowed(action.request.url.toString())
                  ? NavigationActionPolicy.ALLOW
                  : NavigationActionPolicy.CANCEL,
              shouldInterceptRequest: (_, r) async =>
                  widget.blocked?.call(r.url.host) == true
                  ? WebResourceResponse(
                      contentType: 'text/plain',
                      contentEncoding: 'utf-8',
                      data: Uint8List(0),
                      statusCode: 403,
                      reasonPhrase: 'Blocked',
                      headers: {},
                    )
                  : null,
              onPermissionRequest: (_, r) async => PermissionResponse(
                resources: r.resources,
                action: PermissionResponseAction.DENY,
              ),
              onLoadStart: (_, url) {
                generation++;
                host = url?.host ?? '';
                report(started ? '' : 'Opening search…');
              },
              onLoadStop: (c, url) async {
                if (url != null) await deliver(c, url.toString());
              },
              onReceivedError: (_, r, e) {
                if (r.isForMainFrame == true)
                  report('Page unavailable. Go back to try again.');
              },
            ),
          ),
        ],
      ),
    ),
  );
}
