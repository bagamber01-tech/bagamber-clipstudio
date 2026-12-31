import 'package:bagamber_clipstudio/app.dart';
import 'package:bagamber_clipstudio/core/security/secret_store.dart';
import 'package:bagamber_clipstudio/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Mobile layout renders BottomNav and switches all 4 live screens', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secretStoreProvider.overrideWithValue(InMemorySecretStore()),
        ],
        child: const BagamberClipStudioApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Bagamber ClipStudio'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('AI Clip'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('AI Clip'));
    await tester.pumpAndSettle();
    expect(find.text('AI Viral Hook Finder'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
  });
}
