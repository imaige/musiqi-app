# MusiqiApp v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Personal Spotify-like music app (iOS + Windows): search, stream, lock-screen playback, download, offline, with fully automated build/release/update.

**Architecture:** One Flutter app, no backend. A `MusicSource` interface hides YouTube (youtube_explode_dart, JS-solver-free clients only). `just_audio` + `audio_service` give background/lock-screen playback. Drift SQLite holds the library, `dio` downloads AAC files to app documents. GitHub Actions builds an unsigned IPA (macOS runner) and a Windows installer, publishes Releases and a SideStore source on GitHub Pages.

**Tech Stack:** Flutter 3.50.2 / Dart 3.14.2, youtube_explode_dart ^3.1.0, just_audio ^0.10.6, audio_service ^0.18.19, audio_session ^0.2.4, just_audio_media_kit ^2.1.0 + media_kit_libs_windows_audio ^1.0.9, drift ^2.35.4 + drift_flutter ^0.3.1 (sqlite3 3.x, NOT sqlite3_flutter_libs: EOL), dio ^5.11.1, flutter_riverpod ^3.5.0, connectivity_plus ^7.3.2, path_provider ^2.1.6, cached_network_image ^4.1.1, package_info_plus ^10.2.2, url_launcher ^6.3.3, dev: drift_dev, build_runner, mocktail.

**Spec:** `docs/2026-12-09-musiqi-app-design.md`

## Global Constraints

- Cost 0: no paid service, no Apple Developer account, no server.
- iOS playback continues when locked: `UIBackgroundModes` = `audio`, AVAudioSession category `playback`.
- Only AAC / mp4 audio streams (iOS AVPlayer cannot play webm/opus).
- Only YouTube clients that need no JS solver (no deno on iOS). Start set: `YoutubeApiClient.androidVr`, `YoutubeApiClient.ios`; Task 2 spike decides the final ordered list.
- Stream URLs resolved right before play, cached under 1 hour.
- UI language Azerbaijani, all strings in `lib/l10n/strings.dart`. Dark theme.
- Bundle id `az.musiqiapp.player`, Dart package `musiqi_app`, display name `MusiqiApp`.
- Repo PUBLIC on the user's GitHub. No secrets, tokens, personal data in code.
- Version: `1.0.<github.run_number>` set by CI, never by hand.
- Local machine has no Visual Studio and no Xcode: local checks are `flutter analyze` + `flutter test` only. Flutter at `C:\Users\user\dev\flutter\bin`.

## Review Focus

1. Paused > 1 hour then play: stream URL expired. Expect re-resolve and resume at same position, not an error. (Task 4 test `resumes_after_url_expiry`)
2. Network drops while streaming a non-downloaded track. Expect pause + Azerbaijani message, app keeps working, downloaded tracks still play. (Task 4 test `stream_error_pauses_and_reports`)
3. Download interrupted (network loss / app killed). Expect partial `.part` file never counted as downloaded, retry works. (Task 7 test `interrupted_download_not_marked`)
4. Empty query, whitespace, Azerbaijani letters (e.g. "Sevda Elekberzade" with special letters), zero results. Expect no request for empty, message for zero results, no crash. (Task 3 test `search_edge_inputs`)
5. Phone call / Siri interrupts playback. Expect pause, then resume when interruption ends. (Task 4 test `interruption_pauses_and_resumes`)

---

### Task 1: Scaffold, repo, CI

**Files:**
- Create: Flutter project in `C:\Users\user\Desktop\MusiqiApp` (`flutter create --org az.musiqiapp --project-name musiqi_app --platforms ios,windows .`)
- Create: `.github/workflows/ci.yml`, `.gitignore`, `README.md`
- Modify: `ios/Runner/Info.plist` (CFBundleDisplayName `MusiqiApp`, `UIBackgroundModes` [`audio`]), `ios/Runner.xcodeproj` bundle id `az.musiqiapp.player`
- Test: `test/smoke_test.dart`

**Interfaces:**
- Produces: package `musiqi_app`, `lib/main.dart` with `MusiqiApp` root widget.

- [ ] Step 1: `flutter create` as above, add dependencies from Tech Stack, `flutter pub get` succeeds.
- [ ] Step 2: Set Info.plist keys and bundle id as above.
- [ ] Step 3: `test/smoke_test.dart`: pumps `MusiqiApp`, expects text `MusiqiApp`. Run `flutter test` - PASS.
- [ ] Step 4: `ci.yml`: on push/PR, ubuntu-latest, `subosito/flutter-action` stable, `flutter pub get`, `dart run build_runner build -d`, `flutter analyze`, `flutter test --exclude-tags live`.
- [ ] Step 5: `git init`, commit, `gh repo create musiqi-app --public --source . --push`. CI run green (`gh run watch`).

### Task 2: Source spike (risk check, throwaway script, keeps result)

**Files:**
- Create: `tool/source_spike.dart`

- [ ] Step 1: Script searches "Sami Yusuf Hasbi Rabbi" and 2 other queries, for top result calls `getManifest(id, ytClients: [c])` for each client in `[androidVr, ios, tv, safari, android]` separately, prints which clients return audioOnly streams with `container == StreamContainer.mp4`, then downloads first 256 KB of that stream (HTTP 200/206 = OK).
- [ ] Step 2: Run `dart run tool/source_spike.dart` on Windows. Record working clients, in order, into Global Constraints of this plan and into `lib/source/youtube_clients.dart` (Task 3).
- [ ] Step 3: If zero clients work without solver: STOP, report to user (design risk R1 fires, SoundCloud moves into v1).
- [ ] Step 4: Commit.

### Task 3: Source layer

**Files:**
- Create: `lib/source/track.dart`, `lib/source/music_source.dart`, `lib/source/youtube_source.dart`, `lib/source/youtube_clients.dart`, `lib/source/stream_cache.dart`
- Test: `test/source/youtube_source_test.dart`, `test/source/stream_cache_test.dart`, `test/live/youtube_live_test.dart` (tag `live`)

**Interfaces:**
- Produces:
  - `class Track { final String id; final String source; final String title; final String artist; final Duration? duration; final String thumbUrl; }` (+ `toJson/fromJson`, equality by `source+id`)
  - `class ResolvedStream { final Uri url; final String mimeType; final int? sizeBytes; final DateTime expiresAt; }`
  - `abstract class MusicSource { Future<List<Track>> search(String query); Future<ResolvedStream> resolveStream(String id); }`
  - `class YoutubeSource implements MusicSource` (ctor takes `YoutubeExplode` for testing)
  - `class SourceUnavailableException implements Exception`
  - `class StreamCache { ResolvedStream? get(String id); void put(String id, ResolvedStream s); }` (entry invalid when `expiresAt` - now < 5 min)

- [ ] Step 1: Tests with mocktail fake `YoutubeExplode`: `search_maps_results` (title/artist/duration/thumb mapped), `search_edge_inputs` (empty and whitespace return `[]` without calling client, zero results return `[]`, Azerbaijani letters passed unchanged), `resolve_prefers_mp4_audio` (webm ignored, highest-bitrate mp4 chosen), `resolve_falls_back_clients` (first client throws, second used), `resolve_all_fail_throws_SourceUnavailable`. StreamCache: `expired_entry_returns_null`.
- [ ] Step 2: Run - FAIL.
- [ ] Step 3: Implement. `expiresAt` = parse `expire` query param of stream URL, else now + 1h, capped at now + 1h. Search uses `yt.search.search(query)`, videos only, artist = channel/author with " - Topic" stripped.
- [ ] Step 4: Run - PASS. `flutter test --tags live test/live` passes locally (real network).
- [ ] Step 5: Commit.

### Task 4: Player

**Files:**
- Create: `lib/player/audio_handler.dart`, `lib/player/player_controller.dart`, `lib/player/queue_state.dart`
- Modify: `lib/main.dart` (`AudioService.init`, `AudioSession` config `AudioSessionConfiguration.music()`, `JustAudioMediaKit.ensureInitialized()` on Windows)
- Test: `test/player/player_controller_test.dart`

**Interfaces:**
- Consumes: `Track`, `MusicSource.resolveStream`, `StreamCache`, and (from Task 7, optional at this point) `String? localPathFor(Track)` passed as a function.
- Produces:
  - `class MusiqiAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler` (maps play/pause/skip/seek to controller, publishes `MediaItem` with title/artist/artUri)
  - `class PlayerController` with `Future<void> playTracks(List<Track> tracks, {int start = 0})`, `void enqueue(Track t)`, `Future<void> next()`, `Future<void> previous()`, `void setShuffle(bool on)`, `void setRepeat(RepeatMode m)`, `Stream<QueueState> get state`
  - `enum RepeatMode { off, one, all }`, `class QueueState { List<Track> queue; int index; bool playing; Duration position; String? error; }`
  - Riverpod `playerControllerProvider`

- [ ] Step 1: Tests with fake player interface (`AudioBackend` wrapping `AudioPlayer`, faked): `plays_local_file_when_available`, `resolves_stream_when_not_local`, `next_previous_and_repeat_modes`, `shuffle_keeps_current_track`, `resumes_after_url_expiry` (play after expiry calls resolve again, seeks to saved position), `stream_error_pauses_and_reports` (backend error sets `QueueState.error` to Azerbaijani text, playing=false), `interruption_pauses_and_resumes` (interruption begin pause, end with shouldResume resumes).
- [ ] Step 2: Run - FAIL.
- [ ] Step 3: Implement. Load one track at a time (`setAudioSource` per track, resolve just in time); auto-advance on `ProcessingState.completed` respecting RepeatMode.
- [ ] Step 4: Run - PASS.
- [ ] Step 5: Commit.

### Task 5: Core UI (search, mini player, full player)

**Files:**
- Create: `lib/l10n/strings.dart`, `lib/ui/theme.dart`, `lib/ui/home_shell.dart` (bottom nav: Esas / Axtaris / Kitabxana), `lib/ui/search_screen.dart`, `lib/ui/track_tile.dart`, `lib/ui/mini_player.dart`, `lib/ui/player_screen.dart`
- Test: `test/ui/search_screen_test.dart`, `test/ui/player_screen_test.dart`

**Interfaces:**
- Consumes: `MusicSource` via `musicSourceProvider`, `playerControllerProvider`.
- Produces: `TrackTile(track, {onPlay, onEnqueue, onDownload, onLike})` reused by Tasks 6-8.

- [ ] Step 1: Widget tests with fake source/controller: typing + submit shows results, tap plays, zero results shows `S.noResults`, mini player shows current title, player screen buttons call controller.
- [ ] Step 2: Run - FAIL. Step 3: Implement (search debounced 400 ms, thumbnails via cached_network_image). Step 4: Run - PASS.
- [ ] Step 5: Commit.

### Task 6: Release pipeline + SideStore source + lock-screen check on iPhone

**Files:**
- Create: `.github/workflows/release.yml`, `tool/make_sidestore_source.dart`, `assets/icon.png` (simple generated icon), `docs/SIDESTORE_QURULUS.md` (user guide, Azerbaijani, no special letters)
- Test: `test/tool/make_sidestore_source_test.dart`

**Interfaces:**
- Produces: GitHub Release `v1.0.<run>` with `MusiqiApp.ipa`, `MusiqiApp-Setup.exe` (Windows added in Task 9). Pages URL `https://<user>.github.io/musiqi-app/source.json`.

- [ ] Step 1: Test: `make_sidestore_source` given version/url/size/date outputs JSON with `name`, `identifier` `az.musiqiapp.source`, `apps[0].bundleIdentifier` `az.musiqiapp.player`, `apps[0].versions[0]` {version, date, downloadURL, size}, newest first, keeps previous versions.
- [ ] Step 2: FAIL, implement, PASS.
- [ ] Step 3: `release.yml`: on push to main (after CI job passes) + `workflow_dispatch`. Job `ios` on `macos-latest`: `flutter build ios --release --no-codesign --build-name 1.0.${{github.run_number}} --build-number ${{github.run_number}}`, zip `Payload/Runner.app` to `MusiqiApp.ipa`. Job `publish`: `gh release create`, run source tool, deploy `source.json` to Pages (`actions/upload-pages-artifact` + `actions/deploy-pages`).
- [ ] Step 4: Push, `gh run watch` green, `curl` source.json returns version.
- [ ] Step 5: User installs SideStore per `docs/SIDESTORE_QURULUS.md`, adds source, installs app. Check with user: search, play, LOCK PHONE 5 minutes, control center buttons, AirPods. Any failure: back to Task 4, fix audio session.
- [ ] Step 6: Commit.

### Task 7: Library DB + downloads

**Files:**
- Create: `lib/data/db.dart` (drift tables `tracks`, `playlists`, `playlist_tracks`, `likes`, `history`), `lib/data/library_repo.dart`, `lib/download/download_service.dart`
- Test: `test/data/library_repo_test.dart` (in-memory `NativeDatabase.memory()`), `test/download/download_service_test.dart`

**Interfaces:**
- Produces:
  - `LibraryRepo`: `Future<void> like(Track t)`, `unlike(String key)`, `Stream<List<Track>> watchLikes()`, `createPlaylist(String name) -> Future<int>`, `addToPlaylist(int id, Track t)`, `removeFromPlaylist(int id, String key)`, `Stream<List<Playlist>> watchPlaylists()`, `Stream<List<Track>> watchPlaylist(int id)`, `addHistory(Track t)` (max 200 rows), `Stream<List<Track>> watchHistory()`, `Stream<List<Track>> watchDownloads()`, `String? localPathFor(Track t)` (sync, in-memory index)
  - `DownloadService`: `Future<void> download(Track t)`, `Future<void> downloadAll(List<Track> ts)` (max 2 parallel), `Future<void> delete(Track t)`, `Stream<Map<String, double>> progress`
- Files: `<appDocs>/music/<source>_<id>.m4a`, `<appDocs>/art/<source>_<id>.jpg`; written as `.part`, renamed on success.

- [ ] Step 1: Tests: like/unlike, playlist CRUD + order, history cap 200, `interrupted_download_not_marked` (dio throws midway: no row marked, `.part` deleted, retry succeeds), `duplicate_download_ignored`, `delete_while_playing` (delete waits/stops current track then removes file).
- [ ] Step 2: FAIL. Step 3: Implement. Step 4: PASS.
- [ ] Step 5: Wire `localPathFor` into `PlayerController` (Task 4 interface) and download/like buttons in `TrackTile`.
- [ ] Step 6: Commit.

### Task 8: Library + Home screens, offline mode

**Files:**
- Create: `lib/ui/library_screen.dart` (tabs Beyenilenler / Playlistler / Yuklenenler), `lib/ui/playlist_screen.dart` (with "Hamisini yukle"), `lib/ui/home_screen.dart` (son dinlenenler, yuklenenler), `lib/net/connectivity.dart` (`onlineProvider`: `Stream<bool>`)
- Test: `test/ui/offline_test.dart`, `test/ui/library_screen_test.dart`

- [ ] Step 1: Tests: offline shows `S.offlineBanner`, search tab disabled, non-downloaded tracks greyed and not playable, downloaded play; library tabs list items from fake repo.
- [ ] Step 2: FAIL. Step 3: Implement. Step 4: PASS.
- [ ] Step 5: Commit (release pipeline ships it to phone automatically).

### Task 9: Windows build, installer, in-app update

**Files:**
- Create: `windows/installer.iss`, `lib/update/update_checker.dart`, `lib/ui/update_banner.dart`
- Modify: `.github/workflows/release.yml` (job `windows` on `windows-latest`: `flutter build windows --release`, `iscc windows/installer.iss` with version, upload `MusiqiApp-Setup.exe`)
- Test: `test/update/update_checker_test.dart`

**Interfaces:**
- Produces: `UpdateChecker.check(currentVersion) -> Future<UpdateInfo?>` (GitHub API `repos/<owner>/musiqi-app/releases/latest`, compare semver), `UpdateInfo { String version; Uri installerUrl; }`. Windows only shows banner "Yeni versiya var", button downloads installer to temp and runs it. iOS hides banner (SideStore updates).

- [ ] Step 1: Tests: newer version returns info, same/older returns null, network error returns null silently.
- [ ] Step 2: FAIL. Step 3: Implement. Step 4: PASS.
- [ ] Step 5: Push, release has both files, install on this PC once (SmartScreen "Run anyway"), app plays.
- [ ] Step 6: Commit.

### Task 10: Self-maintenance (smoke test + dependency auto-update)

**Files:**
- Create: `.github/workflows/smoke.yml`, `.github/dependabot.yml`, `.github/workflows/automerge.yml`

- [ ] Step 1: `smoke.yml`: cron daily 06:00 UTC + dispatch, runs `flutter test --tags live`. On failure: if previous scheduled run also failed (`gh run list --workflow smoke.yml --limit 2`), open issue "Menbe sinib" (skip if open issue with that title exists). On success: close that issue.
- [ ] Step 2: `dependabot.yml`: ecosystems `pub` and `github-actions`, weekly. `automerge.yml`: for dependabot PRs `gh pr merge --auto --squash` (requires repo setting "Allow auto-merge" + branch protection requiring CI: set via `gh api`).
- [ ] Step 3: Trigger smoke via `gh workflow run smoke.yml`, green. Commit.

## Out of this plan (v1.1, separate plan)

SoundCloud fallback source, "oxsar mahnilar" radio (related), cross-device sync.
