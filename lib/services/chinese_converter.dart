import 'package:flutter/services.dart';

import '../models/subtitle_cue.dart';

/// 纯离线繁体中文自动转简体中文转换器（基于本地打包的 OpenCC T2S 词典）
class OfflineChineseConverter {
  OfflineChineseConverter._();

  static final OfflineChineseConverter instance = OfflineChineseConverter._();

  bool _loaded = false;
  final Map<String, String> _phrases = {};
  final Map<int, String> _chars = {};
  int _maxPhraseLength = 1;

  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final phrasesRaw =
        await rootBundle.loadString('assets/dict/TSPhrases.txt');
    final charsRaw =
        await rootBundle.loadString('assets/dict/TSCharacters.txt');
    loadFromRawDictionaries(
      phrasesContent: phrasesRaw,
      charactersContent: charsRaw,
    );
  }

  /// 支持单元测试直接注入词典文本，无需依赖 Flutter asset bundle
  void loadFromRawDictionaries({
    required String phrasesContent,
    required String charactersContent,
  }) {
    _phrases.clear();
    _chars.clear();
    _maxPhraseLength = 1;

    _parseDictionary(phrasesContent, isPhrase: true);
    _parseDictionary(charactersContent, isPhrase: false);
    _loaded = true;
  }

  void _parseDictionary(String raw, {required bool isPhrase}) {
    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final tabIdx = trimmed.indexOf('\t');
      if (tabIdx <= 0 || tabIdx + 1 >= trimmed.length) continue;

      final source = trimmed.substring(0, tabIdx);
      final targetsPart = trimmed.substring(tabIdx + 1).trim();
      if (targetsPart.isEmpty) continue;

      // OpenCC 多候选以空格分隔，默认取首个标准简体候选
      final firstSpace = targetsPart.indexOf(' ');
      final target =
          firstSpace == -1 ? targetsPart : targetsPart.substring(0, firstSpace);

      if (isPhrase) {
        final runesLen = source.runes.length;
        if (runesLen > 1) {
          _phrases[source] = target;
          if (runesLen > _maxPhraseLength) {
            _maxPhraseLength = runesLen;
          }
        }
      } else {
        final runes = source.runes.toList();
        if (runes.length == 1) {
          _chars[runes.first] = target;
        }
      }
    }
  }

  /// 正向最大匹配：先匹配词组表，再回退单字映射，原样保留日文假名与标点
  String convert(String input) {
    if (!_loaded || input.isEmpty) return input;

    final runes = input.runes.toList();
    final len = runes.length;
    final buffer = StringBuffer();

    var i = 0;
    while (i < len) {
      var matched = false;

      if (_maxPhraseLength > 1) {
        final maxTry =
            (len - i) < _maxPhraseLength ? (len - i) : _maxPhraseLength;
        for (var size = maxTry; size >= 2; size--) {
          final slice = String.fromCharCodes(runes, i, i + size);
          final replacement = _phrases[slice];
          if (replacement != null) {
            buffer.write(replacement);
            i += size;
            matched = true;
            break;
          }
        }
      }

      if (!matched) {
        final r = runes[i];
        final mapped = _chars[r];
        if (mapped != null) {
          buffer.write(mapped);
        } else {
          buffer.writeCharCode(r);
        }
        i++;
      }
    }

    return buffer.toString();
  }

  SubtitleDocument convertDocument(SubtitleDocument doc) {
    if (!_loaded || doc.isEmpty) return doc;
    final convertedCues = doc.cues
        .map(
          (cue) => SubtitleCue(
            start: cue.start,
            end: cue.end,
            speaker: cue.speaker != null ? convert(cue.speaker!) : null,
            lines: cue.lines.map(convert).toList(),
          ),
        )
        .toList();

    return SubtitleDocument(
      format: doc.format,
      cues: convertedCues,
      sourcePath: doc.sourcePath,
      sourceName: doc.sourceName,
    );
  }
}
