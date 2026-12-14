import 'dart:async';
import 'dart:io';
import 'package:dtorrent_task/dtorrent_task.dart';
import '../models/torrent_model.dart';

class TorrentService {
  static final TorrentService _instance = TorrentService._internal();
  factory TorrentService() => _instance;
  TorrentService._internal();

  final List<TorrentModel> _torrents = [];
  final Map<String, Task> _tasks = {};
  final StreamController<List<TorrentModel>> _torrentsController =
  StreamController<List<TorrentModel>>.broadcast();

  Stream<List<TorrentModel>> get torrentsStream => _torrentsController.stream;

  Future<void> init() async {
    _torrentsController.add(List.from(_torrents));
  }

  Future<void> addTorrentFile(String filePath) async {
    try {
      final file = File(filePath);
      final torrentData = await file.readAsBytes();

      final task = Task.fromTorrentData(torrentData);
      await task.start();

      final torrent = TorrentModel(
        id: task.id.toString(),
        name: task.name ?? 'Naməlum',
        magnetLink: '',
        status: TorrentStatus.downloading,
        progress: 0.0,
        downloadSpeed: 0,
        totalSize: task.totalSize ?? 0,
        downloadedSize: 0,
        addedAt: DateTime.now(),
      );

      _torrents.add(torrent);
      _tasks[task.id.toString()] = task;
      _torrentsController.add(List.from(_torrents));

      _listenToTask(task);
    } catch (e) {
      print('Xəta: $e');
    }
  }

  Future<void> addMagnet(String magnetLink) async {
    try {
      final task = Task.fromMagnetLink(magnetLink);
      await task.start();

      final torrent = TorrentModel(
        id: task.id.toString(),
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
      _tasks[task.id.toString()] = task;
      _torrentsController.add(List.from(_torrents));

      _listenToTask(task);
    } catch (e) {
      print('Xəta: $e');
    }
  }

  void _listenToTask(Task task) {
    task.progressStream.listen((progress) {
      final index = _torrents.indexWhere((t) => t.id == task.id.toString());
      if (index != -1) {
        _torrents[index] = _torrents[index].copyWith(
          progress: progress,
          downloadedSize: ((task.totalSize ?? 0) * progress).toInt(),
          downloadSpeed: task.speed ?? 0,
          name: task.name ?? _torrents[index].name,
          totalSize: task.totalSize ?? _torrents[index].totalSize,
          status: progress >= 1.0 ? TorrentStatus.completed : TorrentStatus.downloading,
        );
        _torrentsController.add(List.from(_torrents));
      }
    });
  }

  void pauseTorrent(String id) {
    final task = _tasks[id];
    if (task != null) {
      task.pause();
      final index = _torrents.indexWhere((t) => t.id == id);
      if (index != -1) {
        _torrents[index] = _torrents[index].copyWith(status: TorrentStatus.paused);
        _torrentsController.add(List.from(_torrents));
      }
    }
  }

  void resumeTorrent(String id) {
    final task = _tasks[id];
    if (task != null) {
      task.resume();
      final index = _torrents.indexWhere((t) => t.id == id);
      if (index != -1) {
        _torrents[index] = _torrents[index].copyWith(status: TorrentStatus.downloading);
        _torrentsController.add(List.from(_torrents));
      }
    }
  }

  void removeTorrent(String id) {
    final task = _tasks[id];
    if (task != null) {
      task.stop();
      _tasks.remove(id);
    }
    _torrents.removeWhere((t) => t.id == id);
    _torrentsController.add(List.from(_torrents));
  }

  void dispose() {
    for (final task in _tasks.values) {
      task.stop();
    }
    _torrentsController.close();
  }
}