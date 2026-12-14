import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:webview_windows/webview_windows.dart';
import '../models/torrent_model.dart';

class HttpDownloadService {
  static final HttpDownloadService _instance = HttpDownloadService._internal();
  factory HttpDownloadService() => _instance;
  HttpDownloadService._internal();

  final List<TorrentModel> _downloads = [];
  final Map<String, HttpClient> _clients = {}; // aktiv sessiyalar
  final Map<String, Future<void>> _tasks = {};
  final Map<String, int> _partCounts = {};
  final Map<String, String> _browserIds = {}; // WebView2 fayl yolu -> id
  final _controller = StreamController<List<TorrentModel>>.broadcast();
  int _lastId = 0;

  Stream<List<TorrentModel>> get downloadsStream => _controller.stream;

  String get _downloadPath {
    final home = Platform.environment['USERPROFILE'];
    return Hive.box('settings_box')
        .get('download_path', defaultValue: '$home\\Downloads\\SimsekTorrent') as String;
  }

  int get _maxParts =>
      (Hive.box('settings_box').get('http_max_parts', defaultValue: 8) as int).clamp(1, 16);

  String _newId() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastId = now > _lastId ? now : _lastId + 1;
    return '$_lastId';
  }

  // Qadağan simvolları təmizləyir və mövcud faylın üstünə yazmır
  String _freePath(String folder, String rawName) {
    var name = rawName.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
    if (name.isEmpty) name = 'fayl';
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';

    var path = '$folder\\$name';
    for (var i = 1;
    File(path).existsSync() || _downloads.any((d) => d.savePath == path);
    i++) {
      path = '$folder\\$base ($i)$ext';
    }
    return path;
  }

  TorrentModel _model(String id, String url, String path, {DateTime? addedAt, int size = 0,
    TorrentStatus status = TorrentStatus.downloading}) {
    final done = status == TorrentStatus.completed;
    return TorrentModel(
      id: id,
      name: path.split('\\').last,
      magnetLink: url,
      status: status,
      progress: done ? 1.0 : 0.0,
      downloadSpeed: 0,
      totalSize: size,
      downloadedSize: done ? size : 0,
      addedAt: addedAt ?? DateTime.now(),
      type: DownloadType.http,
      savePath: path,
    );
  }

  Future<void> addUrl(String url, {String? customFileName, String? customFolder}) async {
    final folder = customFolder ?? _downloadPath;
    Directory(folder).createSync(recursive: true);
    final name = customFileName ?? Uri.parse(url).pathSegments.lastOrNull ?? '';
    final download = _model(_newId(), url, _freePath(folder, name));
    _downloads.add(download);
    _notify();
    _start(download.id);
  }

  void _start(String id) {
    final previous = _tasks[id];
    final client = HttpClient()..autoUncompress = false;
    _clients[id] = client;
    _tasks[id] = () async {
      await previous; // köhnə sessiya faylları bağlasın
      await _run(id, client);
    }();
  }

  Future<HttpClientResponse> _get(HttpClient client, String url, [String? range]) async {
    final request = await client.getUrl(Uri.parse(url));
    if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
    return request.close();
  }

  Directory _tempDir(TorrentModel d) => Directory('${d.savePath}.parts_${d.id}');

  Future<void> _run(String id, HttpClient client) async {
    bool active() => _clients[id] == client;
    Timer? timer;
    try {
      if (!active()) return;
      final d = _downloads.firstWhere((x) => x.id == id);

      // Ölçü və Range dəstəyini yoxla (gövdəni endirmədən)
      var total = 0;
      var ranged = false;
      final probe = HttpClient()..autoUncompress = false;
      try {
        final r = await _get(probe, d.magnetLink, 'bytes=0-0');
        if (r.statusCode == 206) {
          final header = r.headers.value(HttpHeaders.contentRangeHeader);
          total = int.tryParse(header?.split('/').last ?? '') ?? 0;
          ranged = total > 0;
        } else if (r.statusCode == 200) {
          total = r.contentLength > 0 ? r.contentLength : 0;
        } else {
          throw HttpException('Server cavabı: ${r.statusCode}');
        }
      } finally {
        probe.close(force: true);
      }
      if (!active()) return;

      final temp = _tempDir(d)..createSync(recursive: true);
      final parts = _partCounts.putIfAbsent(
          id, () => ranged && total > 1048576 ? _maxParts : 1);
      final files = List.generate(parts, (i) => File('${temp.path}\\part_$i'));
      var done = 0;
      _update(id, totalSize: total);
      timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (active()) {
          _update(id,
              downloadedSize: done,
              progress: total > 0 ? (done / total).clamp(0.0, 1.0) : 0.0);
        }
      });

      Future<void> fetch(int i) async {
        final start = i * (total ~/ parts);
        final end = i == parts - 1 ? total - 1 : start + total ~/ parts - 1;
        final have = ranged && files[i].existsSync() ? files[i].lengthSync() : 0;
        done += have;
        if (ranged && have >= end - start + 1) return;

        final r = await _get(
            client, d.magnetLink, ranged ? 'bytes=${start + have}-$end' : null);
        if (r.statusCode != (ranged ? 206 : 200)) {
          throw HttpException('Server cavabı: ${r.statusCode}');
        }
        final sink = files[i].openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
        try {
          await for (final chunk in r) {
            if (!active()) return;
            sink.add(chunk);
            done += chunk.length;
          }
        } finally {
          await sink.close();
        }
      }

      await Future.wait(List.generate(parts, fetch), eagerError: false);
      if (!active()) return;
      if (total > 0 && done != total) throw const HttpException('Fayl yarımçıq endi');

      final sink = File(d.savePath).openWrite();
      try {
        for (final file in files) {
          await sink.addStream(file.openRead());
        }
      } finally {
        await sink.close();
      }
      temp.deleteSync(recursive: true);
      _update(id,
          status: TorrentStatus.completed,
          totalSize: done,
          downloadedSize: done,
          progress: 1.0);
    } catch (e) {
      debugPrint('Yükləmə xətası: $e');
      if (active()) _update(id, status: TorrentStatus.error);
    } finally {
      timer?.cancel();
      client.close(force: true);
      if (active()) _clients.remove(id);
    }
  }

  // Brauzerin (WebView2) özünün endirdiyi faylları siyahıda göstərir
  Future<void> trackBrowserDownload(WebviewDownloadEvent event) async {
    final source = event.resultFilePath;
    final size = event.totalBytesToReceive > 0 ? event.totalBytesToReceive : 0;

    if (event.kind == WebviewDownloadEventKind.downloadStarted) {
      final id = _newId();
      _browserIds[source] = id;
      _downloads.add(_model(id, event.url, source, size: size));
      _notify();
      return;
    }

    final id = _browserIds[source];
    if (id == null) return;

    if (event.kind == WebviewDownloadEventKind.downloadProgress) {
      _update(id,
          totalSize: size,
          downloadedSize: event.bytesReceived,
          progress: size > 0 ? (event.bytesReceived / size).clamp(0.0, 1.0) : 0.0);
      return;
    }

    // Tamamlandı: faylı proqramın yükləmə qovluğuna köçür
    _browserIds.remove(source);
    var path = source;
    var length = event.bytesReceived;
    try {
      length = await File(source).length();
      Directory(_downloadPath).createSync(recursive: true);
      final target = _freePath(_downloadPath, source.split('\\').last);
      try {
        await File(source).rename(target);
      } on FileSystemException {
        await File(source).copy(target); // başqa diskə
        await File(source).delete();
      }
      path = target;
    } catch (e) {
      debugPrint('Fayl köçürülmədi: $e');
    }

    final index = _downloads.indexWhere((d) => d.id == id);
    if (index == -1) return;
    _downloads[index] = _model(id, event.url, path,
        addedAt: _downloads[index].addedAt, size: length, status: TorrentStatus.completed);
    _notify();
  }

  void pauseDownload(String id) {
    final client = _clients.remove(id); // brauzer yükləmələrində client yoxdur
    if (client == null) return;
    client.close(force: true);
    _update(id, status: TorrentStatus.paused);
  }

  void resumeDownload(String id) {
    if (!_downloads.any((d) => d.id == id && d.status == TorrentStatus.paused)) return;
    _update(id, status: TorrentStatus.downloading);
    _start(id);
  }

  Future<void> stopDownload(String id) async {
    final index = _downloads.indexWhere((d) => d.id == id);
    if (index == -1) return;
    final d = _downloads.removeAt(index);
    _clients.remove(id)?.close(force: true);
    _browserIds.removeWhere((_, value) => value == id);
    _notify();

    await _tasks.remove(id);
    _partCounts.remove(id);
    try {
      final temp = _tempDir(d);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    } catch (e) {
      debugPrint('Müvəqqəti fayllar silinmədi: $e');
    }
  }

  void _update(String id,
      {int? totalSize, TorrentStatus? status, double? progress, int? downloadedSize}) {
    final index = _downloads.indexWhere((d) => d.id == id);
    if (index == -1) return;
    _downloads[index] = _downloads[index].copyWith(
      totalSize: totalSize,
      status: status,
      progress: progress,
      downloadedSize: downloadedSize,
    );
    _notify();
  }

  void _notify() {
    if (!_controller.isClosed) _controller.add(List.from(_downloads));
  }

  void dispose() {
    for (final client in _clients.values) {
      client.close(force: true);
    }
    _clients.clear();
    _controller.close();
  }
}