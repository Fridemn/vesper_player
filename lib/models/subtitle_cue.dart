import 'audio_track.dart';

class SubtitleCue {
  const SubtitleCue({
    required this.start,
    required this.lines,
    this.end,
    this.speaker,
  });

  final Duration start;
  final Duration? end;
  final List<String> lines;
  final String? speaker;

  String get displayText => lines.join('\n');

  String get singleLinePreview => lines.join('  ');

  bool isActiveAt(Duration position) {
    if (position < start) return false;
    if (end != null) {
      return position < end!;
    }
    return true;
  }
}

class SubtitleDocument {
  const SubtitleDocument({
    required this.format,
    required this.cues,
    this.sourcePath,
    this.sourceName,
  });

  static const empty = SubtitleDocument(
    format: SubtitleFormat.vtt,
    cues: [],
  );

  final SubtitleFormat format;
  final List<SubtitleCue> cues;
  final String? sourcePath;
  final String? sourceName;

  bool get isEmpty => cues.isEmpty;
  bool get isNotEmpty => cues.isNotEmpty;

  /// 返回当前位置最匹配的台词索引：
  /// - [activeIndex]: 正在发声的台词索引（若处于 VTT 句间静默则为 -1）
  /// - [anchorIndex]: 最近一句已开始播放的台词索引（用于保持视口稳定不乱跳）
  ({int activeIndex, int anchorIndex}) locate(Duration position) {
    if (cues.isEmpty) {
      return (activeIndex: -1, anchorIndex: -1);
    }
    if (position < cues.first.start) {
      return (activeIndex: -1, anchorIndex: 0);
    }

    // 二分查找最后一个 start <= position 的条目
    int low = 0;
    int high = cues.length - 1;
    int candidate = 0;

    while (low <= high) {
      final mid = (low + high) >> 1;
      if (cues[mid].start <= position) {
        candidate = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    final cue = cues[candidate];
    if (cue.end != null && position >= cue.end!) {
      return (activeIndex: -1, anchorIndex: candidate);
    }
    return (activeIndex: candidate, anchorIndex: candidate);
  }
}
