# LumenTV

A feature-rich, native **iOS 26 Liquid Glass** IPTV streamer built with SwiftUI, AVKit, and zero third-party binary bloat — compiled, tested, screenshot-verified, and shipped as an **unsigned `.ipa`** for `generic/platform=iOS` via GitHub Actions (`macos-26`).

> **Requirements:** iOS **26.0+** (iPhone & iPad, `arm64`)

## Screenshots (iPhone 17 Pro • iOS 26 Simulator CI)

<p align="center">
  <img src="docs/screenshots/01_live_home.jpg" width="240" alt="Live Home" />
  <img src="docs/screenshots/02_channels_grid.jpg" width="240" alt="Channels Grid" />
  <img src="docs/screenshots/04_epg_guide.jpg" width="240" alt="TV Guide EPG" />
</p>
<p align="center">
  <img src="docs/screenshots/05_library.jpg" width="240" alt="Library & Sources" />
  <img src="docs/screenshots/07_xtream_login.jpg" width="240" alt="Xtream Codes Login" />
  <img src="docs/screenshots/09_player_hud.jpg" width="240" alt="Full-Screen Liquid Glass Player" />
</p>

## Features

### Native iOS 26 Liquid Glass Design
- Built exclusively for iOS 26 using `.glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)` / `.glassProminent`, `.backgroundExtensionEffect()`, `.tabBarMinimizeBehavior(.onScrollDown)`, `Tab(role: .search)`, and a persistent **mini-player** via `.tabViewBottomAccessory`.
- 5 selectable Liquid Glass accent themes (Prism Cyan, Liquid Indigo, Aurora Mint, Solar Amber, Rose Quartz) plus System / Dark / Light modes.

### Playlists & IPTV Protocols
- **M3U / M3U8**: Load from URL, import local `.m3u` / `.m3u8` files, or paste raw playlist text.
  - Supports `#EXTM3U` attributes (`url-tvg`, `x-tvg-url`, `refresh`), `#EXTINF` attributes (`tvg-id`, `tvg-name`, `tvg-logo`, `group-title`, `tvg-chno`, `catchup`, `catchup-days`), `#EXTGRP`, `#EXTVLCOPT:http-user-agent`/`http-referrer`, and pipe headers (`url|User-Agent=...&Referer=...`).
- **Xtream Codes API Login**:
  - Dedicated **Xtream Login** flow with **Test Connection** account preview (Active status, expiry date, active/max connections, trial badge, allowed formats).
  - **Smart Paste** from provider M3U URLs (`get.php?username=...&password=...`) to auto-fill server host, username, and password.
  - Full sync of **Live TV**, **VOD Movies**, **Series & Episodes** (on-demand season/episode picker), and auto-discovered **XMLTV EPG**.
  - **Stream format picker** (`.m3u8` recommended / `.ts` for VLC), custom **User-Agent**, **timeshift/catchup** URL builder, multi-account **Edit Login**, and **iOS Keychain** credential storage.
- **Direct Stream Quick-Play**: Play any `.m3u8` / `.mp4` / HTTP stream URL on demand with optional custom User-Agent.
- **Built-in Demo Pack**: Legal public test streams (Apple BipBop HLS, Mux, Blender Foundation Tears of Steel / Big Buck Bunny) paired with a sample EPG schedule.

### TV Guide (XMLTV EPG)
- Parses plain `.xml` and gzip-compressed `.xml.gz` feeds (via `zlib`).
- Interactive horizontal timeline guide with a live **Now** line, category filtering, program details sheet, and local show **Reminders** (`UserNotifications`).

### Video Player
- Hardware-accelerated `AVPlayer` with custom Liquid Glass HUD (`GlassEffectContainer`).
- **Live channel zapping** (swipe up/down or prev/next buttons) and in-player quick channel drawer.
- **Picture in Picture (PiP)**, **AirPlay**, **background audio**, **Control Center / Lock Screen** metadata.
- **Audio & Subtitle (CC)** track selection, **aspect ratio** toggle (Fit / Fill / Stretch), **playback speed** (VOD), **sleep timer**, **auto-retry**, and **Stream Telemetry HUD** (resolution, bitrate, buffer, dropped frames, edge host).
- **External Player Handoff**: One-tap open in **VLC**, **Infuse**, **Outplayer**, **VidHub**, or **Safari** for raw `.ts` or exotic codecs.

### Library, Search & Safety
- Favorites, Watch History, Hidden Categories, VOD browser, Recent Searches, global search across channels & EPG programs.
- Optional **Parental Controls** with SHA-256 salted PIN lock and adult-category auto-filtering.
- In-memory + disk cached channel logo loader with monogram fallback cards.

## CI/CD & Unsigned IPA Releases

Every push to `main` runs on GitHub's free **`macos-26`** Apple Silicon runner (`.github/workflows/ci.yml`):
1. Generates `LumenTV.xcodeproj` cleanly with **XcodeGen** (`project.yml`).
2. Runs unit tests (`LumenTVTests`) and UI screenshot tests (`LumenTVUITests`) on an iOS 26 Simulator.
3. Extracts PNG screenshots from the `.xcresult` bundle and uploads them as artifacts.
4. Builds **Release** unsigned for `generic/platform=iOS` and packages `Payload/LumenTV.app` into an `.ipa`.

Tagging a release (`git tag v1.0.0 && git push --tags`) or running the **Release Unsigned IPA** workflow manually publishes:
- `LumenTV-<version>-unsigned.ipa`
- `LumenTV-<version>-unsigned.ipa.sha256`

### Sideloading
Install the unsigned `.ipa` from [Releases](../../releases) using:
- **SideStore** or **AltStore**
- **Feather** or **ESign**
- **TrollStore** (on supported iOS builds)
- **LiveContainer**

## Local Generation
On macOS with Xcode 26 and Homebrew:
```bash
brew install xcodegen
xcodegen generate
open LumenTV.xcodeproj
```

To build unsigned from the CLI:
```bash
xcodebuild build \
  -project LumenTV.xcodeproj \
  -scheme LumenTV \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY=""
```
