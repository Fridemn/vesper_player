import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

import '../models/audio_track.dart';
import '../models/directory_playlist.dart';
import '../models/playback_settings.dart';
import '../models/playlist.dart';
import '../models/subtitle_cue.dart';
import '../services/audio_handler.dart';
import '../services/chinese_converter.dart';
import '../services/media_scanner.dart';
import '../services/storage_service.dart';
import '../services/subtitle_parser.dart';

/// 应用核心状态控制器：协调按目录自动划分的曲库、繁转简台词同步、后台播放、自定义列表与睡眠定时
class VesperController extends ChangeNotifier {
  VesperController({
    required StorageService storage,
    required VesperAudioHandler audioHandler,
  }) : _storage = storage,
       _audio = audioHandler {
    _bindAudioStreams();
  }

  final StorageService _storage;
  final VesperAudioHandler _audio;

  // --- 主题 ---
  ThemeMode _themeMode = ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;

  // --- 根目录与按目录自动划分的列表 ---
  List<String> _folders = [];
  List<String> _standaloneFiles = [];
  List<DirectoryPlaylist> _directoryPlaylists = [];
  Map<String, AudioTrack> _trackIndexByPath = {};
  Map<String, String> _manualSubtitles = {};
  Map<String, int> _trackPositionsMs = {};
  Map<String, int> _subtitleOffsetsMs = {};
  bool _isScanning = false;
  String? _selectedRootFilter;
  String _searchQuery = '';

  List<String> get folders => List.unmodifiable(_folders);
  List<DirectoryPlaylist> get directoryPlaylists =>
      List.unmodifiable(_directoryPlaylists);
  int get totalTrackCount => _trackIndexByPath.length;
  bool get isScanning => _isScanning;
  String? get selectedRootFilter => _selectedRootFilter;
  String get searchQuery => _searchQuery;

  List<DirectoryPlaylist> get filteredDirectoryPlaylists {
    final q = _searchQuery.toLowerCase();
    return _directoryPlaylists.where((dp) {
      if (_selectedRootFilter != null && dp.rootPath != _selectedRootFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      if (dp.name.toLowerCase().contains(q) ||
          dp.relativePath.toLowerCase().contains(q)) {
        return true;
      }
      return dp.tracks.any((t) => t.title.toLowerCase().contains(q));
    }).toList();
  }

  DirectoryPlaylist? findDirectoryPlaylist(String directoryPath) {
    for (final dp in _directoryPlaylists) {
      if (dp.directoryPath == directoryPath) return dp;
    }
    return null;
  }

  // --- 播放队列与状态 ---
  List<AudioTrack> _queue = [];
  int _queueIndex = -1;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  double _speed = 1.0;
  PlaybackMode _playbackMode = PlaybackMode.sequential;
  bool _loopCurrentCue = false;
  int? _lockedLoopCueIndex;
  String? _lastError;

  List<AudioTrack> get queue => List.unmodifiable(_queue);
  int get queueIndex => _queueIndex;
  AudioTrack? get currentTrack =>
      (_queueIndex >= 0 && _queueIndex < _queue.length)
          ? _queue[_queueIndex]
          : null;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _isPlaying;
  double get speed => _speed;
  PlaybackMode get playbackMode => _playbackMode;
  bool get loopCurrentCue => _loopCurrentCue;
  String? get lastError => _lastError;

  // --- 台词状态（保留原始解析文档，支持即时切换繁转简） ---
  SubtitleDocument _rawSubtitleDoc = SubtitleDocument.empty;
  SubtitleDocument _subtitleDoc = SubtitleDocument.empty;
  SubtitleCandidate? _activeSubtitleCandidate;
  int _activeCueIndex = -1;
  int _anchorCueIndex = -1;
  SubtitleStyleSettings _subtitleStyle = const SubtitleStyleSettings();

  SubtitleDocument get subtitleDoc => _subtitleDoc;
  SubtitleCandidate? get activeSubtitleCandidate => _activeSubtitleCandidate;
  int get activeCueIndex => _activeCueIndex;
  int get anchorCueIndex => _anchorCueIndex;
  SubtitleStyleSettings get subtitleStyle => _subtitleStyle;

  int get currentSubtitleOffsetMs {
    final track = currentTrack;
    if (track == null) return 0;
    return _subtitleOffsetsMs[track.path] ?? 0;
  }

  SubtitleCue? get activeCue {
    if (_activeCueIndex >= 0 && _activeCueIndex < _subtitleDoc.cues.length) {
      return _subtitleDoc.cues[_activeCueIndex];
    }
    return null;
  }

  SubtitleCue? get previewCue {
    if (activeCue != null) return activeCue;
    if (_anchorCueIndex >= 0 && _anchorCueIndex < _subtitleDoc.cues.length) {
      return _subtitleDoc.cues[_anchorCueIndex];
    }
    return null;
  }

  // --- 自定义歌单 ---
  List<UserPlaylist> _playlists = [];
  List<UserPlaylist> get playlists => List.unmodifiable(_playlists);

  // --- 睡眠定时 ---
  SleepTimerType _sleepTimerType = SleepTimerType.off;
  Duration _sleepRemaining = Duration.zero;
  Timer? _sleepTicker;

  SleepTimerType get sleepTimerType => _sleepTimerType;
  Duration get sleepRemaining => _sleepRemaining;
  bool get hasSleepTimer => _sleepTimerType != SleepTimerType.off;

  // --- 音乐相册背景轮播 ---
  AlbumBackdropSettings _albumSettings = const AlbumBackdropSettings();
  int _albumImageIndex = 0;
  String? _lastAlbumFolderPath;
  Timer? _albumSlideshowTimer;

  AlbumBackdropSettings get albumSettings => _albumSettings;
  List<String> get currentAlbumImages => currentTrack?.albumImages ?? const [];
  int get albumImageIndex {
    final imgs = currentAlbumImages;
    if (imgs.isEmpty) return 0;
    return _albumImageIndex.clamp(0, imgs.length - 1);
  }

  String? get currentAlbumImagePath {
    final imgs = currentAlbumImages;
    if (imgs.isEmpty) return null;
    return imgs[albumImageIndex];
  }

  // --- 内部订阅与节流 ---
  final List<StreamSubscription<dynamic>> _subs = [];
  DateTime _lastPositionSaveTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastLoopSeekTime = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> initialize() async {
    _themeMode = _storage.loadThemeMode();
    _folders = List<String>.from(_storage.loadFolders());
    _standaloneFiles = List<String>.from(_storage.loadStandaloneFiles());
    _playlists = List<UserPlaylist>.from(_storage.loadPlaylists());
    _trackPositionsMs = _storage.loadTrackPositionsMs();
    _manualSubtitles = _storage.loadManualSubtitles();
    _subtitleOffsetsMs = _storage.loadSubtitleOffsetsMs();
    _subtitleStyle = _storage.loadSubtitleStyle();
    _albumSettings = _storage.loadAlbumSettings();
    _playbackMode = _storage.loadPlaybackMode();
    _speed = _storage.loadPlaybackSpeed();

    // 预加载离线繁转简 OpenCC 词典
    try {
      await OfflineChineseConverter.instance.ensureLoaded();
    } catch (_) {}

    await rescanLibrary();

    // 恢复上次收听曲目及其所在目录的独立队列（绝不混入其他目录）
    final lastPath = _storage.loadLastTrackPath();
    if (lastPath != null) {
      for (final dp in _directoryPlaylists) {
        final idx = dp.tracks.indexWhere((t) => t.path == lastPath);
        if (idx != -1) {
          _queue = List<AudioTrack>.from(dp.tracks);
          _queueIndex = idx;
          final track = _queue[idx];
          final savedMs = _trackPositionsMs[track.path] ?? 0;
          await _loadTrackInternal(
            track,
            autoPlay: false,
            initialPosition: Duration(milliseconds: savedMs),
          );
          break;
        }
      }
    }

    notifyListeners();
  }

  void _bindAudioStreams() {
    _audio.onSkipNext = () => skipNext(userInitiated: true);
    _audio.onSkipPrevious = skipPrevious;
    _audio.onTrackCompleted = _handleTrackCompleted;

    _subs.add(
      _audio.positionStream.listen((pos) {
        _position = pos;
        _updateActiveCueForPosition(pos);
        _checkSingleCueLoop(pos);
        _throttledSaveProgress(pos);
        notifyListeners();
      }),
    );

    _subs.add(
      _audio.durationStream.listen((dur) {
        if (dur != null) {
          _duration = dur;
          notifyListeners();
        }
      }),
    );

    _subs.add(
      _audio.playingStream.listen((playing) {
        _isPlaying = playing;
        _syncAlbumSlideshowTimer();
        notifyListeners();
      }),
    );

    _subs.add(
      _audio.speedStream.listen((spd) {
        _speed = spd;
        notifyListeners();
      }),
    );
  }

  // ==================== 权限与本地目录管理 ====================

  Future<bool> ensureStoragePermission() async {
    if (!Platform.isAndroid) return true;

    if (await Permission.manageExternalStorage.isGranted) {
      return true;
    }

    final manageStatus = await Permission.manageExternalStorage.request();
    if (manageStatus.isGranted) {
      return true;
    }

    final audioStatus = await Permission.audio.request();
    if (audioStatus.isGranted) return true;

    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted;
  }

  Future<String?> addDirectory() async {
    await ensureStoragePermission();
    final selectedDir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: '选择本地音频根目录',
    );
    if (selectedDir == null || selectedDir.isEmpty) return null;

    if (!_folders.contains(selectedDir)) {
      _folders.add(selectedDir);
      await _storage.saveFolders(_folders);
    }
    await rescanLibrary();
    return selectedDir;
  }

  Future<void> removeDirectory(String dirPath) async {
    _folders.remove(dirPath);
    if (_selectedRootFilter == dirPath) {
      _selectedRootFilter = null;
    }
    await _storage.saveFolders(_folders);
    await rescanLibrary();
  }

  Future<int> importAudioFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: MediaScanner.audioExtensions
          .map((e) => e.replaceFirst('.', ''))
          .toList(),
    );
    if (result == null || result.files.isEmpty) return 0;

    var added = 0;
    for (final f in result.files) {
      final path = f.path;
      if (path != null && !_standaloneFiles.contains(path)) {
        _standaloneFiles.add(path);
        added++;
      }
    }
    if (added > 0) {
      await _storage.saveStandaloneFiles(_standaloneFiles);
      await rescanLibrary();
    }
    return added;
  }

  Future<void> rescanLibrary() async {
    _isScanning = true;
    notifyListeners();

    try {
      final scannedGroups = await MediaScanner.scanDirectoryPlaylists(
        _folders,
        manualSubtitleMap: _manualSubtitles,
      );

      final existingPaths = <String>{
        for (final g in scannedGroups)
          for (final t in g.tracks) t.path,
      };

      // 单文件导入也按其所在目录归组，绝不混入大杂烩列表
      final standaloneByDir = <String, List<AudioTrack>>{};
      for (final filePath in _standaloneFiles) {
        if (existingPaths.contains(filePath)) continue;
        final track = await MediaScanner.buildTrackFromFile(
          filePath,
          manualSubtitlePath: _manualSubtitles[filePath],
        );
        if (track != null) {
          standaloneByDir.putIfAbsent(track.folderPath, () => []).add(track);
        }
      }

      final extraGroups = <DirectoryPlaylist>[];
      for (final entry in standaloneByDir.entries) {
        final tracks = entry.value
          ..sort((a, b) => MediaScanner.naturalCompare(a.title, b.title));
        final folderName = p.basename(entry.key);
        extraGroups.add(
          DirectoryPlaylist(
            directoryPath: entry.key,
            name: folderName,
            relativePath: folderName,
            rootPath: entry.key,
            tracks: tracks,
            coverPath: tracks.first.coverPath,
            albumImages: tracks.first.albumImages,
          ),
        );
      }

      _directoryPlaylists = [...scannedGroups, ...extraGroups];
      _trackIndexByPath = {
        for (final g in _directoryPlaylists)
          for (final t in g.tracks) t.path: t,
      };

      if (_queue.isNotEmpty) {
        _queue = _queue.map((t) => _trackIndexByPath[t.path] ?? t).toList();
      }
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  void setRootFilter(String? rootPath) {
    _selectedRootFilter = rootPath;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query.trim();
    notifyListeners();
  }

  // ==================== 播放与台词控制 ====================

  Future<void> playDirectoryPlaylist(
    DirectoryPlaylist dirPlaylist, {
    int startIndex = 0,
    bool resumeSavedPosition = true,
  }) async {
    if (dirPlaylist.tracks.isEmpty) return;
    final idx = startIndex.clamp(0, dirPlaylist.tracks.length - 1);
    await playTrack(
      dirPlaylist.tracks[idx],
      fromQueue: dirPlaylist.tracks,
      resumeSavedPosition: resumeSavedPosition,
    );
  }

  Future<void> playTrack(
    AudioTrack track, {
    required List<AudioTrack> fromQueue,
    bool resumeSavedPosition = true,
  }) async {
    final targetQueue =
        fromQueue.isNotEmpty ? List<AudioTrack>.from(fromQueue) : [track];

    var index = targetQueue.indexWhere((t) => t.path == track.path);
    if (index == -1) {
      targetQueue.insert(0, track);
      index = 0;
    }

    _queue = targetQueue;
    _queueIndex = index;
    _loopCurrentCue = false;
    _lockedLoopCueIndex = null;

    final savedMs =
        resumeSavedPosition ? (_trackPositionsMs[track.path] ?? 0) : 0;
    await _loadTrackInternal(
      track,
      autoPlay: true,
      initialPosition:
          savedMs > 2000 ? Duration(milliseconds: savedMs) : Duration.zero,
    );
  }

  Future<void> _loadTrackInternal(
    AudioTrack track, {
    required bool autoPlay,
    Duration initialPosition = Duration.zero,
  }) async {
    _lastError = null;
    _position = initialPosition;
    _duration = Duration.zero;
    _activeCueIndex = -1;
    _anchorCueIndex = -1;

    // 同目录切歌时延续相册当前图片进度，跨目录时从第一张开始
    if (_lastAlbumFolderPath != track.folderPath) {
      _lastAlbumFolderPath = track.folderPath;
      _albumImageIndex = 0;
    } else if (track.albumImages.isNotEmpty &&
        _albumImageIndex >= track.albumImages.length) {
      _albumImageIndex = 0;
    }
    _syncAlbumSlideshowTimer();
    notifyListeners();

    await _storage.saveLastTrackPath(track.path);

    final subtitleFuture = _loadSubtitleForTrack(track);

    try {
      final dur = await _audio.loadTrack(
        track,
        initialPosition: initialPosition,
        speed: _speed,
        autoPlay: autoPlay,
      );
      if (dur != null) {
        _duration = dur;
        if (initialPosition > Duration.zero &&
            dur - initialPosition < const Duration(seconds: 3)) {
          await _audio.seek(Duration.zero);
          _position = Duration.zero;
        }
      }
    } catch (e) {
      _lastError = '无法播放本地音频：$e';
    }

    await subtitleFuture;
    _updateActiveCueForPosition(_position);
    notifyListeners();
  }

  Future<void> _loadSubtitleForTrack(
    AudioTrack track, {
    SubtitleCandidate? preferred,
  }) async {
    final candidate = preferred ?? track.primarySubtitle;
    if (candidate == null) {
      _activeSubtitleCandidate = null;
      _rawSubtitleDoc = SubtitleDocument.empty;
      _subtitleDoc = SubtitleDocument.empty;
      return;
    }

    _activeSubtitleCandidate = candidate;
    try {
      _rawSubtitleDoc = await SubtitleParser.parseFile(candidate.path);
      _applySubtitleTransform();
    } catch (_) {
      _rawSubtitleDoc = SubtitleDocument.empty;
      _subtitleDoc = SubtitleDocument.empty;
    }
  }

  void _applySubtitleTransform() {
    if (_rawSubtitleDoc.isEmpty) {
      _subtitleDoc = SubtitleDocument.empty;
      return;
    }
    if (_subtitleStyle.convertTraditionalToSimplified &&
        OfflineChineseConverter.instance.isLoaded) {
      _subtitleDoc =
          OfflineChineseConverter.instance.convertDocument(_rawSubtitleDoc);
    } else {
      _subtitleDoc = _rawSubtitleDoc;
    }
  }

  Future<void> selectSubtitleCandidate(SubtitleCandidate candidate) async {
    final track = currentTrack;
    if (track == null) return;
    _loopCurrentCue = false;
    _lockedLoopCueIndex = null;
    await _loadSubtitleForTrack(track, preferred: candidate);
    _updateActiveCueForPosition(_position);
    notifyListeners();
  }

  Future<bool> pickExternalSubtitleForCurrentTrack() async {
    final track = currentTrack;
    if (track == null) return false;

    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['vtt', 'lrc'],
    );
    final subPath = result?.files.single.path;
    if (subPath == null || subPath.isEmpty) return false;

    _manualSubtitles[track.path] = subPath;
    await _storage.saveManualSubtitles(_manualSubtitles);

    final ext = p.extension(subPath).toLowerCase();
    final candidate = SubtitleCandidate(
      path: subPath,
      fileName: p.basename(subPath),
      format: ext == '.lrc' ? SubtitleFormat.lrc : SubtitleFormat.vtt,
      isManual: true,
    );

    final updatedSubtitles = [
      candidate,
      ...track.subtitles.where((s) => s.path != subPath),
    ];
    final updatedTrack = track.copyWith(subtitles: updatedSubtitles);
    _queue[_queueIndex] = updatedTrack;
    _trackIndexByPath[track.path] = updatedTrack;

    // 同步更新目录列表内该曲目
    _directoryPlaylists = _directoryPlaylists.map((dp) {
      final idx = dp.tracks.indexWhere((t) => t.path == track.path);
      if (idx == -1) return dp;
      final nextTracks = List<AudioTrack>.from(dp.tracks);
      nextTracks[idx] = updatedTrack;
      return dp.copyWith(tracks: nextTracks);
    }).toList();

    await _loadSubtitleForTrack(updatedTrack, preferred: candidate);
    _updateActiveCueForPosition(_position);
    notifyListeners();
    return true;
  }

  Future<void> togglePlayPause() async {
    if (currentTrack == null) {
      if (_directoryPlaylists.isNotEmpty) {
        await playDirectoryPlaylist(_directoryPlaylists.first);
      }
      return;
    }
    if (_isPlaying) {
      await _audio.pause();
    } else {
      await _audio.play();
    }
  }

  Future<void> seek(Duration target) async {
    final clamped = _clampDuration(target);
    _position = clamped;
    _updateActiveCueForPosition(clamped);
    notifyListeners();
    await _audio.seek(clamped);
  }

  Future<void> seekBy(Duration delta) => seek(_position + delta);

  Future<void> seekToCue(int index, {bool autoPlay = false}) async {
    if (index < 0 || index >= _subtitleDoc.cues.length) return;
    final cue = _subtitleDoc.cues[index];
    final offset = Duration(milliseconds: currentSubtitleOffsetMs);
    final rawAudioTarget = cue.start - offset;
    final target = rawAudioTarget.isNegative ? Duration.zero : rawAudioTarget;

    if (_loopCurrentCue) {
      _lockedLoopCueIndex = index;
    }

    await seek(target);
    if (autoPlay && !_isPlaying) {
      await _audio.play();
    }
  }

  Future<void> seekPreviousCue() async {
    if (_subtitleDoc.isEmpty) {
      await seekBy(const Duration(seconds: -5));
      return;
    }
    final currentIdx = _activeCueIndex >= 0 ? _activeCueIndex : _anchorCueIndex;
    if (currentIdx <= 0) {
      await seekToCue(0);
      return;
    }
    final currentCue = _subtitleDoc.cues[currentIdx];
    final effectivePos =
        _position + Duration(milliseconds: currentSubtitleOffsetMs);
    if (effectivePos - currentCue.start > const Duration(milliseconds: 1800)) {
      await seekToCue(currentIdx);
    } else {
      await seekToCue(currentIdx - 1);
    }
  }

  Future<void> seekNextCue() async {
    if (_subtitleDoc.isEmpty) {
      await seekBy(const Duration(seconds: 5));
      return;
    }
    final currentIdx = _activeCueIndex >= 0 ? _activeCueIndex : _anchorCueIndex;
    final nextIdx = (currentIdx + 1).clamp(0, _subtitleDoc.cues.length - 1);
    await seekToCue(nextIdx);
  }

  void toggleLoopCurrentCue() {
    if (_subtitleDoc.isEmpty) {
      _loopCurrentCue = false;
      _lockedLoopCueIndex = null;
      notifyListeners();
      return;
    }
    _loopCurrentCue = !_loopCurrentCue;
    if (_loopCurrentCue) {
      final idx = _activeCueIndex >= 0
          ? _activeCueIndex
          : (_anchorCueIndex >= 0 ? _anchorCueIndex : 0);
      _lockedLoopCueIndex = idx;
    } else {
      _lockedLoopCueIndex = null;
    }
    notifyListeners();
  }

  Future<void> skipNext({bool userInitiated = false}) async {
    if (_queue.isEmpty) return;

    if (!userInitiated && _playbackMode == PlaybackMode.repeatOne) {
      await _loadTrackInternal(
        _queue[_queueIndex],
        autoPlay: true,
        initialPosition: Duration.zero,
      );
      return;
    }

    if (_queueIndex + 1 < _queue.length) {
      _queueIndex++;
      await _loadTrackInternal(
        _queue[_queueIndex],
        autoPlay: true,
        initialPosition: Duration.zero,
      );
    } else if (_playbackMode == PlaybackMode.repeatAll || userInitiated) {
      _queueIndex = 0;
      await _loadTrackInternal(
        _queue[_queueIndex],
        autoPlay: true,
        initialPosition: Duration.zero,
      );
    }
  }

  Future<void> skipPrevious() async {
    if (_queue.isEmpty) return;
    if (_position > const Duration(seconds: 4)) {
      await seek(Duration.zero);
      return;
    }
    if (_queueIndex > 0) {
      _queueIndex--;
    } else {
      _queueIndex = _queue.length - 1;
    }
    await _loadTrackInternal(
      _queue[_queueIndex],
      autoPlay: true,
      initialPosition: Duration.zero,
    );
  }

  Future<void> _handleTrackCompleted() async {
    final track = currentTrack;
    if (track != null) {
      _trackPositionsMs[track.path] = 0;
      unawaited(_storage.saveTrackPositionsMs(_trackPositionsMs));
    }

    if (_sleepTimerType == SleepTimerType.endOfTrack) {
      cancelSleepTimer();
      await _audio.pause();
      return;
    }

    if (_playbackMode == PlaybackMode.repeatOne) {
      await seek(Duration.zero);
      await _audio.play();
      return;
    }

    if (_queueIndex + 1 < _queue.length) {
      await skipNext();
    } else if (_playbackMode == PlaybackMode.repeatAll) {
      await skipNext();
    } else {
      await _audio.pause();
    }
  }

  Future<void> setSpeed(double newSpeed) async {
    final clamped = newSpeed.clamp(0.5, 2.0);
    _speed = clamped;
    await _audio.setSpeed(clamped);
    await _storage.savePlaybackSpeed(clamped);
    notifyListeners();
  }

  Future<void> cyclePlaybackMode() async {
    _playbackMode = _playbackMode.next;
    await _storage.savePlaybackMode(_playbackMode);
    notifyListeners();
  }

  Future<void> setPlaybackMode(PlaybackMode mode) async {
    _playbackMode = mode;
    await _storage.savePlaybackMode(mode);
    notifyListeners();
  }

  Future<void> adjustSubtitleOffsetMs(int deltaMs) async {
    final track = currentTrack;
    if (track == null) return;
    final next = ((_subtitleOffsetsMs[track.path] ?? 0) + deltaMs).clamp(
      -30000,
      30000,
    );
    _subtitleOffsetsMs[track.path] = next;
    await _storage.saveSubtitleOffsetsMs(_subtitleOffsetsMs);
    _updateActiveCueForPosition(_position);
    notifyListeners();
  }

  Future<void> resetSubtitleOffset() async {
    final track = currentTrack;
    if (track == null) return;
    _subtitleOffsetsMs.remove(track.path);
    await _storage.saveSubtitleOffsetsMs(_subtitleOffsetsMs);
    _updateActiveCueForPosition(_position);
    notifyListeners();
  }

  Future<void> updateSubtitleStyle(SubtitleStyleSettings style) async {
    final t2sChanged =
        style.convertTraditionalToSimplified !=
        _subtitleStyle.convertTraditionalToSimplified;
    _subtitleStyle = style;
    await _storage.saveSubtitleStyle(style);
    if (t2sChanged) {
      _applySubtitleTransform();
      _updateActiveCueForPosition(_position);
    }
    notifyListeners();
  }

  Future<void> toggleThemeMode() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await _storage.saveThemeMode(_themeMode);
    notifyListeners();
  }

  // ==================== 音乐相册背景控制 ====================

  Future<void> updateAlbumSettings(AlbumBackdropSettings settings) async {
    _albumSettings = settings;
    await _storage.saveAlbumSettings(settings);
    _syncAlbumSlideshowTimer();
    notifyListeners();
  }

  void nextAlbumImage() {
    final imgs = currentAlbumImages;
    if (imgs.length <= 1) return;
    _albumImageIndex = (_albumImageIndex + 1) % imgs.length;
    _syncAlbumSlideshowTimer();
    notifyListeners();
  }

  void previousAlbumImage() {
    final imgs = currentAlbumImages;
    if (imgs.length <= 1) return;
    _albumImageIndex = (_albumImageIndex - 1 + imgs.length) % imgs.length;
    _syncAlbumSlideshowTimer();
    notifyListeners();
  }

  void selectAlbumImage(int index) {
    final imgs = currentAlbumImages;
    if (imgs.isEmpty) return;
    _albumImageIndex = index.clamp(0, imgs.length - 1);
    _syncAlbumSlideshowTimer();
    notifyListeners();
  }

  void _syncAlbumSlideshowTimer() {
    _albumSlideshowTimer?.cancel();
    _albumSlideshowTimer = null;

    final imgs = currentAlbumImages;
    if (!_albumSettings.enabled ||
        !_isPlaying ||
        imgs.length <= 1 ||
        _albumSettings.intervalSeconds <= 0) {
      return;
    }

    _albumSlideshowTimer = Timer.periodic(
      Duration(seconds: _albumSettings.intervalSeconds),
      (_) {
        final list = currentAlbumImages;
        if (list.length <= 1) return;
        _albumImageIndex = (_albumImageIndex + 1) % list.length;
        notifyListeners();
      },
    );
  }

  // ==================== 睡眠定时 ====================

  void setSleepCountdown(Duration duration) {
    _sleepTicker?.cancel();
    _sleepTimerType = SleepTimerType.countdown;
    _sleepRemaining = duration;
    notifyListeners();

    _sleepTicker = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_sleepRemaining <= const Duration(seconds: 1)) {
        timer.cancel();
        _sleepTimerType = SleepTimerType.off;
        _sleepRemaining = Duration.zero;
        notifyListeners();
        await _audio.pause();
      } else {
        _sleepRemaining -= const Duration(seconds: 1);
        notifyListeners();
      }
    });
  }

  void setSleepEndOfTrack() {
    _sleepTicker?.cancel();
    _sleepTimerType = SleepTimerType.endOfTrack;
    _sleepRemaining = Duration.zero;
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTicker?.cancel();
    _sleepTicker = null;
    _sleepTimerType = SleepTimerType.off;
    _sleepRemaining = Duration.zero;
    notifyListeners();
  }

  // ==================== 自定义歌单管理 ====================

  Future<UserPlaylist> createPlaylist(String name) async {
    final cleaned = name.trim();
    final playlist = UserPlaylist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: cleaned.isEmpty ? '新建列表' : cleaned,
      trackPaths: const [],
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _playlists.add(playlist);
    await _storage.savePlaylists(_playlists);
    notifyListeners();
    return playlist;
  }

  Future<void> renamePlaylist(String playlistId, String newName) async {
    final cleaned = newName.trim();
    if (cleaned.isEmpty) return;
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    _playlists[idx] = _playlists[idx].copyWith(name: cleaned);
    await _storage.savePlaylists(_playlists);
    notifyListeners();
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    await _storage.savePlaylists(_playlists);
    notifyListeners();
  }

  Future<bool> addTrackToPlaylist(String playlistId, AudioTrack track) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return false;
    final list = _playlists[idx];
    if (list.trackPaths.contains(track.path)) return false;

    _playlists[idx] = list.copyWith(
      trackPaths: [...list.trackPaths, track.path],
    );
    await _storage.savePlaylists(_playlists);
    notifyListeners();
    return true;
  }

  Future<void> removeTrackFromPlaylist(
    String playlistId,
    String trackPath,
  ) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final list = _playlists[idx];
    _playlists[idx] = list.copyWith(
      trackPaths: list.trackPaths.where((p) => p != trackPath).toList(),
    );
    await _storage.savePlaylists(_playlists);
    notifyListeners();
  }

  Future<void> reorderPlaylistTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final paths = List<String>.from(_playlists[idx].trackPaths);
    if (newIndex > oldIndex) newIndex--;
    if (oldIndex < 0 ||
        oldIndex >= paths.length ||
        newIndex < 0 ||
        newIndex >= paths.length) {
      return;
    }
    final moved = paths.removeAt(oldIndex);
    paths.insert(newIndex, moved);
    _playlists[idx] = _playlists[idx].copyWith(trackPaths: paths);
    await _storage.savePlaylists(_playlists);
    notifyListeners();
  }

  List<AudioTrack> resolvePlaylistTracks(UserPlaylist playlist) {
    final result = <AudioTrack>[];
    for (final path in playlist.trackPaths) {
      final track = _trackIndexByPath[path];
      if (track != null) {
        result.add(track);
      }
    }
    return result;
  }

  // ==================== 内部辅助 ====================

  void _updateActiveCueForPosition(Duration pos) {
    if (_subtitleDoc.isEmpty) {
      _activeCueIndex = -1;
      _anchorCueIndex = -1;
      return;
    }
    final effective = pos + Duration(milliseconds: currentSubtitleOffsetMs);
    final located = _subtitleDoc.locate(
      effective.isNegative ? Duration.zero : effective,
    );
    _activeCueIndex = located.activeIndex;
    _anchorCueIndex = located.anchorIndex;
  }

  void _checkSingleCueLoop(Duration pos) {
    if (!_loopCurrentCue || !_isPlaying || _lockedLoopCueIndex == null) return;
    final idx = _lockedLoopCueIndex!;
    if (idx < 0 || idx >= _subtitleDoc.cues.length) return;

    final now = DateTime.now();
    if (now.difference(_lastLoopSeekTime) < const Duration(milliseconds: 350)) {
      return;
    }

    final cue = _subtitleDoc.cues[idx];
    final nextStart = idx + 1 < _subtitleDoc.cues.length
        ? _subtitleDoc.cues[idx + 1].start
        : null;
    final endBoundary = cue.end ?? nextStart;
    if (endBoundary == null) return;

    final offset = Duration(milliseconds: currentSubtitleOffsetMs);
    final effective = pos + offset;
    if (effective >= endBoundary - const Duration(milliseconds: 60)) {
      _lastLoopSeekTime = now;
      final target = cue.start - offset;
      unawaited(_audio.seek(target.isNegative ? Duration.zero : target));
    }
  }

  void _throttledSaveProgress(Duration pos) {
    final track = currentTrack;
    if (track == null || !_isPlaying) return;
    final now = DateTime.now();
    if (now.difference(_lastPositionSaveTime) < const Duration(seconds: 4)) {
      return;
    }
    _lastPositionSaveTime = now;
    _trackPositionsMs[track.path] = pos.inMilliseconds;
    unawaited(_storage.saveTrackPositionsMs(_trackPositionsMs));
  }

  Duration _clampDuration(Duration d) {
    if (d.isNegative) return Duration.zero;
    if (_duration > Duration.zero && d > _duration) return _duration;
    return d;
  }

  @override
  void dispose() {
    _sleepTicker?.cancel();
    _albumSlideshowTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
