import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/widgets/adban_card.dart';
import '../../core/widgets/adban_logo.dart';
import '../auth/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.autoNavigate = true});

  final bool autoNavigate;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _scale = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();

    if (widget.autoNavigate) {
      _navTimer = Timer(const Duration(milliseconds: 1450), _navigateNext);
    }
  }

  void _navigateNext() {
    if (!mounted) return;
    final done = ref.read(appSettingsProvider).onboardingCompleted;
    final canAccess = ref.read(authProvider).canAccessWorkspace;
    if (!done) {
      context.go('/onboarding');
      return;
    }
    context.go(canAccess ? '/dashboard' : '/auth/login');
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AdbanLogo(size: 76, showText: false),
                  const SizedBox(height: 22),
                  Text(
                    l10n.appTitle,
                    style: theme.textTheme.displaySmall?.copyWith(
                      letterSpacing: 2.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.appTagline,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AdbanStatusPill(
                    label: l10n.brandOrigin,
                    icon: Icons.public_rounded,
                  ),
                  if (!widget.autoNavigate) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _navigateNext,
                      child: Text(l10n.actionContinue),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
