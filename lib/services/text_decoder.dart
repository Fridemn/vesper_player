import 'dart:convert';
import 'dart:typed_data';
import 'package:charset/charset.dart';

/// 离线智能文本解码器：
/// 优先处理 BOM (UTF-8 / UTF-16 LE/BE)，随后严格尝试 UTF-8，
/// 失败时在中文/日文音声台词最常见的 GBK 与 Shift-JIS 之间择优解码。
class OfflineTextDecoder {
  static String decodeBytes(Uint8List bytes) {
    if (bytes.isEmpty) return '';

    // 1. UTF-8 BOM
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }

    // 2. UTF-16 LE BOM
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return utf16.decode(bytes.sublist(2));
    }

    // 3. UTF-16 BE BOM
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _decodeUtf16Be(bytes.sublist(2));
    }

    // 4. Strict UTF-8 (covers the vast majority of modern VTT/LRC files)
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      // Fall through to legacy CJK encodings
    }

    // 5. Try GBK vs Shift-JIS and pick the cleaner CJK decode
    String? gbkText;
    String? sjisText;
    try {
      gbkText = gbk.decode(bytes);
    } catch (_) {}
    try {
      sjisText = shiftJis.decode(bytes);
    } catch (_) {}

    if (gbkText != null && sjisText != null) {
      final gbkScore = _cjkReadabilityScore(gbkText);
      final sjisScore = _cjkReadabilityScore(sjisText);
      return sjisScore > gbkScore ? sjisText : gbkText;
    }
    if (gbkText != null) return gbkText;
    if (sjisText != null) return sjisText;

    // 6. Final safe fallback
    return utf8.decode(bytes, allowMalformed: true);
  }

  static String _decodeUtf16Be(Uint8List bytes) {
    final codeUnits = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      codeUnits.add((bytes[i] << 8) | bytes[i + 1]);
    }
    return String.fromCharCodes(codeUnits);
  }

  /// 简单启发式评分：日文假名占比高偏向 Shift-JIS，常用汉字多且无替换符偏向 GBK
  static int _cjkReadabilityScore(String text) {
    var score = 0;
    for (final rune in text.runes) {
      if (rune == 0xFFFD) {
        score -= 10;
      } else if ((rune >= 0x3040 && rune <= 0x309F) ||
          (rune >= 0x30A0 && rune <= 0x30FF)) {
        // Hiragana / Katakana — strong signal for Japanese text
        score += 4;
      } else if (rune >= 0x4E00 && rune <= 0x9FFF) {
        // Common CJK Unified Ideographs
        score += 2;
      } else if (rune >= 0x20 && rune <= 0x7E) {
        score += 1;
      } else if (rune < 0x20 && rune != 0x0A && rune != 0x0D && rune != 0x09) {
        score -= 5;
      }
    }
    return score;
  }
}
