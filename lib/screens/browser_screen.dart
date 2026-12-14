import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_theme.dart';

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final _webviewController = WebviewController();
  final _urlController = TextEditingController();
  bool _isLoading = false;
  String _currentUrl = '';
  String _searchEngine = 'google';

  @override
  void initState() {
    super.initState();
    _searchEngine = Hive.box('settings_box').get('search_engine', defaultValue: 'google') as String;
    _initWebView();
  }

  Future<void> _initWebView() async {
    try {
      await _webviewController.initialize();
      await _webviewController.setBackgroundColor(Colors.transparent);

      await _webviewController.loadUrl('https://www.google.com');

      _webviewController.url.listen((url) {
        if (mounted) {
          setState(() {
            _currentUrl = url;
            _urlController.text = url;
          });
        }
      });

      _webviewController.loadingState.listen((state) {
        if (mounted) {
          setState(() {
            _isLoading = state == WebviewLoadingState.loading;
          });
        }
      });
    } catch (e) {
      print('WebView xətası: $e');
    }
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

    // Sadə URL yoxlaması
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
        default: // google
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
          child: Stack(
            children: [
              Webview(_webviewController),
              if (_isLoading)
                Positioned.fill(
                  child: Container(
                    color: AppColors.bgCanvas.withValues(alpha: 0.5),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.accentGold),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}