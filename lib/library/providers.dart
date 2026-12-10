import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/library_repo.dart';
import '../download/download_service.dart';
import '../source/track.dart';

/// Overridden in main() / tests.
final libraryRepoProvider =
    Provider<LibraryRepo>((ref) => throw UnimplementedError('libraryRepoProvider'));
final downloadServiceProvider =
    Provider<DownloadService>((ref) => throw UnimplementedError('downloadServiceProvider'));

final likesProvider = StreamProvider<List<Track>>((ref) => ref.watch(libraryRepoProvider).watchLikes());
final downloadsProvider =
    StreamProvider<List<Track>>((ref) => ref.watch(libraryRepoProvider).watchDownloads());
final historyProvider =
    StreamProvider<List<Track>>((ref) => ref.watch(libraryRepoProvider).watchHistory());
final mostPlayedProvider =
    StreamProvider<List<Track>>((ref) => ref.watch(libraryRepoProvider).watchMostPlayed());
final playlistsProvider =
    StreamProvider<List<PlaylistInfo>>((ref) => ref.watch(libraryRepoProvider).watchPlaylists());
final playlistTracksProvider = StreamProvider.family<List<Track>, int>(
    (ref, id) => ref.watch(libraryRepoProvider).watchPlaylist(id));
final downloadProgressProvider =
    StreamProvider<Map<String, double>>((ref) => ref.watch(downloadServiceProvider).progress);
