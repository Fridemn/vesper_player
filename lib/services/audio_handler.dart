import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../models/audio_track.dart';

/// 离线音频播放后台处理器（对接 Android 通知栏、锁屏媒体控制与耳机线控）
class VesperAudioHandler extends BaseAudioHandler with SeekHandler {
  VesperAudioHandler() {
    _init();
  }

  final AudioPlayer _player = AudioPlayer();

  Future<void> Function()? onSkipNext;
  Future<void> Function()? onSkipPrevious;
  Future<void> Function()? onTrackCompleted;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;
  Stream<double> get speedStream => _player.speedStream;

  Duration get position => _player.position;
  Duration get duration => _player.duration ?? Duration.zero;
  bool get playing => _player.playing;
  double get speed => _player.speed;

  bool _completionNotified = false;

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    // 拔出耳机或音频焦点被短暂抢占时优雅暂停
    session.becomingNoisyEventStream.listen((_) {
      pause();
    });

    session.interruptionEventStream.listen((event) {
      if (event.begin) {
        switch (event.type) {
          case AudioInterruptionType.duck:
            _player.setVolume(0.35);
          case AudioInterruptionType.pause:
          case AudioInterruptionType.unknown:
            pause();
        }
      } else {
        switch (event.type) {
          case AudioInterruptionType.duck:
            _player.setVolume(1.0);
          case AudioInterruptionType.pause:
          case AudioInterruptionType.unknown:
            break;
        }
      }
    });

    _player.playbackEventStream.listen(_broadcastState);

    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        if (!_completionNotified) {
          _completionNotified = true;
          onTrackCompleted?.call();
        }
      } else {
        _completionNotified = false;
      }
    });

    _player.durationStream.listen((dur) {
      final current = mediaItem.value;
      if (current != null && dur != null && current.duration != dur) {
        mediaItem.add(current.copyWith(duration: dur));
      }
    });
  }

  Future<Duration?> loadTrack(
    AudioTrack track, {
    Duration? initialPosition,
    double speed = 1.0,
    bool autoPlay = true,
  }) async {
    _completionNotified = false;

    final item = MediaItem(
      id: track.path,
      title: track.title,
      album: track.folderName,
      artist: '暮音 · 本地音频',
      artUri: track.coverPath != null ? Uri.file(track.coverPath!) : null,
    );
    mediaItem.add(item);

    // 严格仅使用本地文件 AudioSource.file，绝不产生任何网络请求
    final dur = await _player.setAudioSource(
      AudioSource.file(track.path, tag: item),
      initialPosition: initialPosition,
    );

    if (dur != null) {
      mediaItem.add(item.copyWith(duration: dur));
    }

    await _player.setSpeed(speed);
    if (autoPlay) {
      await play();
    }
    return dur;
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> skipToNext() async {
    await onSkipNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await onSkipPrevious?.call();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  void _broadcastState(PlaybackEvent event) {
    final isPlaying = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (isPlaying) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: isPlaying,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
  }

  Future<void> disposePlayer() async {
    await _player.dispose();
  }
}
