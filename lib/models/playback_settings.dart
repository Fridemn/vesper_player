import 'package:flutter/material.dart';

enum PlaybackMode {
  sequential,
  repeatAll,
  repeatOne;

  String get label => switch (this) {
    PlaybackMode.sequential => '顺序播放',
    PlaybackMode.repeatAll => '列表循环',
    PlaybackMode.repeatOne => '单曲循环',
  };

  PlaybackMode get next => switch (this) {
    PlaybackMode.sequential => PlaybackMode.repeatAll,
    PlaybackMode.repeatAll => PlaybackMode.repeatOne,
    PlaybackMode.repeatOne => PlaybackMode.sequential,
  };
}

class SubtitleStyleSettings {
  const SubtitleStyleSettings({
    this.fontSize = 18.0,
    this.lineHeight = 1.65,
    this.textAlign = TextAlign.center,
    this.showTimestamps = false,
  });

  final double fontSize;
  final double lineHeight;
  final TextAlign textAlign;
  final bool showTimestamps;

  SubtitleStyleSettings copyWith({
    double? fontSize,
    double? lineHeight,
    TextAlign? textAlign,
    bool? showTimestamps,
  }) {
    return SubtitleStyleSettings(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      textAlign: textAlign ?? this.textAlign,
      showTimestamps: showTimestamps ?? this.showTimestamps,
    );
  }

  Map<String, dynamic> toJson() => {
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'alignCenter': textAlign == TextAlign.center,
    'showTimestamps': showTimestamps,
  };

  factory SubtitleStyleSettings.fromJson(Map<String, dynamic> json) {
    return SubtitleStyleSettings(
      fontSize: (json['fontSize'] as num?)?.toDouble().clamp(14.0, 28.0) ?? 18.0,
      lineHeight:
          (json['lineHeight'] as num?)?.toDouble().clamp(1.3, 2.1) ?? 1.65,
      textAlign: (json['alignCenter'] as bool? ?? true)
          ? TextAlign.center
          : TextAlign.left,
      showTimestamps: json['showTimestamps'] as bool? ?? false,
    );
  }
}

enum SleepTimerType {
  off,
  countdown,
  endOfTrack,
}
