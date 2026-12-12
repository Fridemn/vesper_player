import 'dart:io';
import 'package:path/path.dart' as p;

import '../models/audio_track.dart';
import '../models/directory_playlist.dart';

/// 本地音频与 VTT/LRC 台词扫描器：
/// 保留原始文件夹划分，每个含音频的目录自动建立独立目录列表
class MediaScanner {
  static const Set<String> audioExtensions = {
    '.mp3',
    '.wav',
    '.flac',
    '.m4a',
    '.aac',
    '.ogg',
    '.opus',
    '.wma',
    '.m4b',
  };

  static const Set<String> subtitleExtensions = {
    '.vtt',
    '.lrc',
  };

  static const Set<String> imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };

  static const List<String> _preferredCoverStems = [
    'cover',
    'folder',
    'front',
    'album',
    'poster',
    'jacket',
  ];

  /// 扫描多个根目录并保持实际目录结构，每个含音频的目录自动成为独立列表
  static Future<List<DirectoryPlaylist>> scanDirectoryPlaylists(
    List<String> rootDirs, {
    Map<String, String> manualSubtitleMap = const {},
  }) async {
    final seenDirPaths = <String>{};
    final seenTrackPaths = <String>{};
    final playlists = <DirectoryPlaylist>[];

    for (final root in rootDirs) {
      final dir = Directory(root);
      if (!await dir.exists()) continue;
      await _collectDirPlaylistsRecursive(
        dir,
        rootPath: root,
        rootName: p.basename(root),
        seenDirPaths: seenDirPaths,
        seenTrackPaths: seenTrackPaths,
        manualSubtitleMap: manualSubtitleMap,
        output: playlists,
      );
    }

    return playlists;
  }

  /// 为单个独立选择的音频文件构造 AudioTrack（自动尝试同目录字幕匹配）
  static Future<AudioTrack?> buildTrackFromFile(
    String filePath, {
    String? manualSubtitlePath,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) return null;

    final ext = p.extension(filePath).toLowerCase();
    if (!audioExtensions.contains(ext)) return null;

    final parentDir = file.parent;
    final siblingSubtitles = <String>[];
    final siblingImages = <String>[];

    try {
      await for (final entity in parentDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final childExt = p.extension(entity.path).toLowerCase();
        if (subtitleExtensions.contains(childExt)) {
          siblingSubtitles.add(entity.path);
        } else if (imageExtensions.contains(childExt)) {
          siblingImages.add(entity.path);
        }
      }
    } catch (_) {
      // 无目录遍历权限时仍可播放单文件
    }

    final stat = await file.stat();
    final matched = matchSubtitlesForAudio(
      audioPath: filePath,
      subtitleFiles: siblingSubtitles,
      manualSubtitlePath: manualSubtitlePath,
    );

    final sortedImages = [...siblingImages]..sort(
      (a, b) => naturalCompare(p.basename(a), p.basename(b)),
    );

    return AudioTrack(
      path: filePath,
      title: p.basenameWithoutExtension(filePath),
      folderPath: parentDir.path,
      folderName: p.basename(parentDir.path),
      extension: ext.replaceFirst('.', '').toUpperCase(),
      subtitles: matched,
      coverPath: _pickFolderCover(sortedImages),
      albumImages: sortedImages,
      fileSizeBytes: stat.size,
    );
  }

  static Future<void> _collectDirPlaylistsRecursive(
    Directory dir, {
    required String rootPath,
    required String rootName,
    required Set<String> seenDirPaths,
    required Set<String> seenTrackPaths,
    required Map<String, String> manualSubtitleMap,
    required List<DirectoryPlaylist> output,
    int depth = 0,
  }) async {
    if (depth > 6) return;

    final audioFiles = <File>[];
    final subtitlePaths = <String>[];
    final imagePaths = <String>[];
    final subDirs = <Directory>[];

    try {
      await for (final entity in dir.list(followLinks: false)) {
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;

        if (entity is Directory) {
          subDirs.add(entity);
        } else if (entity is File) {
          final ext = p.extension(name).toLowerCase();
          if (audioExtensions.contains(ext)) {
            audioFiles.add(entity);
          } else if (subtitleExtensions.contains(ext)) {
            subtitlePaths.add(entity.path);
          } else if (imageExtensions.contains(ext)) {
            imagePaths.add(entity.path);
          }
        }
      }
    } catch (_) {
      return;
    }

    audioFiles.sort((a, b) => naturalCompare(
      p.basenameWithoutExtension(a.path),
      p.basenameWithoutExtension(b.path),
    ));
    subDirs.sort((a, b) => naturalCompare(p.basename(a.path), p.basename(b.path)));

    if (audioFiles.isNotEmpty && seenDirPaths.add(dir.path)) {
      // 收集本目录图片，以及仅含图片（不含音频）的附属插画子目录图片（如 CG / images / booklet）
      final albumImages = [...imagePaths];
      for (final sub in subDirs) {
        final subOnlyImages = await _collectImageOnlySubdir(sub);
        albumImages.addAll(subOnlyImages);
      }
      albumImages.sort(
        (a, b) => naturalCompare(p.basename(a), p.basename(b)),
      );

      final coverPath = _pickFolderCover(albumImages);
      final folderName = p.basename(dir.path);
      final tracks = <AudioTrack>[];

      for (final file in audioFiles) {
        if (!seenTrackPaths.add(file.path)) continue;
        final ext = p.extension(file.path).toLowerCase();
        var fileSize = 0;
        try {
          fileSize = await file.length();
        } catch (_) {}

        final matched = matchSubtitlesForAudio(
          audioPath: file.path,
          subtitleFiles: subtitlePaths,
          manualSubtitlePath: manualSubtitleMap[file.path],
        );

        tracks.add(
          AudioTrack(
            path: file.path,
            title: p.basenameWithoutExtension(file.path),
            folderPath: dir.path,
            folderName: folderName,
            extension: ext.replaceFirst('.', '').toUpperCase(),
            subtitles: matched,
            coverPath: coverPath,
            albumImages: albumImages,
            fileSizeBytes: fileSize,
          ),
        );
      }

      if (tracks.isNotEmpty) {
        final rel = p.relative(dir.path, from: rootPath);
        final relativePath = rel == '.'
            ? rootName
            : '$rootName / ${rel.replaceAll(r'\', '/').split('/').join(' / ')}';

        output.add(
          DirectoryPlaylist(
            directoryPath: dir.path,
            name: folderName,
            relativePath: relativePath,
            rootPath: rootPath,
            tracks: tracks,
            coverPath: coverPath,
            albumImages: albumImages,
          ),
        );
      }
    }

    for (final sub in subDirs) {
      await _collectDirPlaylistsRecursive(
        sub,
        rootPath: rootPath,
        rootName: rootName,
        seenDirPaths: seenDirPaths,
        seenTrackPaths: seenTrackPaths,
        manualSubtitleMap: manualSubtitleMap,
        output: output,
        depth: depth + 1,
      );
    }
  }

  /// 匹配同一音频对应的 VTT/LRC 台词文件：
  /// 1. 手动绑定的台词优先
  /// 2. 精确同名（`track01.vtt`, `track01.lrc`）
  /// 3. 双后缀名（`track01.mp3.vtt`, `track01.wav.lrc`）
  /// 4. 语言/版本后缀（`track01.zh.vtt`, `track01.ja.lrc`, `track01_cn.vtt`）
  static List<SubtitleCandidate> matchSubtitlesForAudio({
    required String audioPath,
    required List<String> subtitleFiles,
    String? manualSubtitlePath,
  }) {
    final audioFileNameLower = p.basename(audioPath).toLowerCase();
    final audioStemLower = p.basenameWithoutExtension(audioPath).toLowerCase();

    final scored = <({int score, SubtitleCandidate candidate})>[];
    final addedPaths = <String>{};

    if (manualSubtitlePath != null && manualSubtitlePath.isNotEmpty) {
      final manualExt = p.extension(manualSubtitlePath).toLowerCase();
      final manualFormat =
          manualExt == '.lrc' ? SubtitleFormat.lrc : SubtitleFormat.vtt;
      addedPaths.add(manualSubtitlePath);
      scored.add((
        score: 0,
        candidate: SubtitleCandidate(
          path: manualSubtitlePath,
          fileName: p.basename(manualSubtitlePath),
          format: manualFormat,
          isManual: true,
        ),
      ));
    }

    for (final subPath in subtitleFiles) {
      if (addedPaths.contains(subPath)) continue;

      final subExt = p.extension(subPath).toLowerCase();
      if (!subtitleExtensions.contains(subExt)) continue;

      final format =
          subExt == '.lrc' ? SubtitleFormat.lrc : SubtitleFormat.vtt;
      final subStemLower = p.basenameWithoutExtension(subPath).toLowerCase();

      int? score;
      if (subStemLower == audioStemLower) {
        score = format == SubtitleFormat.vtt ? 10 : 11;
      } else if (subStemLower == audioFileNameLower) {
        score = format == SubtitleFormat.vtt ? 20 : 21;
      } else if (subStemLower.startsWith('$audioStemLower.') ||
          subStemLower.startsWith('${audioStemLower}_') ||
          subStemLower.startsWith('$audioStemLower-') ||
          subStemLower.startsWith('$audioFileNameLower.')) {
        score = format == SubtitleFormat.vtt ? 30 : 31;
      }

      if (score != null) {
        addedPaths.add(subPath);
        scored.add((
          score: score,
          candidate: SubtitleCandidate(
            path: subPath,
            fileName: p.basename(subPath),
            format: format,
          ),
        ));
      }
    }

    scored.sort((a, b) {
      final cmp = a.score.compareTo(b.score);
      if (cmp != 0) return cmp;
      return naturalCompare(a.candidate.fileName, b.candidate.fileName);
    });

    return scored.map((e) => e.candidate).toList();
  }

  /// 若直接子目录仅包含图片而不含音频/深层目录（例如 CG/、插画/），自动归入所属专辑相册
  static Future<List<String>> _collectImageOnlySubdir(Directory subDir) async {
    final foundImages = <String>[];
    try {
      await for (final entity in subDir.list(followLinks: false)) {
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;
        if (entity is Directory) {
          return const [];
        }
        if (entity is File) {
          final ext = p.extension(name).toLowerCase();
          if (audioExtensions.contains(ext)) {
            return const [];
          }
          if (imageExtensions.contains(ext)) {
            foundImages.add(entity.path);
          }
        }
      }
    } catch (_) {
      return const [];
    }
    return foundImages;
  }

  static String? _pickFolderCover(List<String> imagePaths) {
    if (imagePaths.isEmpty) return null;
    for (final preferred in _preferredCoverStems) {
      for (final img in imagePaths) {
        final stem = p.basenameWithoutExtension(img).toLowerCase();
        if (stem == preferred || stem.contains(preferred)) {
          return img;
        }
      }
    }
    if (imagePaths.length == 1) return imagePaths.first;
    final sorted = [...imagePaths]..sort(naturalCompare);
    return sorted.first;
  }

  /// 自然排序比较器：保证 Track 2 排在 Track 10 前面
  static int naturalCompare(String a, String b) {
    final tokenReg = RegExp(r'(\d+|\D+)');
    final aTokens =
        tokenReg.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
    final bTokens =
        tokenReg.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
    final len =
        aTokens.length < bTokens.length ? aTokens.length : bTokens.length;

    for (var i = 0; i < len; i++) {
      final ta = aTokens[i];
      final tb = bTokens[i];
      if (ta == tb) continue;

      final na = int.tryParse(ta);
      final nb = int.tryParse(tb);
      if (na != null && nb != null) {
        final cmp = na.compareTo(nb);
        if (cmp != 0) return cmp;
      }
      return ta.compareTo(tb);
    }
    return aTokens.length.compareTo(bTokens.length);
  }
}
