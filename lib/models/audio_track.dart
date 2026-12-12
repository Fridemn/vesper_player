enum SubtitleFormat {
  vtt,
  lrc;

  String get label => switch (this) {
    SubtitleFormat.vtt => 'VTT',
    SubtitleFormat.lrc => 'LRC',
  };
}

class SubtitleCandidate {
  const SubtitleCandidate({
    required this.path,
    required this.fileName,
    required this.format,
    this.isManual = false,
  });

  final String path;
  final String fileName;
  final SubtitleFormat format;
  final bool isManual;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubtitleCandidate &&
          runtimeType == other.runtimeType &&
          path == other.path;

  @override
  int get hashCode => path.hashCode;
}

class AudioTrack {
  const AudioTrack({
    required this.path,
    required this.title,
    required this.folderPath,
    required this.folderName,
    required this.extension,
    this.subtitles = const [],
    this.coverPath,
    this.albumImages = const [],
    this.fileSizeBytes = 0,
  });

  final String path;
  final String title;
  final String folderPath;
  final String folderName;
  final String extension;
  final List<SubtitleCandidate> subtitles;
  final String? coverPath;
  final List<String> albumImages;
  final int fileSizeBytes;

  bool get hasSubtitles => subtitles.isNotEmpty;
  bool get hasAlbumImages => albumImages.isNotEmpty;

  SubtitleCandidate? get primarySubtitle =>
      subtitles.isEmpty ? null : subtitles.first;

  AudioTrack copyWith({
    List<SubtitleCandidate>? subtitles,
    String? coverPath,
    List<String>? albumImages,
  }) {
    return AudioTrack(
      path: path,
      title: title,
      folderPath: folderPath,
      folderName: folderName,
      extension: extension,
      subtitles: subtitles ?? this.subtitles,
      coverPath: coverPath ?? this.coverPath,
      albumImages: albumImages ?? this.albumImages,
      fileSizeBytes: fileSizeBytes,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioTrack &&
          runtimeType == other.runtimeType &&
          path == other.path;

  @override
  int get hashCode => path.hashCode;
}
