import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/ejs_solver.dart';
import 'package:musiqi_app/source/music_source.dart';
import 'package:musiqi_app/source/tv_client.dart';
import 'package:musiqi_app/source/tv_resolver.dart';

void main() {
  final page = File('test/fixtures/yt_tv_page.html').readAsStringSync();
  final playerJs = File('test/fixtures/yt_player_sts.js').readAsStringSync();
  final playerJson = jsonDecode(File('test/fixtures/yt_tv_player.json').readAsStringSync())
      as Map<String, dynamic>;
  final now = DateTime(2026, 12, 9, 12);

  late List<Uri> gets;
  late List<(Map<String, String>, Map<String, dynamic>)> posts;
  late List<Map<String, dynamic>> responses;
  late List<String?> solvedPaths;

  TvStreamResolver make({String tvPage = ''}) => TvStreamResolver(
        getText: (url, headers) async {
          gets.add(url);
          expect(headers['User-Agent'], contains('SMART-TV'));
          if (url.path == '/tv') return tvPage.isEmpty ? page : tvPage;
          return playerJs;
        },
        postJson: (url, headers, body) async {
          posts.add((headers, body));
          return responses.isEmpty ? playerJson : responses.removeAt(0);
        },
        solve: (path, loadPlayer, {sig, n}) async {
          solvedPaths.add(path);
          expect(await loadPlayer(), playerJs);
          return (sig: sig == null ? null : 'SIG_OK', n: n == null ? null : 'N_OK');
        },
        config: () async => TvClientConfig.fallback,
        now: () => now,
      );

  setUp(() {
    gets = [];
    posts = [];
    responses = [];
    solvedPaths = [];
  });

  test('resolve_builds_solved_url_and_waits_for_ad', () async {
    final rs = await make().resolve('M6QL8kT4DGY');
    expect(rs.url.queryParameters['sig'], 'SIG_OK');
    expect(rs.url.queryParameters['n'], 'N_OK');
    expect(rs.url.host, endsWith('googlevideo.com'));
    expect(rs.mimeType, startsWith('audio/mp4'));
    expect(rs.sizeBytes, 2740282);
    expect(rs.availableAt, now.add(const Duration(seconds: 7)));
    expect(rs.expiresAt.isAfter(now), isTrue);
    expect(solvedPaths.single, startsWith('/s/player/'));
  });

  test('player_request_shape', () async {
    await make().resolve('M6QL8kT4DGY');
    final (headers, body) = posts.single;
    expect(headers['X-YouTube-Client-Name'], '7');
    expect(headers['X-YouTube-Client-Version'], '5.20260707');
    expect(headers['X-Goog-Visitor-Id'], isNotEmpty);
    expect(body['videoId'], 'M6QL8kT4DGY');
    expect(body['playbackContext']['contentPlaybackContext']['signatureTimestamp'], 20794);
    expect(body['context']['client']['clientName'], 'TVHTML5');
    expect(body['contentCheckOk'], isTrue);
  });

  test('session_and_player_cached', () async {
    final r = make();
    await r.resolve('a');
    await r.resolve('b');
    expect(gets.where((u) => u.path == '/tv'), hasLength(1));
    expect(gets.where((u) => u.path.startsWith('/s/player/')), hasLength(1));
    expect(posts, hasLength(2));
  });

  test('unplayable_refreshes_session_once_then_throws', () async {
    final r = make();
    await r.resolve('a');
    final bad = {
      'playabilityStatus': {'status': 'LOGIN_REQUIRED', 'reason': 'bot'}
    };
    responses = [bad, playerJson];
    await r.resolve('b'); // retried with a fresh session
    expect(gets.where((u) => u.path == '/tv'), hasLength(2));
    responses = [bad, bad];
    await expectLater(r.resolve('c'), throwsA(isA<SourceUnavailableException>()));
  });

  test('missing_tv_config_throws', () async {
    await expectLater(make(tvPage: '<html>nothing</html>').resolve('a'),
        throwsA(isA<SourceUnavailableException>()));
  });

  test('no_mp4_audio_throws', () async {
    responses = [
      {
        'playabilityStatus': {'status': 'OK'},
        'streamingData': {'adaptiveFormats': []}
      }
    ];
    await expectLater(make().resolve('a'), throwsA(isA<SourceUnavailableException>()));
  });

  test('solver_failure_surfaces', () async {
    final r = TvStreamResolver(
      getText: (url, _) async => url.path == '/tv' ? page : playerJs,
      postJson: (a, b, c) async => playerJson,
      solve: (a, b, {sig, n}) async => throw EjsException('boom'),
      config: () async => TvClientConfig.fallback,
      now: () => now,
    );
    await expectLater(r.resolve('a'), throwsA(isA<EjsException>()));
  });
}
