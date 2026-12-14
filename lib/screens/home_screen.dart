Expanded(
child: IndexedStack(
index: _selectedIndex,
children: [
_buildDownloadsView(),
_browserScreen,
const SettingsScreen(),
],
),
),