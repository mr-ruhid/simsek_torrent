@override
Widget build(BuildContext context) {
  return Scaffold(
    appBar: PreferredSize(
      preferredSize: const Size.fromHeight(40),
      child: GestureDetector(
        onPanStart: (_) => windowManager.startDragging(),
        child: const CustomTitleBar(),
      ),
    ),
    body: DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      onDragDone: (details) {
        setState(() => _isDragging = false);
        _handleDroppedFile(details.files.first.path);
      },
      child: Row(
        children: [
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            labelType: NavigationRailLabelType.none,
            destinations: _destinations
                .map((d) => NavigationRailDestination(
              icon: Tooltip(
                message: d.label.tr(),
                child: Icon(d.icon),
              ),
              label: Text(d.label.tr()),
            ))
                .toList(),
          ),
          const VerticalDivider(thickness: 1, width: 1),
          Expanded(
            child: Stack(
              children: [
                // Offstage ilə tab dəyişdikdə widget sıfırlanmır
                Offstage(
                  offstage: _selectedIndex != 0,
                  child: _buildDownloadsView(),
                ),
                Offstage(
                  offstage: _selectedIndex != 1,
                  child: _browserScreen,
                ),
                Offstage(
                  offstage: _selectedIndex != 2,
                  child: const SettingsScreen(),
                ),
                if (_isDragging && _selectedIndex == 0) _buildDragOverlay(),
              ],
            ),
          ),
        ],
      ),
    ),
    floatingActionButton: _selectedIndex == 0
        ? FloatingActionButton(
      onPressed: () => _openAddDialog(context),
      backgroundColor: AppColors.accentGold,
      foregroundColor: Colors.black,
      child: const Icon(Icons.add),
    )
        : null,
  );
}

// BrowserScreen-i bir dəfə yaradıb saxlayırıq
late final BrowserScreen _browserScreen = const BrowserScreen();