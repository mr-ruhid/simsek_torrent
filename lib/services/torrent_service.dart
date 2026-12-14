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

  Future<void> init() async {
    _session = lt.createSession();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateTorrents());
    _torrentsController.add(List.from(_torrents));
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

    final fileName = filePath.split(Platform.pathSeparator).last;

    _torrents.add(TorrentModel(
      id: id,
      name: fileName,
      magnetLink: '',
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 0,
      downloadedSize: 0,
      addedAt: DateTime.now(),
    ));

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

    _torrents.add(TorrentModel(
      id: id,
      name: 'Yüklənir...',
      magnetLink: magnetLink,
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 0,
      downloadedSize: 0,
      addedAt: DateTime.now(),
    ));

    _updateTorrents();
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
    _updateTorrents();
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