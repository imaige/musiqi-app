/// YouTube API clients tried in order for stream URLs. Only clients that
/// work WITHOUT a JS challenge solver (iOS has no deno). Chosen by
/// tool/music_search_spike.dart on 2026-12-09: android 10/10,
/// androidSdkless 10/10, androidVr 0/10, ios 0/10.
const youtubeClientOrder = ['android', 'androidSdkless'];
