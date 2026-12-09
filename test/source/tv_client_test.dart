import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musiqi_app/source/tv_client.dart';

void main() {
  final html = File('test/fixtures/yt_tv_page.html').readAsStringSync();
  final playerJs = File('test/fixtures/yt_player_sts.js').readAsStringSync();
  final player = jsonDecode(File('test/fixtures/yt_tv_player.json').readAsStringSync())
      as Map<String, dynamic>;
  const cfg = TvClientConfig(
    clientVersion: '5.20260707',
    deviceModel: 'UKS9800',
    userAgent: 'Mozilla/5.0 (SMART-TV; Linux; Tizen 2.4.0) TV Safari/538.1',
  );

  test('context_from_tv_page_with_overrides', () {
    final ctx = tvContextFrom(html, cfg)!;
    final c = ctx['client'] as Map<String, dynamic>;
    expect(c['clientName'], 'TVHTML5');
    expect(c['clientVersion'], '5.20260707');
    expect(c['deviceModel'], 'UKS9800');
    expect(c['userAgent'], cfg.userAgent);
    expect(c['visitorData'], isA<String>());
    expect((c['visitorData'] as String).length, greaterThan(20));
  });

  test('context_missing_returns_null', () {
    expect(tvContextFrom('<html></html>', cfg), isNull);
  });

  test('player_path_and_sts', () {
    expect(playerPathFrom(html), matches(RegExp(r'^/s/player/\w+/tv-player-ias\.vflset/tv-player-ias\.js$')));
    expect(playerPathFrom('<html></html>'), isNull);
    expect(stsFrom(playerJs), 20794);
    expect(stsFrom('var a=1;'), isNull);
  });

  test('best_audio_is_mp4_with_cipher', () {
    final f = bestAudio(player)!;
    expect(f.itag, 140);
    expect(f.mimeType, startsWith('audio/mp4'));
    expect(f.sizeBytes, 2740282);
    expect(f.s, isNotNull);
    expect(f.sp, 'sig');
    expect(f.baseUrl.host, endsWith('googlevideo.com'));
    expect(f.n, isNotNull);
  });

  test('best_audio_none_when_no_mp4', () {
    final onlyWebm = {
      'streamingData': {
        'adaptiveFormats': [
          {'itag': 251, 'mimeType': 'audio/webm; codecs="opus"', 'bitrate': 1, 'url': 'https://a/b?n=x'}
        ]
      }
    };
    expect(bestAudio(onlyWebm), isNull);
    expect(bestAudio(const {}), isNull);
  });

  test('best_audio_plain_url_without_cipher', () {
    final plain = {
      'streamingData': {
        'adaptiveFormats': [
          {'itag': 140, 'mimeType': 'audio/mp4', 'bitrate': 5, 'contentLength': '9', 'url': 'https://r.googlevideo.com/videoplayback?a=1&n=abc'},
          {'itag': 139, 'mimeType': 'audio/mp4', 'bitrate': 2, 'url': 'https://r.googlevideo.com/videoplayback?a=2'},
        ]
      }
    };
    final f = bestAudio(plain)!;
    expect(f.itag, 140);
    expect(f.s, isNull);
    expect(f.n, 'abc');
  });

  test('ad_wait_from_length_or_skip_offset', () {
    expect(adWait(player), const Duration(seconds: 6));
    final skip = {
      'adPlacements': [
        {
          'adPlacementRenderer': {
            'config': {'adPlacementConfig': {'kind': 'AD_PLACEMENT_KIND_START'}},
            'renderer': {
              'instreamVideoAdRenderer': {'playerVars': 'length_seconds=30', 'skipOffsetMilliseconds': 5000}
            }
          }
        },
        {
          'adPlacementRenderer': {
            'config': {'adPlacementConfig': {'kind': 'AD_PLACEMENT_KIND_END'}},
            'renderer': {'instreamVideoAdRenderer': {'playerVars': 'length_seconds=15'}}
          }
        }
      ]
    };
    expect(adWait(skip), const Duration(seconds: 5));
    expect(adWait(const {}), Duration.zero);
  });

  test('ad_wait_from_ad_slots', () {
    final slots = {
      'adSlots': [
        {
          'adSlotRenderer': {
            'adSlotMetadata': {'triggerEvent': 'SLOT_TRIGGER_EVENT_BEFORE_CONTENT'},
            'fulfillmentContent': {
              'fulfilledLayout': {
                'playerBytesAdLayoutRenderer': {
                  'renderingContent': {
                    'instreamVideoAdRenderer': {'playerVars': 'length_seconds=7'}
                  }
                }
              }
            }
          }
        }
      ]
    };
    expect(adWait(slots), const Duration(seconds: 7));
  });

  test('stream_url_applies_sig_and_n', () {
    final f = TvFormat(
      itag: 140,
      mimeType: 'audio/mp4',
      bitrate: 1,
      baseUrl: Uri.parse('https://r.googlevideo.com/videoplayback?a=1&n=raw'),
      s: 'cipher',
      sp: 'sig',
      n: 'raw',
    );
    final u = streamUrl(f, sig: 'SOLVED', n: 'fast');
    expect(u.queryParameters['sig'], 'SOLVED');
    expect(u.queryParameters['n'], 'fast');
    expect(u.queryParameters['a'], '1');
    final plain = streamUrl(TvFormat(itag: 140, mimeType: 'audio/mp4', bitrate: 1, baseUrl: Uri.parse('https://x/y?n=raw'), n: 'raw'), n: 'z');
    expect(plain.queryParameters.containsKey('sig'), isFalse);
    expect(plain.queryParameters['n'], 'z');
  });
}
