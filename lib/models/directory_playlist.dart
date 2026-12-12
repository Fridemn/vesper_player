import 'audio_track.dart';

/// 按本地实际文件夹自动建立的目录列表（不把不同目录的音频混入同一个大列表）
class DirectoryPlaylist {
  const DirectoryPlaylist({
    required this.directoryPath,
    required this.name,
    required this.relativePath,
    required this.rootPath,
    required this.tracks,
    this.coverPath,
    this.albumImages = const [],
  });

  final String directoryPath;
  final String name;
  final String relativePath;
  final String rootPath;
  final List<AudioTrack> tracks;
  final String? coverPath;
  final List<String> albumImages;

  int get trackCount => tracks.length;
  int get imageCount => albumImages.length;

  bool get hasVtt => tracks.any(
    (t) => t.subtitles.any((s) => s.format == SubtitleFormat.vtt),
  );

  bool get hasLrc => tracks.any(
    (t) => t.subtitles.any((s) => s.format == SubtitleFormat.lrc),
  );

  int get subtitledTrackCount => tracks.where((t) => t.hasSubtitles).length;

  DirectoryPlaylist copyWith({
    List<AudioTrack>? tracks,
    String? coverPath,
    List<String>? albumImages,
  }) {
    return DirectoryPlaylist(
      directoryPath: directoryPath,
      name: name,
      relativePath: relativePath,
      rootPath: rootPath,
      tracks: tracks ?? this.tracks,
      coverPath: coverPath ?? this.coverPath,
      albumImages: albumImages ?? this.albumImages,
    );
  }
}
