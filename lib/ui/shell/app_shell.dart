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
    this.engineReady,
    this.topBanner,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final AppThemeId themeId;
  final ValueChanged<AppThemeId> onSelectTheme;
  final Widget body;
  final int activeJobsCount;
  final bool? engineReady;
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 768;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[scheme.primary, scheme.secondary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'BC',
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'Bagamber ClipStudio',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'Bulk Downloader • AI Clipper',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (activeJobsCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: ActionChip(
                avatar: Icon(Icons.sync, size: 15, color: scheme.primary),
                label: Text('$activeJobsCount active'),
                visualDensity: VisualDensity.compact,
                onPressed: () => onSelectTab(0),
              ),
            )
          else if (engineReady != null)
            _EnginePill(ready: engineReady!),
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
          ?topBanner,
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
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outline.withValues(alpha: 0.8))),
              ),
              child: NavigationBar(
                selectedIndex: selectedIndex,
                onDestinationSelected: onSelectTab,
                destinations: _destinations,
              ),
            ),
    );
  }
}

class _EnginePill extends StatelessWidget {
  const _EnginePill({required this.ready});

  final bool ready;

  @override
  Widget build(BuildContext context) {
    final accent = ready ? const Color(0xFF10B981) : Colors.amber;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            ready ? 'Ready' : 'Checking',
            style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
