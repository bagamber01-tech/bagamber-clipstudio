import 'package:flutter/material.dart';

import '../theme/app_themes.dart';

/// Responsive navigation shell (<768px BottomNav, >=768px NavigationRail) with active badge.
class AppShell extends StatelessWidget {
  const AppShell({
    required this.selectedIndex,
    required this.onSelectTab,
    required this.themeId,
    required this.onSelectTheme,
    required this.body,
    this.activeJobsCount = 0,
    this.topBanner,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final AppThemeId themeId;
  final ValueChanged<AppThemeId> onSelectTheme;
  final Widget body;
  final int activeJobsCount;
  final Widget? topBanner;

  static const List<NavigationDestination> _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.download_outlined),
      selectedIcon: Icon(Icons.download_rounded),
      label: 'Download',
    ),
    NavigationDestination(
      icon: Icon(Icons.auto_awesome_outlined),
      selectedIcon: Icon(Icons.auto_awesome_rounded),
      label: 'AI Clip',
    ),
    NavigationDestination(
      icon: Icon(Icons.video_library_outlined),
      selectedIcon: Icon(Icons.video_library_rounded),
      label: 'Library',
    ),
    NavigationDestination(
      icon: Icon(Icons.settings_outlined),
      selectedIcon: Icon(Icons.settings_rounded),
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 768;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bagamber ClipStudio'),
        actions: <Widget>[
          if (activeJobsCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: ActionChip(
                avatar: const Icon(Icons.sync, size: 16),
                label: Text('$activeJobsCount active'),
                onPressed: () => onSelectTab(0),
              ),
            ),
          PopupMenuButton<AppThemeId>(
            tooltip: 'Theme',
            icon: const Icon(Icons.palette_outlined),
            initialValue: themeId,
            onSelected: onSelectTheme,
            itemBuilder: (_) => AppThemeId.values
                .map((t) => PopupMenuItem<AppThemeId>(value: t, child: Text(t.label)))
                .toList(),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (topBanner != null) topBanner!,
          Expanded(
            child: isWide
                ? Row(
                    children: <Widget>[
                      NavigationRail(
                        selectedIndex: selectedIndex,
                        onDestinationSelected: onSelectTab,
                        labelType: NavigationRailLabelType.all,
                        destinations: _destinations
                            .map(
                              (d) => NavigationRailDestination(
                                icon: d.icon,
                                selectedIcon: d.selectedIcon,
                                label: Text(d.label),
                              ),
                            )
                            .toList(),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: body),
                    ],
                  )
                : body,
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelectTab,
              destinations: _destinations,
            ),
    );
  }
}
