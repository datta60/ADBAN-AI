import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import '../../core/widgets/adban_logo.dart';
import 'auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final lang = ref.read(appSettingsProvider).language;
    final ok = await ref
        .read(authProvider.notifier)
        .register(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim(),
          preferredLanguage: lang,
        );
    if (ok && mounted) {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdbanLogo(size: 36, subtitle: l10n.appTagline),
                  const SizedBox(height: 24),
                  AdbanCard(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.authRegisterTitle,
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.authRegisterSubtitle,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          if (auth.errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AdbanColors.crimson.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AdbanColors.crimson.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                              child: Text(
                                auth.errorMessage!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AdbanColors.crimson,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: _nameController,
                            decoration: InputDecoration(
                              labelText: l10n.authDisplayNameLabel,
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                              ),
                            ),
                            validator: (val) {
                              if ((val?.trim().length ?? 0) < 2) {
                                return l10n.authDisplayNameLabel;
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: l10n.authEmailLabel,
                              prefixIcon: const Icon(
                                Icons.mail_outline_rounded,
                              ),
                            ),
                            validator: (val) {
                              final text = val?.trim() ?? '';
                              if (text.isEmpty || !text.contains('@')) {
                                return l10n.authInvalidEmailError;
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: l10n.authPasswordLabel,
                              helperText: l10n.authPasswordRuleHint,
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (val) {
                              final text = val ?? '';
                              final hasLetter = RegExp(r'[A-Za-z]')
                                  .hasMatch(text);
                              final hasDigit = RegExp(r'[0-9]').hasMatch(text);
                              if (text.length < 8 || !hasLetter || !hasDigit) {
                                return l10n.authPasswordRuleHint;
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _confirmController,
                            obscureText: _obscurePassword,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: l10n.authConfirmPasswordLabel,
                              prefixIcon: const Icon(Icons.lock_reset_rounded),
                            ),
                            validator: (val) {
                              if (val != _passwordController.text) {
                                return l10n.authPasswordMismatchError;
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.authPreferredLanguageLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final lang in SupportedLanguage.values)
                                ChoiceChip(
                                  label: Text(
                                    '${lang.nativeName} (${lang.code.toUpperCase()})',
                                  ),
                                  selected: settings.language == lang,
                                  onSelected: (_) => ref
                                      .read(appSettingsProvider.notifier)
                                      .setLanguage(lang),
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: auth.isSubmitting ? null : _submit,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                            ),
                            child: auth.isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(l10n.authCreateAccountButton),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () => context.go('/auth/login'),
                            child: Text(l10n.authHaveAccountPrompt),
                          ),
                        ],
                      ),
                    ),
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
