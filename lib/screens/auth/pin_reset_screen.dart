import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';

class PinResetScreen extends StatefulWidget {
  const PinResetScreen({super.key});

  @override
  State<PinResetScreen> createState() => _PinResetScreenState();
}

class _PinResetScreenState extends State<PinResetScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();
  bool _codeRequested = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    try {
      await context.read<AuthProvider>().requestPinResetCode(
        email: _emailController.text,
      );
      if (!mounted) return;
      setState(() => _codeRequested = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'If this email belongs to an account, a verification code has been sent.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not request a code. Check the email address and try again.',
          ),
        ),
      );
    }
  }

  Future<void> _resetPin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    try {
      await context.read<AuthProvider>().resetPinWithCode(
        email: _emailController.text,
        code: _codeController.text,
        pin: _pinController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final String message = error is FormatException
          ? error.message
          : 'Could not reset the PIN. Check the code and try again.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _changeEmail() {
    setState(() {
      _codeRequested = false;
      _codeController.clear();
      _pinController.clear();
      _confirmPinController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: GlassContainer(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(
                                Icons.arrow_back,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Reset PIN',
                              style: GoogleFonts.poppins(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Verify the email address on your account, then choose a new 4-digit PIN.',
                          style: GoogleFonts.inter(
                            color: AppColors.secondaryText,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _emailController,
                          enabled: !_codeRequested && !auth.isLoading,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          validator: (value) =>
                              RegExp(
                                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                              ).hasMatch((value ?? '').trim().toLowerCase())
                              ? null
                              : 'Enter a valid email address.',
                          decoration: _inputDecoration(
                            label: 'Email address',
                            hint: 'name@example.com',
                            icon: Icons.email_outlined,
                          ),
                        ),
                        if (_codeRequested) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _codeController,
                            enabled: !auth.isLoading,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            validator: (value) =>
                                RegExp(r'^\d{6}$').hasMatch(value ?? '')
                                ? null
                                : 'Enter the 6-digit verification code.',
                            decoration: _inputDecoration(
                              label: 'Email verification code',
                              hint: '6-digit code',
                              icon: Icons.email_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _pinController,
                            enabled: !auth.isLoading,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            validator: (value) =>
                                RegExp(r'^\d{4}$').hasMatch(value ?? '')
                                ? null
                                : 'Choose exactly 4 digits.',
                            decoration: _inputDecoration(
                              label: 'New PIN',
                              hint: '4 digits',
                              icon: Icons.lock_reset_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _confirmPinController,
                            enabled: !auth.isLoading,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            validator: (value) => value == _pinController.text
                                ? null
                                : 'PINs do not match.',
                            decoration: _inputDecoration(
                              label: 'Confirm new PIN',
                              hint: 'Enter the PIN again',
                              icon: Icons.lock_outline,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: auth.isLoading
                                ? null
                                : _codeRequested
                                ? _resetPin
                                : _requestCode,
                            child: auth.isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _codeRequested ? 'Reset PIN' : 'Send code',
                                  ),
                          ),
                        ),
                        if (_codeRequested)
                          Center(
                            child: TextButton(
                              onPressed: auth.isLoading ? null : _changeEmail,
                              child: const Text('Change email address'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.primaryGreen),
      labelStyle: const TextStyle(color: AppColors.secondaryText),
      hintStyle: TextStyle(
        color: AppColors.secondaryText.withValues(alpha: 0.7),
      ),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.8),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.borderGreen),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.errorRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.errorRed),
      ),
    );
  }
}
