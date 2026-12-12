import 'dart:io';
import 'package:path/path.dart' as p;

import '../models/audio_track.dart';
import '../models/subtitle_cue.dart';
import 'text_decoder.dart';

/// 离线 WebVTT (.vtt) 与 LRC (.lrc) 双格式解析器
class SubtitleParser {
  static final RegExp _vttTimingLine = RegExp(
    r'^\s*(\d{1,2}:)?(\d{1,2}):(\d{1,2})(?:[.,](\d{1,3}))?\s*-->\s*(\d{1,2}:)?(\d{1,2}):(\d{1,2})(?:[.,](\d{1,3}))?',
  );

  static final RegExp _vttVoiceTag = RegExp(r'<v(?:\.[^>\s]+)*\s+([^>]+)>');
  static final RegExp _vttAnyTag = RegExp(r'<[^>]+>');

  static final RegExp _lrcTimestamp = RegExp(
    r'\[(\d{1,2}):(\d{1,2})(?:[:.](\d{1,3}))?(?:[:.](\d{1,3}))?\]',
  );
  static final RegExp _lrcOffsetTag = RegExp(
    r'^\s*\[offset\s*:\s*([+-]?\d+)\s*\]\s*$',
    caseSensitive: false,
  );
  static final RegExp _lrcMetaTag = RegExp(
    r'^\s*\[(?:ti|ar|al|au|by|re|ve|length|tool|id)\s*:.*\]\s*$',
    caseSensitive: false,
  );
  static final RegExp _lrcInlineWordTime = RegExp(
    r'<\d{1,2}:\d{1,2}(?:[:.]\d{1,3})?>',
  );

  static Future<SubtitleDocument> parseFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return SubtitleDocument.empty;
    }
    final bytes = await file.readAsBytes();
    final content = OfflineTextDecoder.decodeBytes(bytes);
    final ext = p.extension(filePath).toLowerCase();
    final format = ext == '.lrc'
        ? SubtitleFormat.lrc
        : ext == '.vtt'
            ? SubtitleFormat.vtt
            : detectFormat(content);

    return parse(
      content,
      format: format,
      sourcePath: filePath,
      sourceName: p.basename(filePath),
    );
  }

  static SubtitleFormat detectFormat(String rawContent) {
    final trimmed = rawContent.trimLeft();
    if (trimmed.startsWith('WEBVTT') || _vttTimingLine.hasMatch(trimmed)) {
      return SubtitleFormat.vtt;
    }
    return SubtitleFormat.lrc;
  }

  static SubtitleDocument parse(
    String rawContent, {
    required SubtitleFormat format,
    String? sourcePath,
    String? sourceName,
  }) {
    final normalized = _normalizeLineEndings(rawContent);
    final cues = switch (format) {
      SubtitleFormat.vtt => parseVtt(normalized),
      SubtitleFormat.lrc => parseLrc(normalized),
    };

    return SubtitleDocument(
      format: format,
      cues: cues,
      sourcePath: sourcePath,
      sourceName: sourceName,
    );
  }

  static List<SubtitleCue> parseVtt(String rawContent) {
    final content = _normalizeLineEndings(rawContent);
    final blocks = content.split(RegExp(r'\n{2,}'));
    final cues = <SubtitleCue>[];

    for (final rawBlock in blocks) {
      final block = rawBlock.trim();
      if (block.isEmpty) continue;

      final lines = block.split('\n');
      final first = lines.first.trim();

      // 跳过头与元数据块
      if (first.startsWith('WEBVTT') ||
          first.startsWith('NOTE') ||
          first.startsWith('STYLE') ||
          first.startsWith('REGION')) {
        continue;
      }

      // 找到包含 "-->" 的时间行（前面可能有一行 cue id）
      var timingIndex = -1;
      for (var i = 0; i < lines.length && i <= 1; i++) {
        if (lines[i].contains('-->')) {
          timingIndex = i;
          break;
        }
      }
      if (timingIndex == -1) continue;

      final match = _vttTimingLine.firstMatch(lines[timingIndex]);
      if (match == null) continue;

      final start = _buildDuration(
        hoursRaw: match.group(1),
        minutesRaw: match.group(2)!,
        secondsRaw: match.group(3)!,
        millisRaw: match.group(4),
      );
      final end = _buildDuration(
        hoursRaw: match.group(5),
        minutesRaw: match.group(6)!,
        secondsRaw: match.group(7)!,
        millisRaw: match.group(8),
      );

      final textLines = <String>[];
      String? speaker;

      for (var i = timingIndex + 1; i < lines.length; i++) {
        var line = lines[i].trim();
        if (line.isEmpty) continue;

        final voiceMatch = _vttVoiceTag.firstMatch(line);
        if (voiceMatch != null && speaker == null) {
          speaker = voiceMatch.group(1)?.trim();
        }

        line = _cleanVttLine(line);
        if (line.isNotEmpty) {
          textLines.add(line);
        }
      }

      if (textLines.isEmpty) continue;

      cues.add(
        SubtitleCue(
          start: start,
          end: end > start ? end : null,
          lines: textLines,
          speaker: speaker,
        ),
      );
    }

    cues.sort((a, b) => a.start.compareTo(b.start));
    return cues;
  }

  static List<SubtitleCue> parseLrc(String rawContent) {
    final content = _normalizeLineEndings(rawContent);
    final rawLines = content.split('\n');

    var globalOffsetMs = 0;
    final entries = <({Duration start, String text})>[];

    for (final rawLine in rawLines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final offsetMatch = _lrcOffsetTag.firstMatch(line);
      if (offsetMatch != null) {
        globalOffsetMs = int.tryParse(offsetMatch.group(1)!) ?? 0;
        continue;
      }

      if (_lrcMetaTag.hasMatch(line)) continue;

      final matches = _lrcTimestamp.allMatches(line).toList();
      if (matches.isEmpty) continue;

      // 提取时间戳后面的纯文本
      var lyricText = line.substring(matches.last.end).trim();
      lyricText = lyricText.replaceAll(_lrcInlineWordTime, '').trim();
      if (lyricText.isEmpty) continue;

      for (final m in matches) {
        final duration = _parseLrcTimestampMatch(m, globalOffsetMs);
        entries.add((start: duration, text: lyricText));
      }
    }

    if (entries.isEmpty) return const [];

    entries.sort((a, b) => a.start.compareTo(b.start));

    // 合并相同时间戳的多行（例如双语 LRC：原文 + 中文翻译）
    final merged = <({Duration start, List<String> lines})>[];
    for (final entry in entries) {
      if (merged.isNotEmpty &&
          (merged.last.start - entry.start).abs().inMilliseconds <= 15) {
        if (!merged.last.lines.contains(entry.text)) {
          merged.last.lines.add(entry.text);
        }
      } else {
        merged.add((start: entry.start, lines: [entry.text]));
      }
    }

    // 计算每条 LRC 的结束时间（下一句的起始时间）
    final cues = <SubtitleCue>[];
    for (var i = 0; i < merged.length; i++) {
      final current = merged[i];
      final nextStart = i + 1 < merged.length ? merged[i + 1].start : null;
      cues.add(
        SubtitleCue(
          start: current.start,
          end: nextStart,
          lines: current.lines,
        ),
      );
    }

    return cues;
  }

  static Duration _parseLrcTimestampMatch(RegExpMatch m, int offsetMs) {
    final g1 = int.parse(m.group(1)!);
    final g2 = int.parse(m.group(2)!);
    final g3 = m.group(3);
    final g4 = m.group(4);

    int totalMs;
    if (g4 != null && g3 != null) {
      // [hh:mm:ss.xxx]
      final hours = g1;
      final minutes = g2;
      final seconds = int.parse(g3);
      final millis = _parseFractionToMillis(g4);
      totalMs = ((hours * 3600 + minutes * 60 + seconds) * 1000) + millis;
    } else {
      // [mm:ss.xx] or [mm:ss.xxx] or [mm:ss]
      final minutes = g1;
      final seconds = g2;
      final millis = g3 != null ? _parseFractionToMillis(g3) : 0;
      totalMs = ((minutes * 60 + seconds) * 1000) + millis;
    }

    // LRC 标准中 [offset:+500] 表示歌词提前 500ms（等价于显示时间戳减去 offset）
    final adjusted = totalMs - offsetMs;
    return Duration(milliseconds: adjusted < 0 ? 0 : adjusted);
  }

  static Duration _buildDuration({
    required String? hoursRaw,
    required String minutesRaw,
    required String secondsRaw,
    required String? millisRaw,
  }) {
    final hours = hoursRaw != null
        ? int.parse(hoursRaw.replaceAll(':', ''))
        : 0;
    final minutes = int.parse(minutesRaw);
    final seconds = int.parse(secondsRaw);
    final millis = millisRaw != null ? _parseFractionToMillis(millisRaw) : 0;
    return Duration(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      milliseconds: millis,
    );
  }

  static int _parseFractionToMillis(String frac) {
    if (frac.length == 1) return int.parse(frac) * 100;
    if (frac.length == 2) return int.parse(frac) * 10;
    return int.parse(frac.substring(0, 3));
  }

  static String _normalizeLineEndings(String raw) {
    var text = raw;
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  static String _cleanVttLine(String line) {
    return line
        .replaceAll(_vttAnyTag, '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .trim();
  }
}
