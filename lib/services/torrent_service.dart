import 'dart:async';
import 'dart:io';
import 'package:libtorrent_dart/libtorrent_dart.dart';
import '../models/torrent_model.dart';

class TorrentService {
  static final TorrentService _instance = TorrentService._internal();
  factory TorrentService() => _instance;
  TorrentService._internal();

  Session? _session;
  final Map<String, TorrentHandle> _handles = {};
  final List<TorrentModel> _torrents = [];
  final StreamController<List<TorrentModel>> _torrentsController =
  StreamController<List<TorrentModel>>.broadcast();
  Timer? _pollTimer;

  Stream<List<TorrentModel>> get torrentsStream => _torrentsController.stream;

  Future<void> init() async {
    _session = createSession();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateTorrents());
    _torrentsController.add(List.from(_torrents));
  }

  Future<void> addTorrentFile(String filePath) async {
    if (_session == null) return;

    final savePath = '${Platform.environment['USERPROFILE']}\\Downloads\\SimsekTorrent';
    Directory(savePath).createSync(recursive: true);

    final handle = _session!.addTorrentFile(
      torrentFilePath: filePath,
      savePath: savePath,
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

    final savePath = '${Platform.environment['USERPROFILE']}\\Downloads\\SimsekTorrent';
    Directory(savePath).createSync(recursive: true);

    final handle = _session!.addMagnet(
      magnetUri: magnetLink,
      savePath: savePath,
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
        _torrents[i] = _torrents[i].copyWith(
          progress: status.progress,
          downloadSpeed: status.downloadRate,
          totalSize: status.total,
          downloadedSize: status.totalDone,
          status: _mapStatus(status.state),
          name: _torrents[i].name == 'Yüklənir...' && status.name != null
              ? status.name!
              : _torrents[i].name,
        );
      }
    }
    _torrentsController.add(List.from(_torrents));
  }

  TorrentStatus _mapStatus(int state) {
    switch (state) {
      case 0: return TorrentStatus.paused;
      case 1: return TorrentStatus.downloading;
      case 2: return TorrentStatus.completed;
      default: return TorrentStatus.error;
    }
  }

  void pauseTorrent(String id) {
    _handles[id]?.pause();
    _updateTorrents();
  }

  void resumeTorrent(String id) {
    _handles[id]?.resume();
    _updateTorrents();
  }

  void removeTorrent(String id) {
    _handles[id]?.remove();
    _handles.remove(id);
    _torrents.removeWhere((t) => t.id == id);
    _updateTorrents();
  }

  void dispose() {
    _pollTimer?.cancel();
    for (final handle in _handles.values) {
      handle.remove();
    }
    _session?.close();
    _torrentsController.close();
  }
}