import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/routes.dart';
import '../services/auth_service.dart';
import '../widgets/auth_form_components.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  final _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Silakan isi email dan kata sandi Anda.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final success = await _authService.loginAsync(email, password);
      if (!mounted) return;
      if (success) {
        final completed =
            _authService.currentUser?.hasCompletedHealthSurvey ?? false;
        context.go(completed ? AppRoutes.home : AppRoutes.healthSurvey);
      } else {
        _showMessage(
          'Email atau kata sandi salah. Silakan coba lagi.',
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('Gagal masuk. Periksa koneksi Anda.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _isGoogleLoading = true);
    try {
      final success = await _authService.signInWithGoogle();
      if (!mounted) return;
      if (!success) {
        _showMessage('Masuk dengan Google dibatalkan.', isError: true);
        return;
      }
      final completed =
          _authService.currentUser?.hasCompletedHealthSurvey ?? false;
      context.go(completed ? AppRoutes.home : AppRoutes.healthSurvey);
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Gagal masuk dengan Google. Periksa konfigurasi atau koneksi.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  Future<void> _handleForgotPassword() async {
    final resetController = TextEditingController(
      text: _emailController.text.trim(),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Reset Kata Sandi',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: resetController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'Masukkan email akun Anda',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AuthHeroLayout.primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final targetEmail = resetController.text.trim();
              if (targetEmail.isEmpty) return;
              try {
                await FirebaseAuth.instance
                    .sendPasswordResetEmail(email: targetEmail);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _showMessage(
                  'Tautan reset kata sandi telah dikirim ke $targetEmail.',
                );
              } catch (_) {
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _showMessage(
                  'Gagal mengirim email reset. Pastikan email valid.',
                  isError: true,
                );
              }
            },
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    resetController.dispose();
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.plusJakartaSans(fontSize: 12)),
        backgroundColor:
            isError ? Colors.red[700] : AuthHeroLayout.primaryGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = AuthHeroLayout.primaryGreen;

    return AuthHeroLayout(
      appBarTitle: 'Sign In',
      headerTitle: 'Selamat Datang',
      headerSubtitle:
          'Masuk ke akun Nutricheck untuk memantau\nasupan aditif dan kesehatan Anda.',
      showBackButton: false,
      cardChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthGoogleButton(
            label: 'Masuk dengan Google',
            isLoading: _isGoogleLoading,
            onPressed: _isLoading ? null : _handleGoogleLogin,
          ),
          const SizedBox(height: 18),
          const AuthOrDivider(),
          const SizedBox(height: 16),
          AuthLabeledField(
            label: 'Alamat Email',
            controller: _emailController,
            hintText: 'nama@email.com',
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          AuthLabeledField(
            label: 'Kata Sandi',
            controller: _passwordController,
            hintText: 'Masukkan kata sandi Anda',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscurePassword,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: const Color(0xFF94A3B8),
                size: 19,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Checkbox(
                      value: _rememberMe,
                      activeColor: primaryGreen,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      onChanged: (val) =>
                          setState(() => _rememberMe = val ?? false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Ingat Saya',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF334155),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: _handleForgotPassword,
                child: Text(
                  'Lupa Password?',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: primaryGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed:
                  (_isLoading || _isGoogleLoading) ? null : _handleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Masuk ke Akun',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Belum punya akun? ',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
              GestureDetector(
                onTap: () => context.go(AppRoutes.register),
                child: Text(
                  'Daftar Sekarang',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primaryGreen,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
