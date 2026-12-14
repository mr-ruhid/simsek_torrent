import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:file_picker/file_picker.dart';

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

  @override
  void initState() {
    super.initState();
    final homeDir = 'C:\\Users\\${_getUsername()}';
    _downloadPath = _settingsBox.get('download_path', defaultValue: '$homeDir\\Downloads\\SimsekTorrent') as String;
    _downloadPathController.text = _downloadPath;
  }

  String _getUsername() {
    return 'ruhid';
  }

  @override
  void dispose() {
    _downloadPathController.dispose();
    super.dispose();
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
          _buildSection(
            context: context,
            title: 'download_path'.tr(),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _downloadPathController,
                    decoration: const InputDecoration(
                      hintText: 'C:\\Users\\...\\Downloads',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: _selectFolder,
                  child: const Text('Seç'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required BuildContext context, required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ],
    );
  }

  Future<void> _selectFolder() async {
    final selectedDirectory = await FilePicker.platform.getDirectoryPath();
    if (selectedDirectory != null) {
      setState(() {
        _downloadPath = selectedDirectory;
        _downloadPathController.text = selectedDirectory;
      });
      await _settingsBox.put('download_path', selectedDirectory);
    }
  }
}