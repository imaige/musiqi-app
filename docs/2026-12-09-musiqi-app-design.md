# MusiqiApp - dizayn senedi

Tarix: 2026-12-09
Status: tesdiqlendi (2026-12-09). GitHub hesabi var, iPhone-da basqa sideload proqram yoxdur (3 slot limiti problem deyil).

## 1. Niye ve ne

Istifadeci YouTube Music / Spotify evezine oz sexsi musiqi platformasini isteyir.
Mahninin adini yazir, proqram internetde tapir, online calir, isteyende yukleyir ve internetsiz calir.
iPhone-da (esas) ve Windows PC-de isleyir. Yalniz ozu ucun, paylasilmir.

Esas teleblerin (istifadecinin sozleri ile):
- iPhone kilidli olanda musiqi davam etsin.
- Platforma YouTube olmaya biler, amma istediyi mahnini tapmalidir.
- Xerc 0 olmalidir.
- "Gic gic islerle meni yorma": ne avtomatlasa bilerse avtomatlassin, yenilemeler ozu getsin.

## 2. Meqsedler

- G1. Axtaris: mahni / ifaci adi ile axtaris, 1-3 saniyede netice.
- G2. Online calma: axtaris neticesine toxun, calsin.
- G3. Arxa fon: iPhone kilidli, ekran sonuk, basqa proqramda olanda calma davam edir. Kilid ekraninda ve Control Center-de ad, sekil, play/pause/next/prev, irelileme. AirPods duymeleri isleyir.
- G4. Yukleme: mahnini (ve butov playlisti) telefona yukle, internetsiz cal.
- G5. Kitabxana: beyenilenler, playlistler, yuklenenler, son dinlenenler.
- G6. Novbe: novbeye elave et, qaristir (shuffle), tekrar (repeat one/all).
- G7. Offline rejim: internet yoxdursa proqram ozu yuklenenlere kecir, xeta gostermir.
- G8. Windows versiyasi: eyni funksiyalar PC-de.
- G9. Avtomatlasdirma: build, release, iPhone-da proqram yenilemesi, asililiq yenilemeleri, menbe sinmasini askar etmek - hamisi istifadecinin elinden kenar.

## 3. Meqsed olmayanlar (v1)

- Cihazlar arasi sinxronizasiya (telefonda beyenilen PC-de gorunmur). v2 namizedi.
- Lyrics, podcast, video calma.
- Basqalari ile paylasma, hesablar, login.
- App Store-a cixmaq.
- Android versiyasi (kod imkan verir, amma build/test edilmir).

## 4. Anti-meqsedler (texniki isleyir, amma ugursuzluqdur)

- Kilid ekraninda 30 saniyeden sonra dayanan calma.
- Her hefte istifadecinin elle ne ise etmeli olmasi (kabel qos, fayl kocur, build et).
- Pul teleb eden hec bir addim (Apple Developer 99$, pullu server, pullu API).
- Proqram aciq qalib reklam / tracking.

## 5. Mehdudiyyetler

- PC Windows-dur, Mac yoxdur. iOS build yalniz buludda (GitHub Actions macOS runner).
- iPhone-a qurulus: SideStore + pulsuz Apple ID. Imza 7 gun kecerlidir, SideStore telefonda fonda yenileyir. Pulsuz Apple ID ile eyni anda maksimum 3 aktiv sideload proqram (SideStore ozu daxil).
- Server yoxdur. Axtaris ve stream URL alma birbasa proqramin icinde.
- iOS AVPlayer webm/opus calmir. Yalniz AAC/m4a (YouTube itag 140 ve oxsar) stream-ler secilir.
- YouTube oz daxili API-sini vaxtasiri deyisir. Kitabxana sinanda tez yenilenmelidir (G9).
- Huquqi qeyd: YouTube-dan yukleme YouTube ToS-una ziddir. Sexsi istifade, paylasilmir.

## 6. Yanasmalar

| Yanasma | Ne verir | Niye secilmedi / secildi |
|---|---|---|
| A. Flutter native app, iOS + Windows, serversiz | Arxa fon calma, offline, bir kod iki platforma, 0 xerc | SECILDI (istifadeci) |
| B. Hazir open-source klient (Metrolist) + SideStore | 1 saata hazir | Istifadeci "oz platformam olsun" dedi, deyisdirmek olmur, iOS veziyyeti tesdiqsiz |
| C. PWA + ev PC-de yt-dlp server | En sade | iOS-da PWA kilid ekraninda calmani dayandirir (WebKit bug-lari, iOS 26 regressiya). Anti-meqsed 1 |

## 7. Arxitektura

### 7.1 Stack
- Flutter (stable), Dart.
- Menbe: `youtube_explode_dart` (axtaris, metadata, audio stream manifest).
- Calma: `just_audio` + `audio_service` (iOS lock screen / Control Center / remote commands). Windows ucun `just_audio_media_kit`.
- DB: `drift` + `sqlite3_flutter_libs` (iOS ve Windows eyni).
- Yukleme: `dio` (resume, progress), fayllar app documents qovlugunda.
- State: `riverpod`.
- Internet yoxlamasi: `connectivity_plus`.
- iOS Info.plist: `UIBackgroundModes = audio`, AVAudioSession category `playback`.

### 7.2 Menbe qati (sinmaya qarsi)
`MusicSource` interfeysi: `search(q)`, `resolveStream(id)`, `related(id)`.
- Birinci: `YoutubeSource` (youtube_explode_dart).
- Fallback zenciri `resolveStream` ucun: ferqli YouTube klient tipleri (ios / android / tv) ardicil sinanir. Hamisi sinarsa istifadeciye "menbe muveqqeti islemir" mesaji, yuklenenler isleyir.
- v1.1: `SoundCloudSource` fallback olaraq ayni interfeysle (YouTube tapmasa ve ya sinsa).
- Stream URL-ler mueyyen muddetden sonra kecersiz olur: calmadan derhal evvel resolve edilir, cache 1 saatdan az.

### 7.3 Ekranlar (UI dili: Azerbaycan dili, tund tema, Spotify uslubu)
- Esas: son dinlenenler, beyenilenler qisa yolu, yuklenenler.
- Axtaris: input + neticeler (sekil, ad, ifaci, muddet). Her setirde: cal, novbeye, yukle, beyen.
- Kitabxana: Beyenilenler / Playlistler / Yuklenenler.
- Player: tam ekran (sekil, irelileme, duymeler, novbe) + alt mini-player.
- Offline olanda yuxarida "Offline" zolagi, axtaris gizli, yalniz yuklenenler.

### 7.4 Data
Cedveller: `tracks` (id, menbe, ad, ifaci, muddet, sekil url, lokal fayl yolu, lokal sekil yolu), `playlists`, `playlist_tracks`, `likes`, `history`.
Yuklenen mahninin sekli de lokal saxlanir (offline gorunsun).

## 8. Avtomatlasdirma (G9)

Repo: GitHub, istifadecinin hesabinda, PUBLIC (asagida sebeb).

GitHub Actions workflow-lar:
1. `ci.yml` - her push / PR: `flutter analyze` + `flutter test` (ubuntu).
2. `release.yml` - `main`-e her merge-de versiya avtomatik artir, sonra:
   - iOS: macos runner-de imzasiz `.ipa` build.
   - Windows: windows runner-de build + Inno Setup installer `.exe`.
   - GitHub Release yaradir, iki fayli elave edir.
   - `sidestore-source.json` faylini yenileyir (GitHub Pages-de). SideStore bu "source"-u izleyir ve telefonda yeni versiyani gosterir / qurur.
3. `smoke.yml` - her gun: real axtaris + stream resolve testi. Ardicil 2 gun sinsa GitHub Issue acir (GitHub runner IP-lerini YouTube bezen bloklayir, tek ugursuzluq yalanci siqnal ola biler). Istifadeciye GitHub bildirisi gelir, men duzeldirem.
4. Dependabot (pub + github-actions), heftelik. CI yasildirsa avtomatik merge, yeni release ozu cixir.

Proqram ici:
- iOS: SideStore source vasitesile yenilenir, imzani 7 gunluk fonda SideStore yenileyir.
- Windows: acilisda GitHub Releases-de yeni versiya yoxlayir, varsa "Yenile" duymesi installeri yukleyib isledir.

Niye public repo: public repoda GitHub Actions (macOS daxil) limitsiz pulsuzdur. Private-da macOS deqiqeleri 10x sayilir (ayda ~200 deqiqe, ~15 build). Hem de SideStore release fayllarini yalniz public URL-den yukleye bilir. Kodda hec bir sexsi melumat, acar, token olmayacaq.

## 9. Istifadecinin edeceyi (bir defelik, elden qacilmaz)

1. GitHub hesabi (yoxdursa yarat) ve PC-de `gh auth login` (men komandani verecem).
2. iPhone-a SideStore qurulusu: bir defe PC + kabel, pulsuz Apple ID ile. Men addim-addim teliamat hazirlayacam.
3. SideStore-da bizim source URL-ni elave etmek (1 klik).
4. iPhone-da Developer Mode acmaq (iOS teleb edir).

Bundan sonra elle hec ne lazim deyil.

## 10. Lokal muhit (meni aid)

- Flutter SDK `C:\Users\user\dev\flutter`-e qurulur (pulsuz).
- `gh` CLI winget ile.
- Visual Studio qurulmur: Windows build buludda olur. Lokal yoxlama `flutter analyze` + `flutter test` ile.
- Proyekt qovlugu: `C:\Users\user\Desktop\MusiqiApp`.

## 11. Merheleler

1. Skelet + menbe qati + axtaris + online calma + arxa fon (iOS-da kilid testi). Bu, esas risk noqtesidir, ilk yoxlanir.
2. Yukleme + offline rejim + kitabxana.
3. CI/CD + SideStore source + Windows installer + auto-update.
4. Smoke test + Dependabot auto-merge.
5. v1.1: SoundCloud fallback, "bu mahniya oxsar" radio (related).

## 12. Builder-in oz qerarina qalanlar

Builder yoxlamasinda men (Claude) verdiyim qerarlar:
- Windows installer imzasiz olacaq: ilk qurulusda SmartScreen "More info / Run anyway" xebardarligi bir defe cixir (imza pulludur).
- `audio_service` Windows-u desteklemir. Windows-da media duymeleri (klaviatura play/pause) `just_audio_media_kit` / SMTC ile, olmasa v1-de opsionaldir.
- Bundle id: `az.musiqiapp.player` tipli, sexsi melumatsiz.
- Dependabot auto-merge her defe yeni release cixarir. Bu normaldir, SideStore sadece yeni versiyani gosterir.

- Konkret paket versiyalari, qovluq strukturu, UI detallari (renglər, ikonlar).
- Versiya nomrelenmesi semasi.
- Proqramin adi ve ikonu (default: "MusiqiApp", sade ikon, istifadeci sonra deyise biler).

## 13. Riskler

- R1. YouTube stream-leri bloklayir (PO token / 403). Tesir: online calma ve yukleme durur. Azaltma: klient fallback zenciri, gundelik smoke test, tez kitabxana yenilemesi, v1.1 SoundCloud.
- R2. Apple sideload qaydalarini deyisir / SideStore isini dayandirir. Azaltma: AltStore (eyni pulsuz model) ehtiyat.
- R3. iOS-da lokal test yoxdur, her iOS deyisikliyi buludda build + istifadecinin telefonunda yoxlanir. Azaltma: mentiq Windows/test-de yoxlanir, iOS-a xas hisse (audio session) minimal.
