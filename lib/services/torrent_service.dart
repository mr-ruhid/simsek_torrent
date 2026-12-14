import 'dart:async';
import 'package:libtorrent_dart/libtorrent_dart.dart';
import '../models/torrent_model.dart';

class TorrentService {
  static final TorrentService _instance = TorrentService._internal();
  factory TorrentService() => _instance;
  TorrentService._internal();

  Session? _session;
  final Map<String, TorrentHandle> _torrents = {};
  final StreamController<List<TorrentModel>> _torrentsController =
  StreamController<List<TorrentModel>>.broadcast();

  Stream<List<TorrentModel>> get torrentsStream => _torrentsController.stream;

  Future<void> init() async {
    _session = createSession();
    _startPolling();
  }

  void _startPolling() {
    Timer.periodic(const Duration(seconds: 1), (_) {
      _updateTorrents();
    });
  }

  void _updateTorrents() {
    if (_session == null) return;

    final List<TorrentModel> torrents = [];

    for (final entry in _torrents.entries) {
      final handle = entry.value;
      final status = handle.getStatus();

      torrents.add(TorrentModel(
        id: entry.key,
        name: handle.name,
        magnetLink: '',
        status: _mapStatus(status.state),
        progress: status.progress,
        downloadSpeed: status.downloadRate,
        totalSize: status.total,
        downloadedSize: status.totalDone,
        addedAt: DateTime.now(),
      ));
    }

    _torrentsController.add(torrents);
  }

  TorrentStatus _mapStatus(int state) {
    switch (state) {
      case 0: return TorrentStatus.paused;
      case 1: return TorrentStatus.downloading;
      case 2: return TorrentStatus.completed;
      default: return TorrentStatus.error;
    }
  }

  Future<void> addTorrentFile(String filePath) async {
    if (_session == null) return;

    final handle = _session!.addTorrentFile(
      torrentFilePath: filePath,
      savePath: 'C:\\Users\\${_getUsername()}\\Downloads',
    );

    _torrents[handle.id] = handle;
    _updateTorrents();
  }

  Future<void> addMagnet(String magnetLink) async {
    if (_session == null) return;

    final handle = _session!.addMagnet(
      magnetUri: magnetLink,
      savePath: 'C:\\Users\\${_getUsername()}\\Downloads',
    );

    _torrents[handle.id] = handle;
    _updateTorrents();
  }

  void pauseTorrent(String id) {
    final handle = _torrents[id];
    if (handle != null) {
      handle.pause();
      _updateTorrents();
    }
  }

  void resumeTorrent(String id) {
    final handle = _torrents[id];
    if (handle != null) {
      handle.resume();
      _updateTorrents();
    }
  }

  void removeTorrent(String id) {
    final handle = _torrents[id];
    if (handle != null) {
      handle.remove();
      _torrents.remove(id);
      _updateTorrents();
    }
  }

  String _getUsername() {
    return 'ruhid';
  }

  void dispose() {
    _session?.close();
    _torrentsController.close();
  }
}