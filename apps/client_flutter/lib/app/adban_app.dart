import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/l10n/app_localizations.dart';
import '../core/providers/app_settings_provider.dart';
import '../core/theme/adban_theme.dart';
import '../features/auth/auth_provider.dart';
import 'app_router.dart';

class _AuthRouterRefresh extends ChangeNotifier {
  void trigger() => notifyListeners();
}

class AdbanAiApp extends ConsumerStatefulWidget {
  const AdbanAiApp({
    super.key,
    this.initialLocation = '/splash',
    this.splashAutoNavigate = true,
  });

  final String initialLocation;
  final bool splashAutoNavigate;

  @override
  ConsumerState<AdbanAiApp> createState() => _AdbanAiAppState();
}

class _AdbanAiAppState extends ConsumerState<AdbanAiApp> {
  late final _AuthRouterRefresh _refreshNotifier;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _refreshNotifier = _AuthRouterRefresh();
    _router = createAdbanRouter(
      readAuthState: () => ref.read(authProvider),
      refreshListenable: _refreshNotifier,
      initialLocation: widget.initialLocation,
      splashAutoNavigate: widget.splashAutoNavigate,
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _refreshNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    ref.listen<AuthState>(authProvider, (_, _) {
      _refreshNotifier.trigger();
    });

    return MaterialApp.router(
      title: AdbanBrand.name,
      debugShowCheckedModeBanner: false,
      theme: AdbanTheme.light(),
      darkTheme: AdbanTheme.dark(),
      themeMode: settings.themePreference.themeMode,
      locale: settings.language.locale,
      supportedLocales: const [Locale('en'), Locale('bn'), Locale('hi')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: _router,
    );
  }
}
