import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_theme.dart';
import '../services/http_download_service.dart';

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final _webviewController = WebviewController();
  final _urlController = TextEditingController();
  String _currentUrl = '';

  String _searchEngine = 'google';
  String _homepage = 'google';

  // Fayl yükləmələri üçün uzantılar
  final List<String> _downloadableExtensions = [
    '.mp4', '.mkv', '.avi', '.mov', '.wmv',  // Video
    '.mp3', '.wav', '.flac', '.aac',         // Audio
    '.zip', '.rar', '.7z', '.tar', '.gz',    // Arxiv
    '.exe', '.msi', '.dmg',                  // Proqram
    '.pdf', '.doc', '.docx', '.xls', '.ppt', // Sənəd
    '.iso', '.img',                          // Disk şəkli
    '.apk',                                  // Android proqram
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _initWebView();
  }

  void _loadSettings() {
    final box = Hive.box('settings_box');
    _searchEngine = box.get('search_engine', defaultValue: 'google') as String;
    _homepage = box.get('homepage', defaultValue: 'google') as String;
  }

  String _getHomepageUrl() {
    switch (_homepage) {
      case 'bing': return 'https://www.bing.com';
      case 'duckduckgo': return 'https://duckduckgo.com';
      case 'yandex': return 'https://yandex.com';
      case 'baidu': return 'https://www.baidu.com';
      default: return 'https://www.google.com';
    }
  }

  Future<void> _initWebView() async {
    try {
      await _webviewController.initialize();
      await _webviewController.setBackgroundColor(Colors.transparent);

      await _webviewController.loadUrl(_getHomepageUrl());

      // URL dəyişikliklərini izlə
      _webviewController.url.listen((url) {
        if (mounted) {
          setState(() {
            _currentUrl = url;
            _urlController.text = url;
          });

          // Fayl yükləməsi olub-olmadığını yoxla
          _checkForDownloadableFile(url);
        }
      });
    } catch (e) {
      debugPrint('WebView xətası: $e');
    }
  }

  void _checkForDownloadableFile(String url) {
    final lowerUrl = url.toLowerCase();

    // URL fayl uzantısı ilə bitirsə
    for (final ext in _downloadableExtensions) {
      if (lowerUrl.endsWith(ext) || lowerUrl.contains('$ext?')) {
        _showDownloadDialog(url);
        break;
      }
    }
  }

  void _showDownloadDialog(String url) {
    final fileName = url.split('/').last.split('?').first;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Fayl Yükləməsi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Fayl aşkarlandı:'),
            const SizedBox(height: 8),
            Text(
              fileName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            const Text('Bu faylı yükləmək istəyirsiniz?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              // Brauzeri əvvəlki səhifəyə qaytar
              _webviewController.goBack();
            },
            child: const Text('Xeyr'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              // HttpDownloadService-ə ötür
              HttpDownloadService().addUrl(url);
              // Brauzeri əvvəlki səhifəyə qaytar
              _webviewController.goBack();
            },
            child: const Text('Bəli, Yüklə'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _webviewController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _handleUrlSubmission(String input) {
    input = input.trim();
    if (input.isEmpty) return;

    bool isUrl = input.startsWith('http://') ||
        input.startsWith('https://') ||
        (input.contains('.') && !input.contains(' '));

    String finalUrl;
    if (isUrl) {
      finalUrl = input.startsWith('http') ? input : 'https://$input';
    } else {
      final query = Uri.encodeComponent(input);
      switch (_searchEngine) {
        case 'bing':
          finalUrl = 'https://www.bing.com/search?q=$query';
          break;
        case 'duckduckgo':
          finalUrl = 'https://duckduckgo.com/?q=$query';
          break;
        case 'yandex':
          finalUrl = 'https://yandex.com/search/?text=$query';
          break;
        case 'baidu':
          finalUrl = 'https://www.baidu.com/s?wd=$query';
          break;
        default:
          finalUrl = 'https://www.google.com/search?q=$query';
      }
    }

    _webviewController.loadUrl(finalUrl);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: AppColors.bgSurface,
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.goBack(),
              ),
              IconButton(
                icon: const Icon(Icons.arrow_forward, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.goForward(),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.reload(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    hintText: 'URL daxil edin və ya axtarın...',
                    hintStyle: TextStyle(color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.bgCard,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.hairlineBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.hairlineBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.accentGold),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    isDense: true,
                  ),
                  onSubmitted: _handleUrlSubmission,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Webview(_webviewController),
        ),
      ],
    );
  }
}