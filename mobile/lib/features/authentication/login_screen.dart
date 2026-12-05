import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/network/app_failure.dart';
import '../../core/widgets/common.dart';
import '../../core/validation/input_validation.dart';
import '../settings/legal_links.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _sentEmail;
  AppFailure? _error;
  bool _busy = false;
  DateTime? _resendAt;
  Timer? _timer;

  int get _seconds => _resendAt == null
      ? 0
      : (_resendAt!.difference(DateTime.now()).inMilliseconds / 1000)
            .ceil()
            .clamp(0, 3600);

  void _startCooldown() {
    _resendAt = DateTime.now().add(
      Duration(seconds: ref.read(configProvider).resendSeconds),
    );
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {});
      if (_seconds == 0) timer.cancel();
    });
  }

  Future<void> _request({bool resend = false}) async {
    if (_busy ||
        (resend && _seconds > 0) ||
        (!resend && !_form.currentState!.validate())) {
      return;
    }
    final email = resend ? _sentEmail! : _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestCode(email);
      if (!mounted) return;
      setState(() {
        _sentEmail = email;
        _code.clear();
        _startCooldown();
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = AppFailure.from(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .verifyCode(_sentEmail!, _code.text);
      // The auth stream owns navigation. Never push a second authenticated route.
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final available = ref.watch(authRepositoryProvider).isAvailable;
    final config = ref.watch(configProvider);
    final sent = _sentEmail != null;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: l10n.settings,
            icon: const Icon(Icons.tune),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageBody(
            maxWidth: 480,
            child: AutofillGroup(
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: BrandMark(large: true),
                    ),
                    const SizedBox(height: 48),
                    Text(
                      sent ? l10n.codeSentTitle : l10n.brandTagline,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      sent ? l10n.codeSentBody(_sentEmail!) : l10n.welcomeBody,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: context.appColors.muted,
                        height: 1.65,
                      ),
                    ),
                    if (sent) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.otpUsageHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.appColors.muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 32),
                    if (!available) ...[
                      InlineError(message: l10n.authUnavailable),
                      const SizedBox(height: 16),
                    ],
                    if (_error != null) ...[
                      InlineError(message: _error!.message(l10n)),
                      const SizedBox(height: 16),
                    ],
                    if (!sent)
                      TextFormField(
                        key: const ValueKey('email'),
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        textDirection: TextDirection.ltr,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: l10n.emailLabel,
                          hintText: l10n.emailHint,
                          prefixIcon: const Icon(Icons.mail_outline),
                        ),
                        validator: (value) =>
                            RegExp(
                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                            ).hasMatch(value?.trim() ?? '')
                            ? null
                            : l10n.emailInvalid,
                        onFieldSubmitted: (_) => available ? _request() : null,
                      )
                    else
                      TextFormField(
                        key: const ValueKey('otp'),
                        controller: _code,
                        enabled: !_busy,
                        autofocus: true,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          TextInputFormatter.withFunction(
                            (old, next) =>
                                next.copyWith(text: normalizeDigits(next.text)),
                          ),
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(config.otpLength),
                        ],
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              letterSpacing: 8,
                              fontFamily: 'monospace',
                            ),
                        decoration: InputDecoration(labelText: l10n.codeLabel),
                        validator: (value) =>
                            RegExp(
                              '^[0-9]{${config.otpLength}}\$',
                            ).hasMatch(value ?? '')
                            ? null
                            : l10n.codeInvalid(config.otpLength),
                        onFieldSubmitted: (_) => _verify(),
                      ),
                    const SizedBox(height: 20),
                    BusyButton(
                      label: sent ? l10n.verifyCode : l10n.sendCode,
                      busy: _busy,
                      onPressed: available
                          ? () => sent ? _verify() : _request()
                          : null,
                    ),
                    if (sent) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy || _seconds > 0
                            ? null
                            : () => _request(resend: true),
                        child: Text(
                          _seconds > 0
                              ? l10n.resendIn(_seconds)
                              : l10n.resendCode,
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _sentEmail = null;
                                _code.clear();
                                _error = null;
                                _timer?.cancel();
                              }),
                        child: Text(l10n.changeEmail),
                      ),
                    ],
                    const SizedBox(height: 32),
                    Text(
                      l10n.loginNotice,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.appColors.muted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const LegalLinks(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
