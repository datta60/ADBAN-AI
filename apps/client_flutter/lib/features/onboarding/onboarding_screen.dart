import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/widgets/adban_card.dart';
import '../../core/widgets/adban_logo.dart';
import '../auth/auth_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(appSettingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    final canAccess = ref.read(authProvider).canAccessWorkspace;
    context.go(canAccess ? '/dashboard' : '/auth/login');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);

    final slides = [
      (
        icon: Icons.auto_awesome_rounded,
        title: l10n.onboardingTitle1,
        desc: l10n.onboardingDesc1,
        accent: theme.colorScheme.primary,
      ),
      (
        icon: Icons.translate_rounded,
        title: l10n.onboardingTitle2,
        desc: l10n.onboardingDesc2,
        accent: theme.colorScheme.secondary,
      ),
      (
        icon: Icons.verified_user_outlined,
        title: l10n.onboardingTitle3,
        desc: l10n.onboardingDesc3,
        accent: const Color(0xFF10B981),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      AdbanLogo(size: 32, subtitle: l10n.appTagline),
                      const Spacer(),
                      TextButton(
                        onPressed: _finish,
                        child: Text(l10n.actionSkip),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: slides.length,
                      onPageChanged: (index) =>
                          setState(() => _currentPage = index),
                      itemBuilder: (context, index) {
                        final slide = slides[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                color: slide.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: slide.accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Icon(
                                slide.icon,
                                size: 42,
                                color: slide.accent,
                              ),
                            ),
                            const SizedBox(height: 28),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 12),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: Text(
                                slide.desc,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: theme.textTheme.bodyMedium?.color,
                                ),
                              ),
                            ),
                            if (index == slides.length - 1) ...[
                              const SizedBox(height: 28),
                              AdbanCard(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.onboardingQuickSetup,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final lang
                                            in SupportedLanguage.values)
                                          ChoiceChip(
                                            label: Text(
                                              '${lang.nativeName} (${lang.code.toUpperCase()})',
                                            ),
                                            selected: settings.language == lang,
                                            onSelected: (_) => ref
                                                .read(
                                                  appSettingsProvider.notifier,
                                                )
                                                .setLanguage(lang),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        ChoiceChip(
                                          avatar: const Icon(
                                            Icons.dark_mode_outlined,
                                            size: 16,
                                          ),
                                          label: Text(l10n.themeDark),
                                          selected:
                                              settings.themePreference ==
                                              AppThemePreference.dark,
                                          onSelected: (_) => ref
                                              .read(
                                                appSettingsProvider.notifier,
                                              )
                                              .setThemePreference(
                                                AppThemePreference.dark,
                                              ),
                                        ),
                                        ChoiceChip(
                                          avatar: const Icon(
                                            Icons.light_mode_outlined,
                                            size: 16,
                                          ),
                                          label: Text(l10n.themeLight),
                                          selected:
                                              settings.themePreference ==
                                              AppThemePreference.light,
                                          onSelected: (_) => ref
                                              .read(
                                                appSettingsProvider.notifier,
                                              )
                                              .setThemePreference(
                                                AppThemePreference.light,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Row(
                        children: List.generate(slides.length, (i) {
                          final active = i == _currentPage;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.only(right: 6),
                            height: 7,
                            width: active ? 24 : 7,
                            decoration: BoxDecoration(
                              color: active
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outline,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () {
                          if (_currentPage < slides.length - 1) {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                            );
                          } else {
                            _finish();
                          }
                        },
                        icon: Icon(
                          _currentPage < slides.length - 1
                              ? Icons.arrow_forward_rounded
                              : Icons.rocket_launch_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _currentPage < slides.length - 1
                              ? l10n.actionContinue
                              : l10n.actionGetStarted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
