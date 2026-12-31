import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/app_providers.dart';
import 'state/clip_controller.dart';
import 'state/downloader_controller.dart';
import 'state/library_controller.dart';
import 'state/router_controller.dart';
import 'state/settings_controller.dart';
import 'ui/screens/ai_clip_screen.dart';
import 'ui/screens/download_screen.dart';
import 'ui/screens/library_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_themes.dart';

class BagamberClipStudioApp extends ConsumerStatefulWidget {
  const BagamberClipStudioApp({super.key});

  @override
  ConsumerState<BagamberClipStudioApp> createState() => _BagamberClipStudioAppState();
}

class _BagamberClipStudioAppState extends ConsumerState<BagamberClipStudioApp> {
  StreamSubscription<dynamic>? _eventSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    if (Platform.isAndroid || Platform.isWindows) {
      unawaited(ref.read(settingsControllerProvider.notifier).checkForUpdates(silent: true));
    }
    if (!Platform.isAndroid) return;
    final runtime = ref.read(engineRuntimeProvider);
    unawaited(ref.read(settingsControllerProvider.notifier).checkEngineHealth());
    final shared = await runtime.consumeSharedText();
    if (shared != null && shared.trim().isNotEmpty && mounted) {
      ref.read(routerControllerProvider.notifier).openAiClipWithUrl(shared.trim());
    }
    _eventSub = runtime.nativeEvents.listen((dynamic ev) {
      if (ev is! Map || !mounted) return;
      final type = ev['type'];
      if (type == 'sharedText' && ev['text'] is String) {
        ref.read(routerControllerProvider.notifier).openAiClipWithUrl((ev['text'] as String).trim());
      } else if (type == 'stopAll') {
        unawaited(ref.read(downloaderControllerProvider.notifier).cancelAll());
        unawaited(ref.read(clipControllerProvider.notifier).cancelActiveRender());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_eventSub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final router = ref.watch(routerControllerProvider);
    final dlActive = ref.watch(downloaderControllerProvider.select((s) => s.activeCount));
    final clipBusy = ref.watch(clipControllerProvider.select((s) => s.isBusy));
    final availableUpdate = settings.availableUpdate;
    final showUpdateBanner = availableUpdate != null && !settings.updateBannerDismissed;

    const screens = <Widget>[
      DownloadScreen(),
      AiClipScreen(),
      LibraryScreen(),
      SettingsScreen(),
    ];

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            ref.read(routerControllerProvider.notifier).selectTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            ref.read(routerControllerProvider.notifier).selectTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            ref.read(routerControllerProvider.notifier).selectTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            ref.read(routerControllerProvider.notifier).selectTab(3),
        const SingleActivator(LogicalKeyboardKey.f5): () =>
            unawaited(ref.read(libraryControllerProvider.notifier).scanLibrary()),
      },
      child: Focus(
        autofocus: true,
        child: MaterialApp(
          title: 'Bagamber ClipStudio',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.byId(settings.themeId),
          home: AppShell(
            selectedIndex: router.tabIndex,
            onSelectTab: (idx) {
              ref.read(routerControllerProvider.notifier).selectTab(idx);
              if (idx == 2) {
                unawaited(ref.read(libraryControllerProvider.notifier).scanLibrary());
              }
            },
            themeId: settings.themeId,
            onSelectTheme: ref.read(settingsControllerProvider.notifier).setTheme,
            activeJobsCount: dlActive + (clipBusy ? 1 : 0),
            engineReady: settings.engineStatus?.ready,
            topBanner: showUpdateBanner
                ? _UpdateBanner(
                    version: availableUpdate.version,
                    onDownload: () => unawaited(
                      ref.read(settingsControllerProvider.notifier).openAvailableUpdate(),
                    ),
                    onDismiss: ref.read(settingsControllerProvider.notifier).dismissUpdateBanner,
                  )
                : null,
            body: IndexedStack(index: router.tabIndex, children: screens),
          ),
        ),
      ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({
    required this.version,
    required this.onDownload,
    required this.onDismiss,
  });

  final String version;
  final VoidCallback onDownload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: <Widget>[
            Icon(Icons.system_update_rounded, size: 18, color: scheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Update v$version available',
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: onDownload,
              child: const Text('Download'),
            ),
            IconButton(
              tooltip: 'Dismiss update banner',
              icon: Icon(Icons.close, size: 18, color: scheme.onPrimaryContainer),
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}
