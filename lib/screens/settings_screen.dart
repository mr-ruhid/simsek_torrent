import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settingsBox = Hive.box('settings_box');

  late String _downloadPath;
  final _downloadPathController = TextEditingController();

  late String _language;
  late int _maxConnections;
  late bool _sequentialDownload;
  late int _uploadLimit;
  late int _downloadLimit;
  late bool _enableHttp;
  late int _httpMaxParts;

  // Brauzer ayarları
  late String _searchEngine;
  late String _homepage;
  late bool _blockPopups;

  @override
  void initState() {
    super.initState();
    final homeDir = 'C:\\Users\\${_getUsername()}';
    _downloadPath = _settingsBox.get('download_path', defaultValue: '$homeDir\\Downloads\\SimsekTorrent') as String;
    _downloadPathController.text = _downloadPath;

    _language = _settingsBox.get('language', defaultValue: 'az') as String;
    _maxConnections = _settingsBox.get('max_connections', defaultValue: 50) as int;
    _sequentialDownload = _settingsBox.get('sequential_download', defaultValue: false) as bool;
    _uploadLimit = _settingsBox.get('upload_limit', defaultValue: 0) as int;
    _downloadLimit = _settingsBox.get('download_limit', defaultValue: 0) as int;
    _enableHttp = _settingsBox.get('enable_http', defaultValue: false) as bool;
    _httpMaxParts = _settingsBox.get('http_max_parts', defaultValue: 8) as int;

    // Brauzer ayarlarını yüklə
    _searchEngine = _settingsBox.get('search_engine', defaultValue: 'google') as String;
    _homepage = _settingsBox.get('homepage', defaultValue: 'google') as String;
    _blockPopups = _settingsBox.get('block_popups', defaultValue: true) as bool;
  }

  String _getUsername() => 'ruhid';

  @override
  void dispose() {
    _downloadPathController.dispose();
    super.dispose();
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    await _settingsBox.put(key, value);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'settings'.tr(),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 32),

          // Dil Bölməsi
          _buildSection(
            context: context,
            icon: Icons.language,
            title: 'Language',
            child: DropdownButtonFormField<String>(
              value: _language,
              decoration: const InputDecoration(hintText: 'Select language'),
              items: const [
                DropdownMenuItem(value: 'az', child: Text('Azərbaycan')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (value) async {
                if (value != null) {
                  await _saveSetting('language', value);
                  context.setLocale(Locale(value));
                }
              },
            ),
          ),
          const SizedBox(height: 24),

          // Brauzer Bölməsi (YENİ)
          _buildSection(
            context: context,
            icon: Icons.public,
            title: 'browser'.tr(),
            child: Column(
              children: [
                _buildDropdown(
                  label: 'search_engine'.tr(),
                  value: _searchEngine,
                  items: const {
                    'google': 'Google',
                    'bing': 'Bing',
                    'duckduckgo': 'DuckDuckGo',
                    'yandex': 'Yandex',
                    'baidu': 'Baidu',
                  },
                  onChanged: (v) => _saveSetting('search_engine', v),
                ),
                const SizedBox(height: 16),
                _buildDropdown(
                  label: 'homepage'.tr(),
                  value: _homepage,
                  items: const {
                    'google': 'Google',
                    'bing': 'Bing',
                    'duckduckgo': 'DuckDuckGo',
                    'yandex': 'Yandex',
                    'baidu': 'Baidu',
                  },
                  onChanged: (v) => _saveSetting('homepage', v),
                ),
                const SizedBox(height: 16),
                _buildToggle(
                  label: 'block_popups'.tr(),
                  value: _blockPopups,
                  onChanged: (v) => _saveSetting('block_popups', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Yükləmə Qovluğu
          _buildSection(
            context: context,
            icon: Icons.folder,
            title: 'download_path'.tr(),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _downloadPathController,
                    decoration: const InputDecoration(hintText: 'C:\\Users\\...\\Downloads'),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(onPressed: _selectFolder, child: const Text('Seç')),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Torrent Bölməsi
          _buildSection(
            context: context,
            icon: Icons.cloud_download,
            title: 'Torrent',
            child: Column(
              children: [
                _buildNumberField(label: 'max_connections'.tr(), value: _maxConnections, suffix: 'connections', onChanged: (v) => _saveSetting('max_connections', v)),
                const SizedBox(height: 16),
                _buildToggle(label: 'sequential_download'.tr(), value: _sequentialDownload, onChanged: (v) => _saveSetting('sequential_download', v)),
                const SizedBox(height: 16),
                _buildNumberField(label: 'upload_limit'.tr(), value: _uploadLimit, suffix: 'KB/s (0 = unlimited)', onChanged: (v) => _saveSetting('upload_limit', v)),
                const SizedBox(height: 16),
                _buildNumberField(label: 'download_limit'.tr(), value: _downloadLimit, suffix: 'KB/s (0 = unlimited)', onChanged: (v) => _saveSetting('download_limit', v)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // HTTP Bölməsi
          _buildSection(
            context: context,
            icon: Icons.http,
            title: 'http_downloads'.tr(),
            child: Column(
              children: [
                _buildToggle(label: 'enable_http'.tr(), value: _enableHttp, onChanged: (v) => _saveSetting('enable_http', v)),
                const SizedBox(height: 16),
                _buildNumberField(label: 'http_max_parts'.tr(), value: _httpMaxParts, suffix: 'parts', onChanged: (v) => _saveSetting('http_max_parts', v)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Köməkçi Widget: Dropdown
  Widget _buildDropdown({
    required BuildContext context,
    required String label,
    required String value,
    required Map<String, String> items,
    required ValueChanged<String> onChanged,
  }) {
    return Row(
      children: [
        Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
        const SizedBox(width: 12),
        SizedBox(
          width: 160,
          child: DropdownButtonFormField<String>(
            value: value,
            decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            items: items.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (v) { if (v != null) onChanged(v); },
          ),
        ),
      ],
    );
  }

  Widget _buildSection({required BuildContext context, required IconData icon, required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.accentGold, size: 20),
            const SizedBox(width: 10),
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: child)),
      ],
    );
  }

  Widget _buildNumberField({required String label, required int value, required String suffix, required ValueChanged<int> onChanged}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
        const SizedBox(width: 12),
        SizedBox(
          width: 140,
          child: TextField(
            keyboardType: TextInputType.number,
            decoration: InputDecoration(suffixText: suffix, suffixStyle: Theme.of(context).textTheme.bodySmall),
            controller: TextEditingController(text: value.toString()),
            onSubmitted: (v) {
              final parsed = int.tryParse(v);
              if (parsed != null) onChanged(parsed);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildToggle({required String label, required bool value, required ValueChanged<bool> onChanged}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Switch(value: value, activeColor: AppColors.accentGold, onChanged: onChanged),
      ],
    );
  }

  Future<void> _selectFolder() async {
    final selectedDirectory = await _pickDirectory();
    if (selectedDirectory != null) {
      setState(() {
        _downloadPath = selectedDirectory;
        _downloadPathController.text = selectedDirectory;
      });
      await _saveSetting('download_path', selectedDirectory);
    }
  }

  Future<String?> _pickDirectory() async {
    return null;
  }
}