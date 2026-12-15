import 'package:adban_ai/app/adban_app.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildTestApp({
  String initialLocation = '/dashboard',
  bool splashAutoNavigate = false,
}) {
  return ProviderScope(
    overrides: [
      preferencesStorageProvider.overrideWithValue(
        InMemoryPreferencesStorage(),
      ),
    ],
    child: AdbanAiApp(
      initialLocation: initialLocation,
      splashAutoNavigate: splashAutoNavigate,
    ),
  );
}

void main() {
  testWidgets('Splash screen displays ADBAN AI brand and tagline', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildTestApp(initialLocation: '/splash', splashAutoNavigate: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('ADBAN AI'), findsOneWidget);
    expect(find.text('Your Personal Intelligence'), findsOneWidget);
  });

  testWidgets('Desktop shell navigates across core screens cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_buildTestApp(initialLocation: '/dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Good morning, Arnob'), findsOneWidget);

    await tester.tap(find.text('Chat').first);
    await tester.pumpAndSettle();
    expect(find.text('Proposed Action · Approval Required'), findsOneWidget);

    await tester.tap(find.text('Memory').first);
    await tester.pumpAndSettle();
    expect(find.text('Personal Memory Dashboard'), findsOneWidget);

    await tester.tap(find.text('Voice').first);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Voice Assistant'), findsOneWidget);

    await tester.tap(find.text('History').first);
    await tester.pumpAndSettle();
    expect(find.text('Conversation History'), findsOneWidget);

    await tester.tap(find.text('Profile').first);
    await tester.pumpAndSettle();
    expect(find.text('Profile & Devices'), findsOneWidget);
  });

  testWidgets('Language selector switches strictly between en, bn, and hi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      _buildTestApp(initialLocation: '/settings/language'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Language Selector'), findsOneWidget);

    await tester.tap(find.text('বাংলা · Bangla'));
    await tester.pumpAndSettle();
    expect(find.text('ভাষা নির্বাচন'), findsOneWidget);

    await tester.tap(find.text('हिन्दी · Hindi'));
    await tester.pumpAndSettle();
    expect(find.text('भाषा चयन'), findsOneWidget);
  });

  testWidgets('Mobile viewport renders bottom navigation without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_buildTestApp(initialLocation: '/dashboard'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Good morning, Arnob'), findsOneWidget);
  });
}
