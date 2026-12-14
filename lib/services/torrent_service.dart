import 'dart:async';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:libtorrent_dart/libtorrent_dart.dart' as lt;
import '../models/torrent_model.dart';

class TorrentService {
  static final TorrentService _instance = TorrentService._internal();
  factory TorrentService() => _instance;
  TorrentService._internal();

  lt.Session? _session;
  final Map<String, lt.TorrentHandle> _handles = {};
  final List<TorrentModel> _torrents = [];
  final StreamController<List<TorrentModel>> _torrentsController =
  StreamController<List<TorrentModel>>.broadcast();
  Timer? _pollTimer;

  Stream<List<TorrentModel>> get torrentsStream => _torrentsController.stream;

  String get _downloadPath {
    final box = Hive.box('settings_box');
    final homeDir = 'C:\\Users\\${Platform.environment['USERNAME']}';
    return box.get('download_path', defaultValue: '$homeDir\\Downloads\\SimsekTorrent') as String;
  }

  int get _maxConnections {
    return Hive.box('settings_box').get('max_connections', defaultValue: 50) as int;
  }

  bool get _sequentialDownload {
    return Hive.box('settings_box').get('sequential_download', defaultValue: false) as bool;
  }

  int get _uploadLimit {
    return Hive.box('settings_box').get('upload_limit', defaultValue: 0) as int;
  }

  int get _downloadLimit {
    return Hive.box('settings_box').get('download_limit', defaultValue: 0) as int;
  }

  Future<void> init() async {
    _session = lt.createSession();
    _applyGlobalLimits();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateTorrents());
    await _loadTorrents();
    _torrentsController.add(List.from(_torrents));
  }

  void _applyGlobalLimits() {
    if (_session == null) return;
    // Qlobal sürət limitləri (KB/s -> bytes/s)
    final upLimit = _uploadLimit > 0 ? _uploadLimit * 1024 : -1;
    final downLimit = _downloadLimit > 0 ? _downloadLimit * 1024 : -1;
    _session!.setUploadLimit(upLimit);
    _session!.setDownloadLimit(downLimit);
  }

  Future<void> addTorrentFile(String filePath) async {
    if (_session == null) return;

    Directory(_downloadPath).createSync(recursive: true);

    final handle = _session!.addTorrentFile(
      torrentPath: filePath,
      savePath: _downloadPath,
    );

    final id = handle.id.toString();
    _handles[id] = handle;

    _applyTorrentSettings(handle);

    final fileName = filePath.split(Platform.pathSeparator).last;

    final torrent = TorrentModel(
      id: id,
      name: fileName,
      magnetLink: '',
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 0,
      downloadedSize: 0,
      addedAt: DateTime.now(),
    );

    _torrents.add(torrent);
    await _saveTorrents();
    _updateTorrents();
  }

  Future<void> addMagnet(String magnetLink) async {
    if (_session == null) return;

    Directory(_downloadPath).createSync(recursive: true);

    final handle = _session!.addMagnet(
      magnetUri: magnetLink,
      savePath: _downloadPath,
    );

    final id = handle.id.toString();
    _handles[id] = handle;

    _applyTorrentSettings(handle);

    final torrent = TorrentModel(
      id: id,
      name: 'Yüklənir...',
      magnetLink: magnetLink,
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 0,
      downloadedSize: 0,
      addedAt: DateTime.now(),
    );

    _torrents.add(torrent);
    await _saveTorrents();
    _updateTorrents();
  }

  void _applyTorrentSettings(lt.TorrentHandle handle) {
    handle.setMaxConnections(_maxConnections);
    if (_sequentialDownload) {
      handle.setSequentialDownload(true);
    }
  }

  void _updateTorrents() {
    for (int i = 0; i < _torrents.length; i++) {
      final handle = _handles[_torrents[i].id];
      if (handle != null) {
        final status = handle.getStatus();

        TorrentStatus newStatus;
        if (status.progress >= 1.0) {
          newStatus = TorrentStatus.completed;
        } else if (status.downloadRate == 0 && status.progress > 0) {
          newStatus = TorrentStatus.paused;
        } else {
          newStatus = TorrentStatus.downloading;
        }

        _torrents[i] = _torrents[i].copyWith(
          progress: status.progress,
          downloadSpeed: status.downloadRate.toInt(),
          totalSize: status.totalWanted,
          downloadedSize: status.totalDone,
          status: newStatus,
        );
      }
    }
    _torrentsController.add(List.from(_torrents));
  }

  void pauseTorrent(String id) {
    final handle = _handles[id];
    if (handle != null) {
      handle.pause();
      _updateTorrents();
    }
  }

  void resumeTorrent(String id) {
    final handle = _handles[id];
    if (handle != null) {
      handle.resume();
      _updateTorrents();
    }
  }

  void removeTorrent(String id) {
    final handle = _handles[id];
    if (handle != null && _session != null) {
      _session!.removeTorrent(handle);
      _handles.remove(id);
    }
    _torrents.removeWhere((t) => t.id == id);
    _saveTorrents();
    _updateTorrents();
  }

  Future<void> _saveTorrents() async {
    final box = Hive.box('torrents_box');
    final List<Map<String, dynamic>> data = _torrents.map((t) => t.toJson()).toList();
    await box.put('active_torrents', data);
  }

  Future<void> _loadTorrents() async {
    final box = Hive.box('torrents_box');
    final List<dynamic>? data = box.get('active_torrents') as List<dynamic>?;
    if (data != null) {
      for (final item in data) {
        final Map<String, dynamic> json = Map<String, dynamic>.from(item as Map);
        final torrent = TorrentModel.fromJson(json);
        _torrents.add(torrent);
        if (torrent.magnetLink.isNotEmpty) {
          await addMagnet(torrent.magnetLink);
        }
      }
    }
  }

  void dispose() {
    _pollTimer?.cancel();
    for (final handle in _handles.values) {
      if (_session != null) {
        _session!.removeTorrent(handle);
      }
    }
    _session?.close();
    _torrentsController.close();
  }
}