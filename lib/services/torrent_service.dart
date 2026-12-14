import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/torrent_model.dart';

class TorrentService {
  static final TorrentService _instance = TorrentService._internal();
  factory TorrentService() => _instance;
  TorrentService._internal();

  final List<TorrentModel> _torrents = [];
  final StreamController<List<TorrentModel>> _torrentsController =
  StreamController<List<TorrentModel>>.broadcast();

  Stream<List<TorrentModel>> get torrentsStream => _torrentsController.stream;

  // Simulyasiya üçün Timer
  Timer? _simulationTimer;

  Future<void> init() async {
    // İlk yükləməni göndər
    _torrentsController.add(List.from(_torrents));
  }

  Future<void> addTorrentFile(String filePath) async {
    // Fayl adını çıxar
    final fileName = filePath.split(Platform.pathSeparator).last;

    final newTorrent = TorrentModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: fileName,
      magnetLink: '',
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 1024 * 1024 * 500, // 500 MB simulyasiya
      downloadedSize: 0,
      addedAt: DateTime.now(),
    );

    _torrents.add(newTorrent);
    _torrentsController.add(List.from(_torrents));

    // Yükləməni simulyasiya et
    _startSimulation(newTorrent.id);
  }

  Future<void> addMagnet(String magnetLink) async {
    final newTorrent = TorrentModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: 'Magnet Link - ${magnetLink.substring(0, 20)}...',
      magnetLink: magnetLink,
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 1024 * 1024 * 1024, // 1 GB simulyasiya
      downloadedSize: 0,
      addedAt: DateTime.now(),
    );

    _torrents.add(newTorrent);
    _torrentsController.add(List.from(_torrents));
    _startSimulation(newTorrent.id);
  }

  void pauseTorrent(String id) {
    final index = _torrents.indexWhere((t) => t.id == id);
    if (index != -1) {
      _torrents[index] = _torrents[index].copyWith(status: TorrentStatus.paused);
      _torrentsController.add(List.from(_torrents));
    }
  }

  void resumeTorrent(String id) {
    final index = _torrents.indexWhere((t) => t.id == id);
    if (index != -1) {
      _torrents[index] = _torrents[index].copyWith(status: TorrentStatus.downloading);
      _torrentsController.add(List.from(_torrents));
      _startSimulation(id);
    }
  }

  void removeTorrent(String id) {
    _torrents.removeWhere((t) => t.id == id);
    _torrentsController.add(List.from(_torrents));
  }

  void _startSimulation(String id) {
    _simulationTimer?.cancel();
    _simulationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final index = _torrents.indexWhere((t) => t.id == id);
      if (index != -1 && _torrents[index].status == TorrentStatus.downloading) {
        final current = _torrents[index];
        final increment = 1024 * 1024 * 5; // 5 MB/s
        final newDownloaded = current.downloadedSize + increment;
        final newProgress = (newDownloaded / current.totalSize).clamp(0.0, 1.0);

        _torrents[index] = current.copyWith(
          downloadedSize: newDownloaded,
          progress: newProgress,
          downloadSpeed: increment,
          status: newProgress >= 1.0 ? TorrentStatus.completed : TorrentStatus.downloading,
        );
        _torrentsController.add(List.from(_torrents));
      }
    });
  }

  void dispose() {
    _simulationTimer?.cancel();
    _torrentsController.close();
  }
}