import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/core/widgets/app_logo.dart';
import 'package:myitsbook/data/repository.dart';

enum _ResetView { requestEmail, linkSent, setNewPassword }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.repository,
    this.initialEmail = '',
    this.startAtNewPassword = false,
    this.onPasswordUpdated,
  });

  final AppRepository repository;
  final String initialEmail;
  final bool startAtNewPassword;
  final VoidCallback? onPasswordUpdated;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _passFormKey = GlobalKey<FormState>();
  late final TextEditingController _emailCtrl;
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  late _ResetView _view;
  bool _loading = false;
  bool _resending = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _signedOutAfterRecovery = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
    _view = widget.startAtNewPassword
        ? _ResetView.setNewPassword
        : _ResetView.requestEmail;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    if (_view == _ResetView.setNewPassword && !_signedOutAfterRecovery) {
      unawaited(widget.repository.signOut());
    }
    _emailCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendCooldown <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendCooldown = 0);
        return;
      }
      setState(() => _resendCooldown--);
    });
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sendResetLink({bool isResend = false}) async {
    if (!isResend && !(_emailFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      if (isResend) {
        _resending = true;
      } else {
        _loading = true;
      }
    });
    try {
      await widget.repository.requestPasswordReset(_emailCtrl.text);
      if (!mounted) return;
      _startCooldown();
      if (isResend) {
        _showSnack(
          'Tautan pemulihan baru telah dikirim. Periksa kotak masuk Gmail Anda.',
        );
      } else {
        setState(() => _view = _ResetView.linkSent);
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack(mapAppError(e));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _resending = false;
        });
      }
    }
  }

  Future<void> _saveNewPassword() async {
    if (!(_passFormKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await widget.repository.updatePassword(_newPassCtrl.text);
      if (!mounted) return;
      setState(() => _loading = false);
      await _showSuccessSheet();
      _signedOutAfterRecovery = true;
      // Tutup sesi pemulihan setelah Bottom Sheet agar layar tidak tertutup sebelum konfirmasi dibaca.
      try {
        await widget.repository.signOut();
      } catch (_) {}
      if (!mounted) return;
      if (widget.onPasswordUpdated != null) {
        widget.onPasswordUpdated!();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack(mapAppError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancelRecovery() async {
    _signedOutAfterRecovery = true;
    try {
      await widget.repository.signOut();
    } catch (_) {}
    if (!mounted) return;
    if (widget.onPasswordUpdated != null) {
      widget.onPasswordUpdated!();
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _showSuccessSheet() {
    return showAppBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final semantic = AppSemanticColors.of(ctx);
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: semantic.donationContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 30,
                    color: semantic.donation,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Kata Sandi Diperbarui',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Kata sandi baru Anda telah tersimpan. Silakan masuk kembali menggunakan kata sandi terbaru.',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: semantic.textMuted,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Masuk Sekarang'),
              ),
            ],
          ),
        );
      },
    );
  }

  String get _headline {
    switch (_view) {
      case _ResetView.requestEmail:
        return 'Pemulihan Kata Sandi';
      case _ResetView.linkSent:
        return 'Periksa Email Anda';
      case _ResetView.setNewPassword:
        return 'Buat Kata Sandi Baru';
    }
  }

  IconData get _heroIcon {
    switch (_view) {
      case _ResetView.requestEmail:
        return Icons.lock_reset_rounded;
      case _ResetView.linkSent:
        return Icons.mark_email_read_outlined;
      case _ResetView.setNewPassword:
        return Icons.verified_user_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final isSent = _view == _ResetView.linkSent;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        automaticallyImplyLeading: !widget.startAtNewPassword,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 20),
            child: Center(child: AppHorizontalLogo(height: 24)),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    child: AnimatedSwitcher(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: Column(
                        key: ValueKey(_view),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: isSent
                                    ? semantic.donationContainer
                                    : semantic.silverFrost,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                _heroIcon,
                                size: 24,
                                color: isSent
                                    ? semantic.donation
                                    : semantic.navy,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            _headline,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 8),
                          _buildSubtitle(context, semantic, scheme),
                          const SizedBox(height: 32),
                          _buildMainContent(context, semantic, scheme),
                          const Spacer(),
                          const SizedBox(height: 24),
                          _buildFooter(context, semantic),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitle(
    BuildContext context,
    AppSemanticColors semantic,
    ColorScheme scheme,
  ) {
    final baseStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: semantic.textMuted);

    switch (_view) {
      case _ResetView.requestEmail:
        return Text(
          'Masukkan alamat email terdaftar untuk menerima tautan pemulihan kata sandi.',
          style: baseStyle,
        );
      case _ResetView.linkSent:
        return Text.rich(
          TextSpan(
            style: baseStyle,
            children: [
              const TextSpan(text: 'Tautan pemulihan telah dikirim ke '),
              TextSpan(
                text: _emailCtrl.text.trim(),
                style: baseStyle?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(
                text:
                    '. Buka Gmail di perangkat ini lalu ketuk tombol Reset Password.',
              ),
            ],
          ),
        );
      case _ResetView.setNewPassword:
        return Text(
          'Masukkan kata sandi baru untuk mengamankan akun MyITSBook Anda.',
          style: baseStyle,
        );
    }
  }

  Widget _buildMainContent(
    BuildContext context,
    AppSemanticColors semantic,
    ColorScheme scheme,
  ) {
    switch (_view) {
      case _ResetView.requestEmail:
        return Form(
          key: _emailFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Email', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _sendResetLink(),
                validator: validateEmail,
                decoration: const InputDecoration(
                  hintText: 'nama@gmail.com',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _sendResetLink,
                child: _loading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: scheme.onPrimary,
                        ),
                      )
                    : const Text('Kirim Tautan Pemulihan'),
              ),
            ],
          ),
        );

      case _ResetView.linkSent:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: (_resending || _resendCooldown > 0)
                  ? null
                  : () => _sendResetLink(isResend: true),
              child: _resending
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: scheme.onPrimary,
                      ),
                    )
                  : Text(
                      _resendCooldown > 0
                          ? 'Kirim Ulang Tautan (${_resendCooldown}d)'
                          : 'Kirim Ulang Tautan',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _resending
                  ? null
                  : () => setState(() => _view = _ResetView.requestEmail),
              child: const Text('Ganti Email'),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum menerima email? Periksa folder Spam atau Promosi di Gmail Anda.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: semantic.textMuted),
            ),
          ],
        );

      case _ResetView.setNewPassword:
        final hasMinLen = _newPassCtrl.text.length >= 6;
        final matches =
            _confirmPassCtrl.text.isNotEmpty &&
            _newPassCtrl.text == _confirmPassCtrl.text;

        return Form(
          key: _passFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Kata Sandi Baru',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _newPassCtrl,
                obscureText: _obscureNew,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                validator: validatePassword,
                decoration: InputDecoration(
                  hintText: 'Masukkan kata sandi baru',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureNew = !_obscureNew),
                    tooltip: _obscureNew
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Konfirmasi Kata Sandi Baru',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _confirmPassCtrl,
                obscureText: _obscureConfirm,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onFieldSubmitted: (_) => _saveNewPassword(),
                validator: (value) {
                  final err = validatePassword(value);
                  if (err != null) return err;
                  if (value != _newPassCtrl.text) {
                    return 'Konfirmasi kata sandi tidak cocok';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  hintText: 'Ulangi kata sandi baru',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    tooltip: _obscureConfirm
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _PasswordCheckRow(
                met: hasMinLen,
                label: 'Minimal 6 karakter',
                semantic: semantic,
              ),
              const SizedBox(height: 6),
              _PasswordCheckRow(
                met: matches,
                label: 'Konfirmasi kata sandi cocok',
                semantic: semantic,
              ),
              const SizedBox(height: 26),
              FilledButton(
                onPressed: _loading ? null : _saveNewPassword,
                child: _loading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: scheme.onPrimary,
                        ),
                      )
                    : const Text('Simpan Kata Sandi Baru'),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildFooter(BuildContext context, AppSemanticColors semantic) {
    switch (_view) {
      case _ResetView.requestEmail:
        return Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Sudah ingat kata sandi Anda? ',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: semantic.textMuted),
            ),
            TextButton(
              onPressed: _loading ? null : () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: semantic.silverBlue,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: const Text('Masuk'),
            ),
          ],
        );

      case _ResetView.linkSent:
        return Center(
          child: TextButton(
            onPressed: _resending ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: semantic.silverBlue),
            child: const Text('Kembali ke Masuk'),
          ),
        );

      case _ResetView.setNewPassword:
        if (!widget.startAtNewPassword) return const SizedBox.shrink();
        return Center(
          child: TextButton(
            onPressed: _loading ? null : _cancelRecovery,
            style: TextButton.styleFrom(foregroundColor: semantic.silverBlue),
            child: const Text('Batal & Kembali ke Masuk'),
          ),
        );
    }
  }
}

class _PasswordCheckRow extends StatelessWidget {
  const _PasswordCheckRow({
    required this.met,
    required this.label,
    required this.semantic,
  });

  final bool met;
  final String label;
  final AppSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final color = met ? semantic.donation : semantic.textMuted;
    return Row(
      children: [
        Icon(
          met
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 16,
          color: color,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
