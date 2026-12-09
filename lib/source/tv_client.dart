import 'dart:convert';

/// YouTube TVHTML5 (Samsung Tizen) client constants. Mirrors yt-dlp's
/// `tv_samsung` client; refreshed weekly by `tool/update_yt_assets.py`.
class TvClientConfig {
  const TvClientConfig({
    required this.clientVersion,
    required this.deviceModel,
    required this.userAgent,
  });

  factory TvClientConfig.fromJson(Map<String, dynamic> j) => TvClientConfig(
        clientVersion: j['clientVersion'] as String,
        deviceModel: j['deviceModel'] as String,
        userAgent: j['userAgent'] as String,
      );

  static const fallback = TvClientConfig(
    clientVersion: '5.20260707',
    deviceModel: 'UKS9800',
    userAgent: 'Mozilla/5.0 (SMART-TV; Linux; Tizen 2.4.0) AppleWebKit/538.1 '
        '(KHTML, like Gecko) Version/2.4.0 TV Safari/538.1',
  );

  final String clientVersion;
  final String deviceModel;
  final String userAgent;
}

/// One adaptive format from a player response. When [s] is set the URL
/// needs a solved signature in query param [sp].
class TvFormat {
  const TvFormat({
    required this.itag,
    required this.mimeType,
    required this.bitrate,
    required this.baseUrl,
    this.sizeBytes,
    this.s,
    this.sp = 'signature',
    this.n,
  });

  final int itag;
  final String mimeType;
  final int bitrate;
  final Uri baseUrl;
  final int? sizeBytes;
  final String? s;
  final String sp;
  final String? n;
}

final _ytcfgRe = RegExp(r'ytcfg\.set\((\{.+?\})\);', dotAll: true);

/// INNERTUBE_CONTEXT from the `/tv` page with [cfg] applied, or null.
Map<String, dynamic>? tvContextFrom(String html, TvClientConfig cfg) {
  for (final m in _ytcfgRe.allMatches(html)) {
    Object? d;
    try {
      d = jsonDecode(m.group(1)!);
    } catch (_) {
      continue;
    }
    if (d is! Map<String, dynamic>) continue;
    final ctx = d['INNERTUBE_CONTEXT'];
    if (ctx is! Map<String, dynamic> || ctx['client'] is! Map) continue;
    final client = Map<String, dynamic>.from(ctx['client'] as Map)
      ..['clientName'] = 'TVHTML5'
      ..['clientVersion'] = cfg.clientVersion
      ..['deviceMake'] = 'Samsung'
      ..['deviceModel'] = cfg.deviceModel
      ..['userAgent'] = cfg.userAgent;
    return {...ctx, 'client': client};
  }
  return null;
}

final _playerRe = RegExp(r'/s/player/[\w-]+/[\w.-]+/[\w-]+\.js');

String? playerPathFrom(String html) => _playerRe.firstMatch(html)?.group(0);

final _stsRe = RegExp(r'(?:signatureTimestamp|sts)\s*:\s*(\d{5,8})');

int? stsFrom(String playerJs) => int.tryParse(_stsRe.firstMatch(playerJs)?.group(1) ?? '');

/// Highest-bitrate mp4 audio format, or null.
TvFormat? bestAudio(Map json) {
  final list = (json['streamingData'] is Map
          ? (json['streamingData'] as Map)['adaptiveFormats']
          : null) as List? ??
      const [];
  TvFormat? best;
  for (final f in list) {
    if (f is! Map) continue;
    final mime = f['mimeType'] as String? ?? '';
    if (!mime.startsWith('audio/mp4')) continue;
    final tf = _format(f, mime);
    if (tf == null) continue;
    if (best == null || tf.bitrate > best.bitrate) best = tf;
  }
  return best;
}

TvFormat? _format(Map f, String mime) {
  Uri? url;
  String? s;
  var sp = 'signature';
  if (f['url'] is String) {
    url = Uri.tryParse(f['url'] as String);
  } else if (f['signatureCipher'] is String) {
    final c = Uri.splitQueryString(f['signatureCipher'] as String);
    url = Uri.tryParse(c['url'] ?? '');
    s = c['s'];
    sp = c['sp'] ?? 'signature';
  }
  if (url == null || !url.hasScheme) return null;
  return TvFormat(
    itag: f['itag'] as int? ?? 0,
    mimeType: mime,
    bitrate: f['bitrate'] as int? ?? 0,
    baseUrl: url,
    sizeBytes: int.tryParse('${f['contentLength'] ?? ''}'),
    s: s,
    sp: sp,
    n: url.queryParameters['n'],
  );
}

/// Time YouTube makes a client wait before the stream URL works: the
/// skippable point (or full length) of pre-roll ads. Mirrors yt-dlp
/// `_get_available_at_timestamp`.
Duration adWait(Map json) {
  var ms = 0;
  void add(Object? r) {
    if (r is! Map) return;
    final ad = r['instreamVideoAdRenderer'];
    if (ad is! Map) return;
    final skip = ad['skipOffsetMilliseconds'];
    if (skip is num) {
      ms += skip.toInt();
      return;
    }
    final vars = Uri.splitQueryString(ad['playerVars'] as String? ?? '');
    final len = int.tryParse(vars['length_seconds'] ?? '');
    if (len != null) ms += len * 1000;
  }

  for (final p in json['adPlacements'] as List? ?? const []) {
    final r = p is Map ? p['adPlacementRenderer'] : null;
    if (r is! Map) continue;
    final kind = (((r['config'] as Map?)?['adPlacementConfig']) as Map?)?['kind'];
    if (kind == 'AD_PLACEMENT_KIND_START') add(r['renderer']);
  }
  for (final s in json['adSlots'] as List? ?? const []) {
    final r = s is Map ? s['adSlotRenderer'] : null;
    if (r is! Map) continue;
    if ((r['adSlotMetadata'] as Map?)?['triggerEvent'] != 'SLOT_TRIGGER_EVENT_BEFORE_CONTENT') {
      continue;
    }
    final layout = ((r['fulfillmentContent'] as Map?)?['fulfilledLayout'] as Map?)?[
        'playerBytesAdLayoutRenderer'] as Map?;
    final content = layout?['renderingContent'];
    add(content);
    final seq = (content is Map ? content['playerBytesSequentialLayoutRenderer'] : null) as Map?;
    for (final l in seq?['sequentialLayouts'] as List? ?? const []) {
      add(((l as Map?)?['playerBytesAdLayoutRenderer'] as Map?)?['renderingContent']);
    }
  }
  return Duration(milliseconds: ms);
}

/// Final stream URL with the solved signature and n param.
Uri streamUrl(TvFormat f, {String? sig, String? n}) {
  final q = Map<String, String>.from(f.baseUrl.queryParameters);
  if (sig != null) q[f.sp] = sig;
  if (n != null) q['n'] = n;
  return f.baseUrl.replace(queryParameters: q);
}
