import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesper_player/models/audio_track.dart';
import 'package:vesper_player/models/subtitle_cue.dart';
import 'package:vesper_player/services/chinese_converter.dart';

void main() {
  group('OfflineChineseConverter', () {
    setUpAll(() async {
      final phrases = await File('assets/dict/TSPhrases.txt').readAsString();
      final chars = await File('assets/dict/TSCharacters.txt').readAsString();
      OfflineChineseConverter.instance.loadFromRawDictionaries(
        phrasesContent: phrases,
        charactersContent: chars,
      );
    });

    test('converts Traditional Chinese text to Simplified while preserving Kana and ASCII', () {
      final converter = OfflineChineseConverter.instance;
      expect(
        converter.convert('繁體中文字幕測試：聽見雨聲，輕輕撫摸頭髮。'),
        '繁体中文字幕测试：听见雨声，轻轻抚摸头发。',
      );
      expect(
        converter.convert('日本語の台詞 — 晚上好，歡迎回來 (Track 01)'),
        '日本语の台词 — 晚上好，欢迎回来 (Track 01)',
      );
      expect(converter.convert('乾燥的空氣裡面'), '干燥的空气里面');
    });

    test('converts SubtitleDocument cues and speakers cleanly', () {
      const doc = SubtitleDocument(
        format: SubtitleFormat.vtt,
        cues: [
          SubtitleCue(
            start: Duration(seconds: 1),
            end: Duration(seconds: 4),
            speaker: '語音角色',
            lines: ['這裡是繁體台詞', '請閉上眼睛聆聽'],
          ),
        ],
      );

      final converted = OfflineChineseConverter.instance.convertDocument(doc);
      expect(converted.cues.first.speaker, '语音角色');
      expect(converted.cues.first.lines, ['这里是繁体台词', '请闭上眼睛聆听']);
    });
  });
}
