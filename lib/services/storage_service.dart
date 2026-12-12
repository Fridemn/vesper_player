import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/playback_settings.dart';
import '../models/playlist.dart';

/// 本地离线持久化服务（全部基于 SharedPreferences，无任何网络同步）
class StorageService {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static const _keyFolders = 'vesper_folders_v1';
  static const _keyStandaloneFiles = 'vesper_standalone_files_v1';
  static const _keyPlaylists = 'vesper_playlists_v1';
  static const _keyPositions = 'vesper_track_positions_v1';
  static const _keyManualSubtitles = 'vesper_manual_subtitles_v1';
  static const _keySubtitleOffsets = 'vesper_subtitle_offsets_v1';
  static const _keySubtitleStyle = 'vesper_subtitle_style_v1';
  static const _keyPlaybackMode = 'vesper_playback_mode_v1';
  static const _keyPlaybackSpeed = 'vesper_playback_speed_v1';
  static const _keyThemeMode = 'vesper_theme_mode_v1';
  static const _keyLastTrackPath = 'vesper_last_track_path_v1';
  static const _keyAlbumSettings = 'vesper_album_settings_v1';

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  List<String> loadFolders() => _prefs.getStringList(_keyFolders) ?? const [];

  Future<void> saveFolders(List<String> folders) =>
      _prefs.setStringList(_keyFolders, folders);

  List<String> loadStandaloneFiles() =>
      _prefs.getStringList(_keyStandaloneFiles) ?? const [];

  Future<void> saveStandaloneFiles(List<String> files) =>
      _prefs.setStringList(_keyStandaloneFiles, files);

  List<UserPlaylist> loadPlaylists() {
    final raw = _prefs.getString(_keyPlaylists);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(UserPlaylist.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePlaylists(List<UserPlaylist> playlists) {
    final encoded = jsonEncode(playlists.map((e) => e.toJson()).toList());
    return _prefs.setString(_keyPlaylists, encoded);
  }

  Map<String, int> loadTrackPositionsMs() {
    final raw = _prefs.getString(_keyPositions);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), (value as num).toInt()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveTrackPositionsMs(Map<String, int> positions) {
    // 保留最近 300 条记录，避免无限膨胀
    final trimmed = positions.length > 300
        ? Map<String, int>.fromEntries(
            positions.entries.skip(positions.length - 300),
          )
        : positions;
    return _prefs.setString(_keyPositions, jsonEncode(trimmed));
  }

  Map<String, String> loadManualSubtitles() {
    final raw = _prefs.getString(_keyManualSubtitles);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> saveManualSubtitles(Map<String, String> map) =>
      _prefs.setString(_keyManualSubtitles, jsonEncode(map));

  Map<String, int> loadSubtitleOffsetsMs() {
    final raw = _prefs.getString(_keySubtitleOffsets);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (k, v) => MapEntry(k.toString(), (v as num).toInt()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveSubtitleOffsetsMs(Map<String, int> offsets) =>
      _prefs.setString(_keySubtitleOffsets, jsonEncode(offsets));

  SubtitleStyleSettings loadSubtitleStyle() {
    final raw = _prefs.getString(_keySubtitleStyle);
    if (raw == null || raw.isEmpty) return const SubtitleStyleSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return SubtitleStyleSettings.fromJson(decoded);
      }
    } catch (_) {}
    return const SubtitleStyleSettings();
  }

  Future<void> saveSubtitleStyle(SubtitleStyleSettings style) =>
      _prefs.setString(_keySubtitleStyle, jsonEncode(style.toJson()));

  PlaybackMode loadPlaybackMode() {
    final idx = _prefs.getInt(_keyPlaybackMode) ?? 0;
    if (idx < 0 || idx >= PlaybackMode.values.length) {
      return PlaybackMode.sequential;
    }
    return PlaybackMode.values[idx];
  }

  Future<void> savePlaybackMode(PlaybackMode mode) =>
      _prefs.setInt(_keyPlaybackMode, mode.index);

  double loadPlaybackSpeed() =>
      (_prefs.getDouble(_keyPlaybackSpeed) ?? 1.0).clamp(0.5, 2.0);

  Future<void> savePlaybackSpeed(double speed) =>
      _prefs.setDouble(_keyPlaybackSpeed, speed);

  ThemeMode loadThemeMode() {
    final value = _prefs.getString(_keyThemeMode) ?? 'dark';
    return switch (value) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    return _prefs.setString(_keyThemeMode, value);
  }

  String? loadLastTrackPath() => _prefs.getString(_keyLastTrackPath);

  Future<void> saveLastTrackPath(String path) =>
      _prefs.setString(_keyLastTrackPath, path);

  AlbumBackdropSettings loadAlbumSettings() {
    final raw = _prefs.getString(_keyAlbumSettings);
    if (raw == null || raw.isEmpty) return const AlbumBackdropSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AlbumBackdropSettings.fromJson(decoded);
      }
    } catch (_) {}
    return const AlbumBackdropSettings();
  }

  Future<void> saveAlbumSettings(AlbumBackdropSettings settings) =>
      _prefs.setString(_keyAlbumSettings, jsonEncode(settings.toJson()));
}
