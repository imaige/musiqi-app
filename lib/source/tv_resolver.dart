import 'ejs_solver.dart';
import 'music_source.dart';
import 'tv_client.dart';

typedef GetText = Future<String> Function(Uri url, Map<String, String> headers);
typedef PostJson = Future<Map<String, dynamic>> Function(
    Uri url, Map<String, String> headers, Map<String, dynamic> body);
typedef SolveChallenges = Future<EjsSolution> Function(
    String playerPath, Future<String> Function() loadPlayer,
    {String? sig, String? n});

class _Session {
  _Session(this.context, this.playerPath, this.sts, this.createdAt);
  final Map<String, dynamic> context;
  final String playerPath;
  final int sts;
  final DateTime createdAt;
  String get visitorData => (context['client'] as Map)['visitorData'] as String? ?? '';
  String get clientVersion => (context['client'] as Map)['clientVersion'] as String;
}

/// Resolves YouTube audio stream URLs through the TVHTML5 (Samsung)
/// client: needs no PO token, only solved `sig` / `n` challenges.
class TvStreamResolver {
  TvStreamResolver({
    required this.getText,
    required this.postJson,
    required this.solve,
    required this.config,
    DateTime Function()? now,
    this.sessionTtl = const Duration(hours: 6),
  }) : _now = now ?? DateTime.now;

  static final _base = Uri.parse('https://www.youtube.com');

  final GetText getText;
  final PostJson postJson;
  final SolveChallenges solve;
  final Future<TvClientConfig> Function() config;
  final Duration sessionTtl;
  final DateTime Function() _now;

  _Session? _session;
  final _players = <String, Future<String>>{};

  Future<String> _player(String path, String ua) => _players[path] ??=
      getText(_base.resolve(path), {'User-Agent': ua}).catchError((Object e) {
        _players.remove(path);
        throw e;
      });

  Future<_Session> _getSession({bool fresh = false}) async {
    final s = _session;
    if (!fresh && s != null && _now().difference(s.createdAt) < sessionTtl) return s;
    final cfg = await config();
    final html = await getText(_base.resolve('/tv'), {'User-Agent': cfg.userAgent});
    final ctx = tvContextFrom(html, cfg);
    final path = playerPathFrom(html);
    if (ctx == null || path == null) {
      throw const SourceUnavailableException('tv config not found');
    }
    final sts = stsFrom(await _player(path, cfg.userAgent));
    if (sts == null) throw const SourceUnavailableException('signatureTimestamp not found');
    return _session = _Session(ctx, path, sts, _now());
  }

  Future<Map<String, dynamic>> _playerResponse(_Session s, String id) async {
    final ua = (s.context['client'] as Map)['userAgent'] as String;
    return postJson(
      _base.resolve('/youtubei/v1/player?prettyPrint=false'),
      {
        'Content-Type': 'application/json',
        'User-Agent': ua,
        'X-Goog-Visitor-Id': s.visitorData,
        'X-YouTube-Client-Name': '7',
        'X-YouTube-Client-Version': s.clientVersion,
        'Origin': 'https://www.youtube.com',
      },
      {
        'context': s.context,
        'videoId': id,
        'playbackContext': {
          'contentPlaybackContext': {
            'signatureTimestamp': s.sts,
            'html5Preference': 'HTML5_PREF_WANTS',
          }
        },
        'contentCheckOk': true,
        'racyCheckOk': true,
      },
    );
  }

  static bool _playable(Map<String, dynamic> j) =>
      (j['playabilityStatus'] as Map?)?['status'] == 'OK';

  Future<ResolvedStream> resolve(String id) async {
    var s = await _getSession();
    var j = await _playerResponse(s, id);
    if (!_playable(j)) {
      s = await _getSession(fresh: true);
      j = await _playerResponse(s, id);
      if (!_playable(j)) {
        final p = j['playabilityStatus'] as Map?;
        throw SourceUnavailableException('${p?['status']}: ${p?['reason']}');
      }
    }
    final f = bestAudio(j);
    if (f == null) throw SourceUnavailableException('no mp4 audio for $id');
    final ua = (s.context['client'] as Map)['userAgent'] as String;
    final solved = await solve(s.playerPath, () => _player(s.playerPath, ua), sig: f.s, n: f.n);
    final url = streamUrl(f, sig: solved.sig, n: solved.n);
    final now = _now();
    return ResolvedStream(
      url: url,
      mimeType: f.mimeType,
      sizeBytes: f.sizeBytes,
      expiresAt: expiryOf(url, now),
      availableAt: now.add(adWait(j) + const Duration(seconds: 1)),
    );
  }
}

/// Expiry = `expire` URL param, capped at [now] + 1 hour.
DateTime expiryOf(Uri url, [DateTime? now]) {
  final cap = (now ?? DateTime.now()).add(const Duration(hours: 1));
  final e = int.tryParse(url.queryParameters['expire'] ?? '');
  if (e == null) return cap;
  final t = DateTime.fromMillisecondsSinceEpoch(e * 1000);
  return t.isBefore(cap) ? t : cap;
}
