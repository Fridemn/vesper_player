import 'dart:convert';
import 'dart:typed_data';
import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesper_player/models/audio_track.dart';
import 'package:vesper_player/services/subtitle_parser.dart';
import 'package:vesper_player/services/text_decoder.dart';

void main() {
  group('SubtitleParser - WebVTT', () {
    test('parses standard VTT with header, NOTE, cue ids, speaker tags, and multi-line cues', () {
      const sample = '''
WEBVTT - Rainy Night

NOTE
This is a comment block and must be ignored.

STYLE
::cue { color: white; }

1
00:01.200 --> 00:04.500 align:start position:0%
<v 雨宫>晚安，今天也辛苦了。</v>
<i>Good night, you worked hard today.</i>

2
00:05.000 --> 00:08,250
慢慢闭上眼睛 &amp; 听雨声吧。
''';

      final doc = SubtitleParser.parse(sample, format: SubtitleFormat.vtt);
      expect(doc.cues.length, 2);

      expect(doc.cues[0].start, const Duration(seconds: 1, milliseconds: 200));
      expect(doc.cues[0].end, const Duration(seconds: 4, milliseconds: 500));
      expect(doc.cues[0].speaker, '雨宫');
      expect(doc.cues[0].lines, [
        '晚安，今天也辛苦了。',
        'Good night, you worked hard today.',
      ]);

      expect(doc.cues[1].start, const Duration(seconds: 5));
      expect(doc.cues[1].end, const Duration(seconds: 8, milliseconds: 250));
      expect(doc.cues[1].lines, ['慢慢闭上眼睛 & 听雨声吧。']);
    });

    test('locates active cue and preserves anchor during silence gaps', () {
      const sample = '''
WEBVTT

00:02.000 --> 00:05.000
第一句

00:10.000 --> 00:14.000
第二句
''';
      final doc = SubtitleParser.parse(sample, format: SubtitleFormat.vtt);

      expect(doc.locate(const Duration(seconds: 1)), (activeIndex: -1, anchorIndex: 0));
      expect(doc.locate(const Duration(seconds: 3)), (activeIndex: 0, anchorIndex: 0));
      expect(doc.locate(const Duration(seconds: 7)), (activeIndex: -1, anchorIndex: 0));
      expect(doc.locate(const Duration(seconds: 12)), (activeIndex: 1, anchorIndex: 1));
    });
  });

  group('SubtitleParser - LRC', () {
    test('parses timestamps, repeated timestamps, offset, and merges bilingual lines', () {
      const sample = '''
[ti:夜雨]
[ar:Vesper]
[offset:500]
[00:02.50]雨の音が聞こえる
[00:02.50]能听见雨声呢
[00:06.00][00:15.00]おやすみ
[00:10.00]慢慢睡吧
''';

      final doc = SubtitleParser.parse(sample, format: SubtitleFormat.lrc);
      expect(doc.cues.length, 4);

      // offset +500ms shifts 2.50s -> 2.00s
      expect(doc.cues[0].start, const Duration(seconds: 2));
      expect(doc.cues[0].lines, ['雨の音が聞こえる', '能听见雨声呢']);
      expect(doc.cues[0].end, const Duration(seconds: 5, milliseconds: 500));

      expect(doc.cues[1].start, const Duration(seconds: 5, milliseconds: 500));
      expect(doc.cues[1].lines, ['おやすみ']);

      expect(doc.cues[2].start, const Duration(seconds: 9, milliseconds: 500));
      expect(doc.cues[3].start, const Duration(seconds: 14, milliseconds: 500));
      expect(doc.cues[3].lines, ['おやすみ']);
    });
  });

  group('OfflineTextDecoder', () {
    test('decodes UTF-8 with BOM and GBK cleanly', () {
      final utf8Bytes = Uint8List.fromList([
        0xEF, 0xBB, 0xBF,
        ...utf8.encode('WEBVTT\n测试台词'),
      ]);
      expect(OfflineTextDecoder.decodeBytes(utf8Bytes), 'WEBVTT\n测试台词');

      final gbkBytes = Uint8List.fromList(gbk.encode('[00:01.00]晚安世界'));
      expect(OfflineTextDecoder.decodeBytes(gbkBytes), '[00:01.00]晚安世界');
    });
  });
}
