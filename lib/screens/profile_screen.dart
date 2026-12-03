import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/routes.dart';
import '../services/auth_service.dart';
import '../widgets/app_header.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color _primaryGreen = Color(0xFF0F5132);
  final ImagePicker _imagePicker = ImagePicker();

  ImageProvider<Object>? _avatarImageProvider(String source) {
    final clean = source.trim();
    if (clean.isEmpty) return null;
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return NetworkImage(clean);
    }
    final file = File(clean);
    if (file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }

  Future<void> _pickProfileImageFromGallery() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 800,
      );
      if (picked == null || !mounted) return;

      final activeUser = AuthService().currentUser;
      if (activeUser != null) {
        await AuthService().updateProfile(
          fullName: activeUser.fullName,
          email: activeUser.email,
          avatarUrl: picked.path,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Foto profil berhasil diperbarui.',
            style: GoogleFonts.plusJakartaSans(fontSize: 12),
          ),
          backgroundColor: _primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka galeri perangkat.',
            style: GoogleFonts.plusJakartaSans(fontSize: 12),
          ),
          backgroundColor: const Color(0xFFD9383A),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showSecurityDialog() {
    final user = AuthService().currentUser;
    if (user == null) return;
    final isGoogle = user.provider.toLowerCase() == 'google';

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Keamanan Akun',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _securityInfoRow('Email', user.email),
            const SizedBox(height: 8),
            _securityInfoRow(
              'Metode Masuk',
              isGoogle ? 'Akun Google' : 'Email & Kata Sandi',
            ),
            const SizedBox(height: 12),
            Text(
              isGoogle
                  ? 'Keamanan akun Anda dikelola langsung melalui autentikasi Google.'
                  : 'Anda dapat mengirim tautan atur ulang kata sandi ke email terdaftar.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
          if (!isGoogle && user.email.isNotEmpty)
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                try {
                  await FirebaseAuth.instance
                      .sendPasswordResetEmail(email: user.email);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Tautan reset kata sandi dikirim ke ${user.email}.',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12),
                      ),
                      backgroundColor: _primaryGreen,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                } catch (_) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Gagal mengirim email reset kata sandi.',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12),
                      ),
                      backgroundColor: const Color(0xFFD9383A),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Reset Kata Sandi'),
            ),
        ],
      ),
    );
  }

  Widget _securityInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF64748B),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService(),
      builder: (context, _) {
        final user = AuthService().currentUser;
        final userName =
            (user?.fullName.trim().isNotEmpty ?? false) ? user!.fullName : 'Pengguna';
        final userEmail = user?.email ?? '';
        final providerLabel =
            user?.provider.toLowerCase() == 'google' ? 'Google Account' : 'Email Account';
        final avatarProvider = _avatarImageProvider(user?.avatarUrl ?? '');
        final selectedConditions = user?.selectedConditions ?? const <String>[];

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: const AppHeader(
            showDefaultActions: true,
          ),
          body: SingleChildScrollView(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 118,
                  width: double.infinity,
                  color: _primaryGreen,
                  child: Stack(
                    children: [
                      Positioned(
                        right: -10,
                        top: 4,
                        child: Icon(
                          Icons.eco_outlined,
                          size: 110,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 28, 18, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFloatingCard(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: _pickProfileImageFromGallery,
                              child: Stack(
                                alignment: Alignment.bottomRight,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: _primaryGreen,
                                      shape: BoxShape.circle,
                                    ),
                                    child: CircleAvatar(
                                      radius: 40,
                                      backgroundColor: const Color(0xFFE8F4EA),
                                      backgroundImage: avatarProvider,
                                      onBackgroundImageError:
                                          avatarProvider != null ? (_, __) {} : null,
                                      child: avatarProvider == null
                                          ? const Icon(
                                              Icons.person_rounded,
                                              color: _primaryGreen,
                                              size: 34,
                                            )
                                          : null,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: _primaryGreen,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.edit_rounded,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              userName,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            if (userEmail.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                userEmail,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: const Color(0xFF64748B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F4EA),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                providerLabel,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _primaryGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _buildFloatingCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Preferensi Diet & Alergi',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      AppRoutes.pushHealthSurvey(context),
                                  style: TextButton.styleFrom(
                                    foregroundColor: _primaryGreen,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Ubah',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (selectedConditions.isEmpty)
                              Text(
                                'Belum ada preferensi diet atau alergi yang dipilih.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: const Color(0xFF64748B),
                                ),
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: selectedConditions.map((cond) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F4EA),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _primaryGreen,
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: _primaryGreen,
                                          size: 15,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          cond,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: _primaryGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _buildFloatingCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            _buildSettingsTile(
                              icon: Icons.health_and_safety_outlined,
                              title: 'Preferensi Diet',
                              subtitle: 'Sesuaikan alergi & kondisi kesehatan',
                              titleColor: const Color(0xFF0F172A),
                              isLast: false,
                              onTap: () => AppRoutes.pushHealthSurvey(context),
                            ),
                            _buildSettingsTile(
                              icon: Icons.shield_outlined,
                              title: 'Keamanan Akun',
                              subtitle: 'Info autentikasi & reset kata sandi',
                              titleColor: const Color(0xFF0F172A),
                              isLast: false,
                              onTap: _showSecurityDialog,
                            ),
                            _buildSettingsTile(
                              icon: Icons.logout_rounded,
                              title: 'Keluar',
                              titleColor: const Color(0xFFD9383A),
                              isLast: true,
                              onTap: () async {
                                await AuthService().logout();
                                if (context.mounted) {
                                  AppRoutes.pushLogin(context);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFloatingCard({
    required Widget child,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required Color titleColor,
    required bool isLast,
    required VoidCallback onTap,
  }) {
    final isDanger = titleColor == const Color(0xFFD9383A);
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDanger
                  ? const Color(0xFFFEE2E2)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: titleColor, size: 20),
          ),
          title: Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: titleColor,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
          trailing: isDanger
              ? null
              : const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF94A3B8),
                  size: 20,
                ),
          onTap: onTap,
        ),
        if (!isLast)
          const Divider(
            height: 1,
            color: Color(0xFFF1F5F9),
            indent: 18,
            endIndent: 18,
          ),
      ],
    );
  }
}
