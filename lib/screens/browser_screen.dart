import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../services/http_download_service.dart';
import '../theme/app_theme.dart';
import '../widgets/download_dialog.dart';

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final _web = WebviewController();
  final _urlController = TextEditingController();
  final List<StreamSubscription> _subs = [];
  final _startController = TextEditingController();
  bool _isLoading = false;
  bool _showStart = true;

  static const _extensions = [
    '.mp4', '.mkv', '.avi', '.mov', '.wmv', '.mp3', '.wav', '.flac', '.aac',
    '.zip', '.rar', '.7z', '.tar', '.gz', '.exe', '.msi', '.dmg',
    '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx',
    '.iso', '.img', '.apk',
  ];

  static const _engines = {
    'google': 'https://www.google.com/search?q=',
    'bing': 'https://www.bing.com/search?q=',
    'duckduckgo': 'https://duckduckgo.com/?q=',
    'yandex': 'https://yandex.com/search/?text=',
    'baidu': 'https://www.baidu.com/s?wd=',
  };

  static const _homeUrl = 'about:blank';

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  String? _initError;

  Future<void> _initWebView() async {
    try {
      await _web.initialize();
      if (!mounted) return;
      await _web.setBackgroundColor(Colors.white);
      final block = Hive.box('settings_box').get('block_popups', defaultValue: true) as bool;
      // sameWindow: yeni pəncərə istəyən linklər elə burada açılır
      try {
        await _web.setPopupWindowPolicy(
            block ? WebviewPopupWindowPolicy.sameWindow : WebviewPopupWindowPolicy.allow);
      } catch (e) {
        debugPrint('setPopupWindowPolicy xətası: $e');
      }

      _subs.addAll([
        _web.url.listen((url) {
          if (!mounted) return;
          setState(() => _showStart = url == _homeUrl);
          _urlController.text = _showStart ? '' : url;
          if (!_showStart) _startController.clear();
        }),
        _web.loadingState.listen((state) {
          if (mounted) setState(() => _isLoading = state == LoadingState.loading);
        }),
        _web.onDownloadEvent.listen(_onDownload),
      ]);

      await _web.loadUrl(_homeUrl);
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('WebView xətası: $e');
      _initError = '$e';
      _message('Brauzer açılmadı: $e');
    }
  }

  void _onDownload(WebviewDownloadEvent event) {
    final started = event.kind == WebviewDownloadEventKind.downloadStarted;
    final name = event.resultFilePath.split('\\').last;

    // http(s): plugin WebView2 yükləməsini ləğv edir, biz istifadəçidən soruşuruq
    if (event.url.startsWith('http')) {
      if (started && mounted) {
        showDialog(
          context: context,
          builder: (_) => DownloadDialog(
            url: event.url,
            fileName: name,
            totalBytes: event.totalBytesToReceive > 0 ? event.totalBytesToReceive : 0,
          ),
        );
      }
      return;
    }

    // blob:/data: ünvanlarını yalnız brauzer özü endirə bilir
    HttpDownloadService().trackBrowserDownload(event);
    if (started) _message('Yükləmə başladı: $name');
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _submit(String input) {
    input = input.trim();
    if (input.isEmpty) return;

    final hasScheme = input.startsWith('http://') || input.startsWith('https://');
    final String url;
    if (hasScheme) {
      url = input;
    } else if (!input.contains(' ') && input.contains('.')) {
      url = 'https://$input';
    } else {
      final key = Hive.box('settings_box')
          .get('search_engine', defaultValue: 'google') as String;
      final engine = _engines[key] ?? _engines['google']!;
      url = '$engine${Uri.encodeQueryComponent(input)}';
    }
    _open(url);
  }

  Future<void> _open(String url) async {
    if (!_web.value.isInitialized) {
      _message('Brauzer hazır deyil: ${_initError ?? 'bir az gözləyin'}');
      return;
    }
    setState(() => _showStart = false);
    _urlController.text = url;
    try {
      await _web.loadUrl(url);
    } catch (e) {
      debugPrint('loadUrl xətası: $e');
      _message('Səhifə açılmadı: $e');
    }
  }

  Future<void> _goHome() async {
    setState(() => _showStart = true);
    _urlController.clear();
    _startController.clear();
    if (!_web.value.isInitialized) return;
    try {
      await _web.loadUrl(_homeUrl); // açıq səhifədəki video/səs dayansın
    } catch (e) {
      debugPrint('Ana səhifə xətası: $e');
    }
  }

  Future<void> _scanPageForFiles() async {
    if (!_web.value.isInitialized || _isLoading) return;

    final script = '''
      (function() {
        const extensions = ${jsonEncode(_extensions)};
        const found = new Map();
        document.querySelectorAll('a[href]').forEach(a => {
          if (!a.href.startsWith('http')) return;
          const path = new URL(a.href).pathname.toLowerCase();
          if (a.hasAttribute('download') || extensions.some(e => path.endsWith(e))) {
            const name = a.getAttribute('download')
                || decodeURI(path.split('/').pop());
            found.set(a.href, {url: a.href, name: name});
          }
        });
        return Array.from(found.values());
      })();
    ''';

    try {
      final result = await _web.executeScript(script);
      if (!mounted || result is! List) return;
      if (result.isEmpty) {
        _message('Bu səhifədə endiriləcək fayl tapılmadı');
        return;
      }
      _showFiles(result.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      debugPrint('JavaScript xətası: $e');
    }
  }

  void _showFiles(List<Map<String, dynamic>> files) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tapılan Fayllar'),
        content: SizedBox(
          width: 560,
          height: 400,
          child: ListView.builder(
            itemCount: files.length,
            itemBuilder: (_, i) {
              final url = files[i]['url'] as String;
              final name = files[i]['name'] as String;
              return ListTile(
                leading: const Icon(Icons.insert_drive_file, color: AppColors.accentGold),
                title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(
                    context: context,
                    builder: (_) =>
                        DownloadDialog(url: url, fileName: name, totalBytes: 0),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Bağla')),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _web.dispose();
    _urlController.dispose();
    _startController.dispose();
    super.dispose();
  }

  Widget _button(IconData icon, String tooltip, VoidCallback onPressed,
      [Color? color]) {
    return IconButton(
      icon: Icon(icon, size: 20),
      color: color ?? AppColors.textSecondary,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: EdgeInsets.zero,
    );
  }

  Widget _startPage(OutlineInputBorder Function(Color) border) {
    return ColoredBox(
      color: AppColors.bgSurface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/logo/search_logo.png', width: 220),
                const SizedBox(height: 32),
                TextField(
                  controller: _startController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _submit,
                  decoration: InputDecoration(
                    hintText: 'Axtarın və ya URL daxil edin...',
                    hintStyle: TextStyle(color: AppColors.textSecondary),
                    prefixIcon: const Icon(Icons.search, color: AppColors.accentGold),
                    filled: true,
                    fillColor: AppColors.bgCard,
                    enabledBorder: border(AppColors.hairlineBorder),
                    focusedBorder: border(AppColors.accentGold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c));

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: AppColors.bgSurface,
          child: Row(
            children: [
              _button(Icons.arrow_back, 'Geri', () => _web.goBack()),
              _button(Icons.arrow_forward, 'İrəli', () => _web.goForward()),
              _button(Icons.refresh, 'Yenilə', () => _web.reload()),
              _button(Icons.home, 'Ana Səhifə', _goHome),
              _button(Icons.find_in_page, 'Faylları Tap', _scanPageForFiles,
                  AppColors.accentGold),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _urlController,
                  onSubmitted: _submit,
                  decoration: InputDecoration(
                    hintText: 'URL daxil edin və ya axtarın...',
                    hintStyle: TextStyle(color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.bgCard,
                    enabledBorder: border(AppColors.hairlineBorder),
                    focusedBorder: border(AppColors.accentGold),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_isLoading)
          const LinearProgressIndicator(minHeight: 2, color: AppColors.accentGold),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: Webview(_web)),
              if (_showStart) Positioned.fill(child: _startPage(border)),
            ],
          ),
        ),
      ],
    );
  }
}