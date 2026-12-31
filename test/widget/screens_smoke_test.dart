import 'package:bagamber_clipstudio/app.dart';
import 'package:bagamber_clipstudio/core/security/secret_store.dart';
import 'package:bagamber_clipstudio/core/storage/library_scanner.dart';
import 'package:bagamber_clipstudio/core/updater/update_checker.dart';
import 'package:bagamber_clipstudio/core/updater/update_models.dart';
import 'package:bagamber_clipstudio/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyLibraryScanner extends LibraryScanner {
  @override
  Future<List<LibraryMediaItem>> scanAll() async => const <LibraryMediaItem>[];
}

class _FakeUpdateChecker extends UpdateChecker {
  @override
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required String configuredManifestUrl,
    String? preferredAssetHint,
  }) async {
    if (configuredManifestUrl.trim().isEmpty) {
      return const UpdateCheckResult(
        status: UpdateStatus.disabled,
        message: 'Auto-update endpoint not configured.',
      );
    }
    return const UpdateCheckResult(
      status: UpdateStatus.updateAvailable,
      message: 'Update v9.9.9 is available.',
      manifest: ReleaseManifest(
        version: '9.9.9',
        downloadUrl: 'https://github.com/example/repo/releases/tag/v9.9.9',
      ),
    );
  }
}

void main() {
  testWidgets('All 4 screens mount and primary buttons respond without exceptions', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secretStoreProvider.overrideWithValue(InMemorySecretStore()),
          libraryScannerProvider.overrideWithValue(_EmptyLibraryScanner()),
          updateCheckerProvider.overrideWithValue(_FakeUpdateChecker()),
        ],
        child: const BagamberClipStudioApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Desktop NavigationRail renders on >=768px width.
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Multi-Platform Bulk Downloader'), findsOneWidget);
    await tester.tap(find.text('Download Now'));
    await tester.pumpAndSettle();
    expect(find.textContaining('enter one or more video links'), findsOneWidget);

    // Switch to AI Clip screen & tap preset + Safe-Zone Guide + Split-Screen.
    await tester.tap(find.text('AI Clip'));
    await tester.pumpAndSettle();
    expect(find.text('AI Viral Hook Finder'), findsOneWidget);
    await tester.tap(find.text('TikTok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('splitScreen'));
    await tester.pumpAndSettle();
    expect(find.text('Split-Screen Background Loop'), findsOneWidget);
    await tester.tap(find.text('Find Viral Hooks'));
    await tester.pumpAndSettle();

    // Switch to Library screen & toggle Select mode.
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Library ('), findsOneWidget);
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    // Switch to Settings screen & verify updater flow (available banner + blank disabled).
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emerald'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Check Updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check Updates'));
    await tester.pumpAndSettle();
    expect(find.text('Update v9.9.9 available'), findsOneWidget);
    expect(find.text('Download v9.9.9'), findsOneWidget);

    final urlField = find.widgetWithText(
      TextField,
      'Release Manifest HTTPS URL (blank = disabled)',
    );
    await tester.enterText(urlField, '');
    await tester.tap(find.text('Save Endpoint'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check Updates'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not configured'), findsOneWidget);
  });
}
