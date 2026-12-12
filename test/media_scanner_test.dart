import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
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

    test('scanDirectoryPlaylists preserves separate subdirectories as distinct playlists', () async {
      final tempRoot = await Directory.systemTemp.createTemp('vesper_scan_test_');
      try {
        final dirA = Directory(p.join(tempRoot.path, 'AlbumA'))..createSync();
        final dirB = Directory(p.join(tempRoot.path, 'AlbumB'))..createSync();
        final nested = Directory(p.join(tempRoot.path, 'Series', 'Vol1'))
          ..createSync(recursive: true);

        File(p.join(dirA.path, '01_intro.mp3')).writeAsBytesSync([1, 2, 3]);
        File(p.join(dirA.path, '01_intro.vtt')).writeAsStringSync('WEBVTT\n\n00:01.000 --> 00:02.000\nHi');
        File(p.join(dirA.path, '02_rain.mp3')).writeAsBytesSync([1, 2, 3]);
        File(p.join(dirA.path, 'img10.jpg')).writeAsBytesSync([1, 2, 3]);
        File(p.join(dirA.path, 'img2.jpg')).writeAsBytesSync([1, 2, 3]);
        final cgDir = Directory(p.join(dirA.path, 'CG'))..createSync();
        File(p.join(cgDir.path, 'img1.png')).writeAsBytesSync([1, 2, 3]);

        File(p.join(dirB.path, 'track1.flac')).writeAsBytesSync([1, 2, 3]);
        File(p.join(dirB.path, 'track1.lrc')).writeAsStringSync('[00:01.00]Hello');

        File(p.join(nested.path, 'ep1.wav')).writeAsBytesSync([1, 2, 3]);

        final groups = await MediaScanner.scanDirectoryPlaylists([tempRoot.path]);
        expect(groups.length, 3);
        expect(groups.map((g) => g.name).toList(), ['AlbumA', 'AlbumB', 'Vol1']);
        expect(groups[0].trackCount, 2);
        expect(groups[0].hasVtt, isTrue);
        expect(groups[0].imageCount, 3);
        expect(
          groups[0].albumImages.map(p.basename).toList(),
          ['img1.png', 'img2.jpg', 'img10.jpg'],
        );
        expect(groups[0].tracks.first.albumImages.length, 3);
        expect(groups[1].trackCount, 1);
        expect(groups[1].hasLrc, isTrue);
        expect(groups[2].relativePath.contains('Series / Vol1'), isTrue);
      } finally {
        await tempRoot.delete(recursive: true);
      }
    });
  });
}
