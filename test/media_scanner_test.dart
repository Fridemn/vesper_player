import 'package:flutter_test/flutter_test.dart';
import 'package:vesper_player/models/audio_track.dart';
import 'package:vesper_player/services/media_scanner.dart';

void main() {
  group('MediaScanner', () {
    test('matches exact stem, double extension, and language-tagged subtitles in priority order', () {
      final matched = MediaScanner.matchSubtitlesForAudio(
        audioPath: '/music/01_rain.flac',
        subtitleFiles: [
          '/music/01_rain.ja.vtt',
          '/music/01_rain.flac.vtt',
          '/music/01_rain.lrc',
          '/music/01_rain.vtt',
          '/music/02_other.vtt',
        ],
      );

      expect(matched.map((e) => e.fileName).toList(), [
        '01_rain.vtt',
        '01_rain.lrc',
        '01_rain.flac.vtt',
        '01_rain.ja.vtt',
      ]);
      expect(matched.first.format, SubtitleFormat.vtt);
      expect(matched[1].format, SubtitleFormat.lrc);
    });

    test('places manual subtitle first when provided', () {
      final matched = MediaScanner.matchSubtitlesForAudio(
        audioPath: '/music/track01.mp3',
        subtitleFiles: ['/music/track01.vtt'],
        manualSubtitlePath: '/subs/custom.lrc',
      );

      expect(matched.first.path, '/subs/custom.lrc');
      expect(matched.first.isManual, isTrue);
      expect(matched.length, 2);
    });

    test('naturalCompare sorts numeric track titles naturally', () {
      final titles = ['track10', 'track2', 'track1', 'track20', 'track3'];
      titles.sort(MediaScanner.naturalCompare);
      expect(titles, ['track1', 'track2', 'track3', 'track10', 'track20']);
    });
  });
}
