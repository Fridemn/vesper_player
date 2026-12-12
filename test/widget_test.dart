import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesper_player/models/audio_track.dart';
import 'package:vesper_player/models/playback_settings.dart';
import 'package:vesper_player/models/subtitle_cue.dart';
import 'package:vesper_player/theme/vesper_theme.dart';
import 'package:vesper_player/ui/widgets/album_photo_backdrop.dart';
import 'package:vesper_player/ui/widgets/subtitle_view.dart';

void main() {
  test('ImageAspectResolver classifies landscape, portrait, and square ratios', () {
    expect(ImageAspectResolver.classify(16 / 9), PhotoOrientation.landscape);
    expect(ImageAspectResolver.classify(9 / 16), PhotoOrientation.portrait);
    expect(ImageAspectResolver.classify(1.0), PhotoOrientation.square);
  });

  testWidgets('SubtitleView renders cues and triggers tap-to-seek callback', (
    tester,
  ) async {
    int? tappedIndex;
    const doc = SubtitleDocument(
      format: SubtitleFormat.vtt,
      cues: [
        SubtitleCue(
          start: Duration(seconds: 1),
          end: Duration(seconds: 4),
          lines: ['第一句台词'],
        ),
        SubtitleCue(
          start: Duration(seconds: 5),
          end: Duration(seconds: 9),
          lines: ['第二句台词', 'Second line'],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: VesperTheme.build(Brightness.dark),
        home: Scaffold(
          body: SubtitleView(
            document: doc,
            activeIndex: 0,
            anchorIndex: 0,
            style: const SubtitleStyleSettings(),
            onCueTap: (idx) => tappedIndex = idx,
            onPickSubtitle: () {},
          ),
        ),
      ),
    );

    expect(find.text('第一句台词'), findsOneWidget);
    expect(find.text('第二句台词'), findsOneWidget);
    expect(find.text('Second line'), findsOneWidget);

    await tester.tap(find.text('第二句台词'));
    await tester.pump();

    expect(tappedIndex, 1);
  });

  testWidgets('SubtitleView renders empty state with attach button when no cues', (
    tester,
  ) async {
    var picked = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: VesperTheme.build(Brightness.dark),
        home: Scaffold(
          body: SubtitleView(
            document: SubtitleDocument.empty,
            activeIndex: -1,
            anchorIndex: -1,
            style: const SubtitleStyleSettings(),
            onCueTap: (_) {},
            onPickSubtitle: () => picked = true,
          ),
        ),
      ),
    );

    expect(find.text('当前音频尚未匹配台词'), findsOneWidget);
    await tester.tap(find.text('关联 .vtt / .lrc 台词'));
    await tester.pump();
    expect(picked, isTrue);
  });
}
