# TV Stream Source Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make playback and downloads work again. YouTube now cuts android-client stream URLs after the first ~1 MiB unless a PO token is sent. Replace them with the TVHTML5 (Samsung) client plus on-device JS challenge solving.

**Architecture:**
- Dart does all HTTP:
  - fetch the `/tv` page config;
  - fetch the tv player JS and read its `signatureTimestamp`;
  - call `/youtubei/v1/player`.
- A JS engine runs yt-dlp's EJS solver to solve the sig and n challenges: a headless WebView (WKWebView on iOS, WebView2 on Windows).
- URLs work only after the pre-roll ad's skip time, about 5-6 s. `ResolvedStream.availableAt` carries that time. The player waits for it and prefetches the next track, so the wait is hidden.

**Tech Stack:**
- Flutter 3.50, dio.
- flutter_inappwebview 6.1.5 (HeadlessInAppWebView).
- yt-dlp EJS 0.9.0 scripts as assets.
- GitHub Actions.

**Spec:** docs/2026-12-09-musiqi-app-design.md (goals G1-G9 unchanged). This plan replaces the stream half of Task 2 of docs/superpowers/plans/2026-12-09-musiqi-app-v1.md.

## Evidence (spike 2026-12-09, scratchpad tvstream.mjs)

Android, iOS, visionOS, androidVr and the web clients, with or without a web BotGuard PO token: every request past 1 MiB returned 403.

The TV client was tested as follows:
- Client: TVHTML5 `5.20260707`, deviceModel `UKS9800`, Tizen UA.
- Context: visitorData from the `GET https://www.youtube.com/tv` ytcfg.
- Request: tv player JS sts, then EJS solves `sig` and `n`.
- Wait for the ad (`length_seconds` or `skipOffsetMilliseconds`).
- Result: 10/10 songs readable in full, including AVPlayer-style `Range: bytes=0-`.
- Before the wait, the URL answers 403.

## Global Constraints

- Cost 0. No server. Personal use.
- iOS lock-screen playback stays (AVPlayer plays the URL directly).
- Only mp4/AAC audio (itag 140 or the best `audio/mp4`).
- UI strings stay Azerbaijani in `lib/l10n/strings.dart`.
- Maximum automation:
  - A weekly workflow refreshes the EJS scripts and the TV client constants from yt-dlp.
  - The app can pick up refreshed scripts from GitHub Pages without a reinstall.

## Review Focus

1. A track is played right after resolve. Playback must wait until `availableAt` and must not fail with 403.
2. The player JS version changes while the app runs. The preprocessed player is cached per player path, and a new path gets solved fresh.
3. The `/tv` session expires or visitorData is rejected (playability is not OK). Refresh the session once, then throw `SourceUnavailableException`.
4. The WebView JS engine fails to start or is slow. Resolve must time out with an error state, never hang the queue.
5. A download starts right after resolve. It must wait for `availableAt` too.

---

### Task 1: TV client parsers (`lib/source/tv_client.dart`)
Pure functions, tested with the fixtures `test/fixtures/yt_tv_page.html`, `yt_player_sts.js` and `yt_tv_player.json`:
- `Map<String, dynamic> tvContextFrom(String html, TvClientConfig cfg)`: the INNERTUBE_CONTEXT with cfg overrides.
- `String? playerPathFrom(String html)`.
- `int? stsFrom(String playerJs)`.
- `TvFormat? bestAudio(Map json)`: mp4 only.
- `Duration adWait(Map json)`.
- `Uri streamUrl(TvFormat f, {String? sig, String? n})`.

### Task 2: EJS solver (`lib/source/ejs_solver.dart`)
- `abstract class JsEngine { Future<String> run(String js); }`
- `EjsSolver(engine, loadScripts)` with `solve(playerPath, playerJs, sig:, n:)`.
- The player text is sent once per path. JS keeps the preprocessed player in `globalThis.__musiqiPre`.
- Tests:
  - a fake engine checks the input shape and output parsing;
  - a live test runs the real EJS through `node`.

### Task 3: `TvStreamResolver` (`lib/source/tv_resolver.dart`)
- Caches the session for 6 h and the player JS per path.
- Resolve flow: player request, then solve, then a `ResolvedStream` with `availableAt` set to now plus the ad wait.
- On a playability failure, refresh the session once.
- `YoutubeSource` uses it. youtube_explode is removed.

### Task 4: Wait and prefetch
- `ResolvedStream.availableAt` is added.
- `PlayerController` awaits `availableAt` before `setUrl`, and prefetches the next track after a track starts.
- `DownloadService` awaits `availableAt`.
- Resolve gets a 20 s timeout.

### Task 5: WebView engine and assets
- `WebViewJsEngine` (HeadlessInAppWebView) and `YtAssets`: bundled `assets/yt/*`, with an override from `https://imaige.github.io/musiqi-app/yt/` that is cached in docs.
- Wire both in `main.dart`.
- Build Windows locally and play a track.

### Task 6: Automation
- `tool/update_yt_assets.py`: pulls yt-dlp and yt_dlp_ejs from PyPI and writes `assets/yt/`.
- Workflow `update-yt.yml`, weekly: opens a PR, dispatches CI, and sets auto-merge.
- `release.yml` publishes `assets/yt` to Pages.
- The live test covers the resolver.

### Task 7: Release and verify
- Push and watch the release.
- Report to the user.
