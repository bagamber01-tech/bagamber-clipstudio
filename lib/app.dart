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
            body: IndexedStack(index: router.tabIndex, children: screens),
          ),
        ),
      ),
    );
  }
}
