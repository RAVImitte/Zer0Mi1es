import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/auth_copy.dart';
import '../../../core/widgets/app_offline_banner.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import '../data/supabase_auth_repository.dart';
import 'auth_view_model.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signIn = true;
  bool _hidden = true;
  bool _checkEmail = false;
  String? _emailError;
  String? _passwordError;
  String? _problem;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool _valid() {
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _problem = null;
      _notice = null;
      _emailError = email.isEmpty
          ? 'Enter your email'
          : isValidEmail(email)
              ? null
              : 'Check this email address';
      _passwordError = password.isEmpty
          ? 'Enter your password'
          : !_signIn && password.trim().length < 8
              ? 'Use at least 8 characters'
              : null;
    });
    return _emailError == null && _passwordError == null;
  }

  Future<void> _submit() async {
    if (ref.read(authViewModelProvider).isLoading || !_valid()) return;
    FocusScope.of(context).unfocus();
    final auth = ref.read(authViewModelProvider.notifier);
    final email = _email.text.trim();
    await (_signIn
        ? auth.signIn(email, _password.text)
        : auth.signUp(email, _password.text));
    if (!mounted) return;
    final result = ref.read(authViewModelProvider);
    if (result.hasError) {
      setState(() =>
          _problem = humanizeAuthError(result.error!, isSignIn: _signIn));
    } else if (!_signIn &&
        ref.read(authRepositoryProvider).currentSession == null) {
      setState(() => _checkEmail = true);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!isValidEmail(email)) {
      setState(() => _emailError = 'Enter your account’s email first');
      return;
    }
    await ref.read(authViewModelProvider.notifier).resetPassword(email);
    if (!mounted) return;
    final error = ref.read(authViewModelProvider).error;
    setState(() {
      _problem = switch (error) {
        null => null,
        AuthRetryableFetchException() ||
        AuthException(statusCode: '429') =>
          humanizeAuthError(error),
        _ => 'Reset link not sent. Try again.',
      };
      _notice = error != null
          ? null
          : 'If $email has an account, a reset link is on its way. '
              'Open it on this phone.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final busy = ref.watch(authViewModelProvider).isLoading;
    ref.listen(authStateProvider, (_, next) {
      final error = next.error;
      // A used or expired link fails here, after the browser hands it over.
      if (error is AuthException && error is! AuthRetryableFetchException) {
        setState(() {
          _notice = null;
          _problem = 'That link has expired or was already used. '
              'Ask for a new one.';
        });
      }
    });
    if (_checkEmail) {
      return TablePage(
        title: 'Check your email',
        footer: DeckButton(
          label: 'Go to sign in',
          onPressed: () => setState(() {
            _checkEmail = false;
            _signIn = true;
          }),
        ),
        child: PlayCard(
          child: Text(
            'We sent a link to ${_email.text.trim()}. Open it to confirm your '
            'account, then sign in here.',
            style: text.bodyLarge,
          ),
        ),
      );
    }
    return TableSurface(
      child: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppOfflineBanner(),
              Text('Zero Miles',
                  style: text.displaySmall
                      ?.copyWith(color: AppColors.onTable, fontSize: 46)),
              const SizedBox(height: 6),
              Text('A little place for just the two of you.',
                  style:
                      text.bodyLarge?.copyWith(color: AppColors.onTableSoft)),
              const SizedBox(height: 20),
              const SizedBox(height: 170, child: _TwoEnds()),
              PlayCard(
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                            _signIn ? 'Sign in' : 'Create your account',
                            style: text.titleLarge),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                            labelText: 'Email', errorText: _emailError),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        obscureText: _hidden,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        autofillHints: [
                          _signIn
                              ? AutofillHints.password
                              : AutofillHints.newPassword,
                        ],
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          helperText:
                              _signIn ? null : 'At least 8 characters',
                          errorText: _passwordError,
                          suffixIcon: TableIconButton(
                            icon: _hidden ? AppIcons.eye : AppIcons.eyeSlash,
                            label:
                                _hidden ? 'Show password' : 'Hide password',
                            color: AppColors.inkSoft,
                            onPressed: () =>
                                setState(() => _hidden = !_hidden),
                          ),
                        ),
                      ),
                      if (_problem != null || _notice != null) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _problem ?? _notice!,
                            style: text.labelMedium?.copyWith(
                                color: _problem != null
                                    ? AppColors.red
                                    : AppColors.leaf),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      DeckButton(
                        label: _signIn ? 'Sign in' : 'Create account',
                        busy: busy,
                        onPressed: _submit,
                      ),
                      if (_signIn)
                        DeckLink(
                          label: 'I forgot my password',
                          onStock: true,
                          onPressed: busy ? null : _forgot,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              DeckButton(
                label: _signIn
                    ? 'Create an account'
                    : 'I already have an account',
                kind: DeckButtonKind.onTable,
                onPressed: busy
                    ? null
                    : () => setState(() {
                          _signIn = !_signIn;
                          _emailError = null;
                          _passwordError = null;
                          _problem = null;
                          _notice = null;
                        }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Day on one side, night on the other, both leaning on the form below.
class _TwoEnds extends StatelessWidget {
  const _TwoEnds();

  @override
  Widget build(BuildContext context) {
    Widget end(Color light, Figure figure, Clothes clothes, FaceMood mood) =>
        Expanded(
          child: ColoredBox(
            color: light,
            child: CustomPaint(
              painter:
                  FigurePainter(figure: figure, clothes: clothes, mood: mood),
              child: const SizedBox.expand(),
            ),
          ),
        );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.card)),
          child: Row(
            children: [
              end(AppColors.morning, Figure.defaultFor('bear'),
                  const Clothes(AppColors.sun, AppColors.sky, topKind: TopKind.hoodie), FaceMood.happy),
              end(AppColors.dawn, Figure.defaultFor('bunny'),
                  const Clothes(AppColors.blush, AppColors.sky, topKind: TopKind.dress), FaceMood.happy),
            ],
          ),
        ),
      ),
    );
  }
}
