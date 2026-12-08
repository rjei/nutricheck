import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/routes.dart';
import '../services/auth_service.dart';
import '../widgets/auth_form_components.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _agreeTerms = false;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  int _passwordStrength = 0;

  final _authService = AuthService();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _evaluatePasswordStrength(String value) {
    int score = 0;
    if (value.isNotEmpty) score++;
    if (value.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[0-9]').hasMatch(value)) {
      score++;
    }
    if (RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(value)) score++;
    setState(() => _passwordStrength = score);
  }

  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      _showError('Silakan lengkapi semua kolom pendaftaran.');
      return;
    }

    if (password.length < 8) {
      _showError('Kata sandi minimal 8 karakter.');
      return;
    }

    if (!_agreeTerms) {
      _showError(
        'Anda harus menyetujui Ketentuan Layanan, Kebijakan Privasi, dan Pernyataan Medis.',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await _authService.registerUser(
        fullName: name,
        email: email,
        password: password,
      );
      if (!mounted) return;
      context.go(AppRoutes.healthSurvey);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showError(_mapFirebaseAuthError(e.code));
    } catch (_) {
      if (!mounted) return;
      _showError('Pendaftaran gagal. Silakan coba lagi.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignUp() async {
    setState(() => _isGoogleLoading = true);
    try {
      final success = await _authService.signInWithGoogle();
      if (!mounted) return;
      if (!success) {
        _showError('Pendaftaran dengan Google dibatalkan.');
        return;
      }
      final completed =
          _authService.currentUser?.hasCompletedHealthSurvey ?? false;
      context.go(completed ? AppRoutes.home : AppRoutes.healthSurvey);
    } catch (e, st) {
      debugPrint('Google Sign-Up error: $e\n$st');
      if (!mounted) return;
      _showError('Gagal masuk dengan Google: $e');
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  String _mapFirebaseAuthError(String code) => switch (code) {
        'email-already-in-use' => 'Email sudah terdaftar. Silakan masuk.',
        'invalid-email' => 'Format email tidak valid.',
        'weak-password' => 'Kata sandi terlalu lemah.',
        _ => 'Terjadi kesalahan autentikasi ($code).',
      };

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.plusJakartaSans(fontSize: 12)),
        backgroundColor: Colors.red[700],
      ),
    );
  }

  void _showLegalDialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          body,
          style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = AuthHeroLayout.primaryGreen;

    return AuthHeroLayout(
      appBarTitle: 'Create Account',
      headerTitle: 'Buat Akun Baru',
      headerSubtitle:
          'Mulai deteksi bahan aditif berbahaya &\npantau nutrisi harian',
      onBackTap: () => context.go(AppRoutes.login),
      cardChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthGoogleButton(
            label: 'Daftar dengan Google',
            isLoading: _isGoogleLoading,
            onPressed: _isLoading ? null : _handleGoogleSignUp,
          ),
          const SizedBox(height: 18),
          const AuthOrDivider(),
          const SizedBox(height: 16),
          AuthLabeledField(
            label: 'Nama Lengkap',
            controller: _nameController,
            hintText: 'Nama lengkap Anda',
            prefixIcon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 14),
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
            hintText: 'Minimal 8 karakter',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscurePassword,
            onChanged: _evaluatePasswordStrength,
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
          const SizedBox(height: 10),
          Row(
            children: [
              ...List.generate(4, (index) {
                final active = index < _passwordStrength;
                final barColor = _passwordStrength <= 1
                    ? const Color(0xFFEF4444)
                    : _passwordStrength == 2
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF4ADE80);
                return Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: index < 3 ? 6 : 10),
                    decoration: BoxDecoration(
                      color: active ? barColor : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
              Text(
                'Kekuatan Sandi',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: _agreeTerms,
                  activeColor: primaryGreen,
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  onChanged: (val) =>
                      setState(() => _agreeTerms = val ?? false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    text: 'Saya menyetujui ',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                      height: 1.45,
                    ),
                    children: [
                      TextSpan(
                        text: 'Ketentuan Layanan',
                        style: const TextStyle(
                          color: primaryGreen,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _showLegalDialog(
                                'Ketentuan Layanan',
                                'Dengan menggunakan Nutricheck, Anda setuju menggunakan informasi bahan pangan sebagai referensi edukatif pribadi.',
                              ),
                      ),
                      const TextSpan(text: ', '),
                      TextSpan(
                        text: 'Kebijakan Privasi',
                        style: const TextStyle(
                          color: primaryGreen,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _showLegalDialog(
                                'Kebijakan Privasi',
                                'Data profil dan preferensi kesehatan Anda disimpan secara aman di akun Firebase Anda dan tidak dibagikan ke pihak ketiga.',
                              ),
                      ),
                      const TextSpan(text: ', dan '),
                      TextSpan(
                        text: 'Pernyataan Medis',
                        style: const TextStyle(
                          color: primaryGreen,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _showLegalDialog(
                                'Pernyataan Medis',
                                'Analisis zat aditif dan batas ADI bersifat informatif dan tidak menggantikan konsultasi dokter atau ahli gizi.',
                              ),
                      ),
                      const TextSpan(text: ' Nutricheck.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: (_isLoading || _isGoogleLoading)
                  ? null
                  : _handleRegister,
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
                          'Buat Akun',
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
                'Sudah memiliki akun? ',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
              GestureDetector(
                onTap: () => context.go(AppRoutes.login),
                child: Text(
                  'Masuk',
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
