# Adaptation for Android

A standalone Flutter and Material 3 browser for Android 10 (API 29) and newer. The repository root is the contents of the desktop workspace's **mobile** directory. Android System WebView supplies Chromium via flutter_inappwebview. No account, backend, telemetry SDK or paid API is required.

## Build without a local Android toolchain

1. Open the repository's **Actions** tab and enable workflows if prompted. Choose **Android development ? Run workflow** on main. A relevant push or pull request also starts it. Newer commits cancel old development runs.
2. The runner sets up Temurin 17, Flutter 3.47.9, Android API 36, build tools, NDK 28.2.13676358 and CMake 3.22.1. It caches Flutter packages and Gradle dependencies, enforces pubspec.lock, analyzes Dart, runs tests and builds a debug APK. A second job boots an API 35 emulator and runs the integration driver.
3. Open the finished run. Under **Artifacts**, download **debug-and-reports** and unzip it to find app-debug.apk, analysis output and machine-readable test events. The **android-35-1080x2400** artifact contains screenshots, integration output and Android logcat, including the crash buffer. If an early toolchain step fails, only the Actions step logs may be available. Use **Re-run jobs ? Re-run failed jobs** after transient failures. Push fixes for source failures.
4. **Extended Android matrix** is manual only. It exercises small and large phones, tablet dimensions and landscape on API 29, 33, 35 and 36. Hosted Linux runners need KVM. No release secrets are used by these tests.
5. Install a debug APK only on a test device. Android may ask you to permit installs from that file manager. Debug builds and production releases have different signing keys. Uninstalling a conflicting build erases its local data.

## Using the browser

- Minimal is the default. Use the sparkles to choose Discover, Productivity, Student, Developer or Custom. BBC World News is the sole optional news source. Enable it in Discover. Private windows never fetch the feed. No news request is made by default. Tap the landscape for native desktop wallpapers or a personal photo. Long press a shortcut to remove it.
- In **Settings > Browsing controls**, move the toolbar or address bar, use floating controls, hide the toolbar while scrolling or enable one-handed mode to bring both bars down. Swipe up the page to hide controls and scroll back or tap the handle to restore them. Optional edge swipes may be intercepted by Android gesture navigation. Android 12+ supports system accent colours. The optional adaptive shortcut uses local action counts.
- On an open page choose **Menu > Split view**, enter a query or URL, or use the split icon on a second tab. Drag the divider to resize. Narrow screens stack the sites vertically. The second site stays in its own tab after exiting split view. Expand it for full browser controls and permission requests. Select text and choose **Search in split view** on supported WebViews. Pages share their profile's WebView storage.
- The tab switcher offers grid, list and stacked layouts. It suggests grouping ungrouped pages from the same host. Downloads from direct links are sorted by file extension under Downloads/Adaptation.
- Power saver reduces animations and image cache size. Adaptive mode reads Android memory pressure and power state. On slow links (estimated downstream up to 1500 Kbps) or with Android Data Saver enabled, the browser can pause WebView image loads. This uses Android estimates and does not measure real throughput.
- The menu includes bookmarks, history, desktop mode, find, text reader, sharing and Android Downloads. Reader extracts the main document's article/main text or body. It cannot reconstruct every page. Downloads require direct HTTPS links, user confirmation and Android DownloadManager. Authenticated, blob, DRM and POST downloads may fail. Exported files remain on disk even from private windows.
- The shield shows counts for requests actually intercepted and denied by the desktop-derived domain rules or Study focus list. This is not a total of unique trackers. WebView may not expose redirects, service workers, first-party ads or every request. HTTPS is required. The app does not override TLS errors. Android Safe Browsing depends on the installed provider.
- Camera and microphone require a matching secure top-level origin, a site decision and Android approval. Other WebView permission requests are denied. Reset saved decisions in Privacy and reload the site. Android Autofill is left to the system provider and supported WebView forms. There is no application password vault.
- Normal preferences and browsing records use app-private storage. History is limited to 500 entries. Auto-delete stops saving history and tabs and requests cookie, WebStorage and cache cleanup at the next cold start. It does not erase bookmarks, notes, exported files or guarantee forensic erasure.
- Private window runs in a separate Android process with a new WebView data-directory suffix. Private app state is memory-only. Close all ends that process. Old private WebView directories are cleaned on subsequent private launches. Crashes and OS caches may leave traces. Private browsing does not conceal your network identity. No private history or sessions are restored.
- To limit memory, only the visible tabs own live WebViews (at most two). Other tabs retain URL, group, desktop preference and best-effort scroll offset. Switching tabs can discard drafts, media playback and per-page navigation state. The app pauses WebView in background and drops image caches under memory pressure. It does not implement Chromium tab freezing.
- Optional ecosystem handoff uses Android's share chooser. Share a file from Settings, send a page, or review an article excerpt before sending it to a compatible app. Bookmarks support newline-separated HTTPS export/import. Infrared Manager and OptiMate can receive these if they register matching intents. Automatic bidirectional sync, device discovery and native AI connectors are future work. No analysis runs without the recipient app.

## Release signing and direct updates

Keep the application ID **app.adaptation.browser** and the same release signing key for every update. Never commit signing files. Create a release keystore once on a trusted signing machine or use an existing secure signing service. For example with a JDK on that machine:

    keytool -genkeypair -keystore adaptation.jks -storetype JKS -alias adaptation -keyalg RSA -keysize 4096 -validity 12000
    keytool -list -v -keystore adaptation.jks -alias adaptation

Keep encrypted offline backups of the key and passwords. In GitHub **Settings ? Environments** create **release**, restrict trusted branches/tags and require review. Add environment secrets **KEYSTORE_BASE64** (base64 of the binary JKS without line breaks), **STORE_PASSWORD**, **KEY_ALIAS**, **KEY_PASSWORD**. Add environment variable **SIGNING_CERT_SHA256** with the lowercase SHA-256 certificate fingerprint, without colons or spaces. On PowerShell, use [Convert]::ToBase64String([IO.File]::ReadAllBytes('adaptation.jks')) privately. Never paste secrets in issues, logs or chats.

Local signing is the default. Publish Adaptation.apk and Adaptation.apk.sha256 using GitHub Releases with the matching tag. The published release is checked against the original signing certificate. For optional cloud signing, configure the same key as described above and set the repository variable CLOUD_SIGNING to true before pushing the tag.

For cloud signing, run **Signed Android release** manually on main for a signed artifact without publishing. For production, first check the development run and matrix, then increase both the semantic version and numeric build code in pubspec.yaml (for example 1.0.3+6). Commit, push, and create a matching stable tag such as **v1.0.3** via GitHub or git. Pushing this tag triggers signing, certificate verification and publication of Adaptation.apk and its SHA-256 file with generated release notes. The release workflow needs repository contents write access and environment approval. Tag names must match the manifest. Protect release tags and review workflow changes before granting secrets.

Automatic updates are on by default in normal profiles. At startup, on resume and periodically while in use, the browser checks whether six hours have elapsed since the last check. GitHub sees these HTTPS requests. Only stable GitHub Releases for this repository qualify. A commit or tag alone does not distribute an update. No background service runs after the app closes. Private windows skip checks.

Automatic downloads wait for an unmetered connection without slow-network or low-battery signals. Use **Settings > Check for updates** for an immediate manual check and release notes. A release must include Adaptation.apk with GitHub's matching size and SHA-256 digest. The package ID, higher version code, matching tag and version name, installed certificate and pinned production certificate are checked before Android receives a package installer session. The private key stays on the signing machine. Android 12 and later may allow the app to update itself. Approve the installation or allow this source in Android settings if prompted. Managed devices may prohibit installation.

The previously published 1.0.2.0 build needs a one-time manual update to the first signed version containing this updater. Keep the same release key, increment the build number and version, and publish vX.Y.Z for version X.Y.Z.0. Test both installation and cancellation on Android devices before publishing.

## Setup and profiles

New installs and newly created profiles open a five-step setup. Skip setup keeps the defaults. Existing installations retain their original Personal storage. Settings > Setup guide reopens the guide. Use the initial at the top of a new tab or Settings > Profiles to create, switch or rename a local profile. Switch to a profile before renaming it. Five profile slots are available, each using a dedicated Android process, WebView storage directory, wallpaper and preferences. Switching closes the active browser activity. Save unfinished forms first. The launcher starts Personal on a fresh task. Android Downloads and OS autofill services are device-wide. Profiles are local organization tools, not password-protected user accounts.

The device check reads available RAM, low-RAM status and logical processors locally. Efficient is suggested below 4096 MB available memory, on low-RAM devices or at most two processors. The three modes tune image cache limits and Efficient disables WebView caching. Privacy presets keep HTTPS mandatory.

Import accepts one local file at a time via the Android picker. Supported formats include Netscape-style bookmark HTML, Chromium bookmark JSON, Firefox JSON bookmark trees and JSON preferences with theme, engine or searchEngine, including recognized Chromium provider short names. Use Setup guide again for another file. HTTPS addresses are merged and deduplicated. Unsupported settings, bookmark folder structure, login details and cookies are excluded. File imports are limited to eight million characters and ten thousand new bookmarks per file.

## Preview builds and private windows

A push to main with a commit message beginning with `Prepare Android release` runs analysis and tests and compiles only the production APK for offline signing. The short-lived unsigned artifact is never a distribution file. Check its SHA-256 against the build log, sign it offline using the original distribution keystore, verify the certificate and APK, and publish Adaptation.apk with Adaptation.apk.sha256 on a stable GitHub release. A pubspec version of 1.1.0+6 produces Android version 1.1.0.0 with code 6 and uses release tag v1.1.0. For each update increase both numbers and preserve the signing certificate. Debug builds cannot be updated using this certificate. Never uninstall a debug build without a backup if its data matters. Settings > Bookmarks and history backup saves a plain JSON document. Keep it private. Import merges links, with a 500-entry history limit. A previous version lacking this option cannot export a full backup through this feature.

Incognito > Protection offers a cover, idle timeout, session PIN, close on idle, permission denial, script controls and optional viewport sizing. The PIN digest lives only in memory. Session downloads use up to 16 MB of RAM and do not forward cookies. Exported copies persist. The optional WebView SOCKS route needs a compatible provider and running proxy, selected before browsing. No Tor client is included. Do not rely on it for anonymity or for routing device DNS, WebRTC, external apps or OS traffic. Desktop DNS enforcement, QUIC and UDP policies, request-header masking and universal timezone masking are unavailable. Android screen capture protection is best effort.

## Verification and manual acceptance

Local optional commands from this directory are flutter pub get, flutter analyze, flutter test and flutter build apk --debug. Run bash tool/device.sh 1080x2400 420 on a disposable connected emulator with adb. The test driver captures key screens. PREVIEW_FONT can point to a local TrueType font for widget previews in build/previews. Widget renders are not emulator screenshots.

Before distributing, verify on an actual Android phone and tablet:

1. Navigate between two HTTPS pages, go back/forward, search, find text, read an article, create groups and reopen after a cold start. Test airplane mode, an invalid certificate and interrupted downloads.
2. Bookmark a page, import/export a list, save a small public file and confirm its bytes in Downloads. Test sign-in and Android Autofill with disposable credentials.
3. Deny and grant camera/mic on a trusted HTTPS test page, reset the rule and check OS denial. Check a known blocked resource and the counter. Compare cookies across normal and private windows, close private and reopen. Verify normal cookies survive and private ones do not.
4. Test all themes, rotate, change font scale, test BBC News off/on, photo cancellation, notes and focus blocking. Inspect screenshots, crashes and memory-pressure behavior. Exercise signed update acceptance and rejection with disposable release builds.

Main code lives in lib/. Android bridges and the reused C renderer live under android/app/src/main/. The included tracker list and renderer are local snapshots, so CI never needs the desktop source.

### Homepage typography and release notes

Open Settings > Homepage font or Customize homepage > Homepage font. Preview a style, then choose Apply font. Each profile keeps its choice. Private sessions use temporary selections and cannot import files.

The app bundles Outfit, Playfair Display, Dancing Script, Pacifico, Arimo and Tinos under the SIL Open Font License from https://github.com/google/fonts. License text is included under assets/fonts and in the app licenses. Arial and Times New Roman use Arimo and Tinos until you import a licensed copy with the upload button. The Custom font slot accepts another TTF or OTF file. Import replaces that slot immediately and stores up to 8 MiB in app-private storage.

The release dialog opens once per normal profile after setup or upgrade. Reopen it from Settings. Update releaseVersion and the notes in lib/appearance.dart alongside pubspec.yaml for future versions.
