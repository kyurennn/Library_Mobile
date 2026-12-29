import 'dart:async';

import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/constants.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/features/auth/auth_navigator.dart';
import 'package:library_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Halaman login untuk anggota, petugas, admin, atau mode offline
class LoginView extends StatefulWidget {
  const LoginView({super.key, this.notice});

  // Pesan info di atas form (mis. "Sesi berakhir, silakan masuk kembali")
  final String? notice;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  String _role = 'MEMBER'; // MEMBER | STAFF | ADMIN
  bool _obscure = true;
  bool _loading = false;
  bool _slowServer = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _notice = widget.notice;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _slowServer = false;
      _error = null;
      _notice = null;
    });

    // Server Render (free tier) bisa butuh sekitar 30 detik untuk bangun
    final slowTimer = Timer(const Duration(seconds: 6), () {
      if (mounted && _loading) setState(() => _slowServer = true);
    });

    try {
      final user = await _authService.login(
        username: _usernameController.text,
        password: _passwordController.text,
        role: _role,
      );

      if (!user.isActive) {
        _authService.logout();
        if (mounted) setState(() => _error = 'Akun Anda sedang tidak aktif.');
        return;
      }
      if (!mounted) return;
      completeSignIn(context, user);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.isUnauthorized
              ? 'Username, password, atau peran tidak sesuai.'
              : e.message;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Terjadi kesalahan. Coba lagi.');
    } finally {
      slowTimer.cancel();
      if (mounted) {
        setState(() {
          _loading = false;
          _slowServer = false;
        });
      }
    }
  }

  Future<void> _openRegister() async {
    final username = await Navigator.of(context).pushNamed<String>(
      AppRoutes.register,
    );
    if (!mounted || username == null) return;
    setState(() {
      _usernameController.text = username;
      _passwordController.clear();
      _error = null;
      _notice = 'Akun berhasil dibuat. Silakan masuk.';
    });
  }

  void _enterOffline() {
    AuthSession.instance.startOffline(role: _role);
    if (_role == 'MEMBER') {
      context.read<CatalogViewModel>().enterOfflineMode();
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.main,
        (route) => false,
      );
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.pegawai,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthPalette.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBrand(),
                      const SizedBox(height: 28),
                      const Text(
                        'Masuk ke akun Anda',
                        style: TextStyle(
                          color: AuthPalette.text,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Pilih peran lalu masukkan username dan password.',
                        style: TextStyle(color: AuthPalette.grey, fontSize: 13.5),
                      ),
                      const SizedBox(height: 20),
                      if (_notice != null) ...[
                        _buildBanner(
                          _notice!,
                          icon: Icons.info_outline_rounded,
                          color: AuthPalette.cyan,
                        ),
                        const SizedBox(height: 16),
                      ],
                      _buildRoleSelector(),
                      const SizedBox(height: 18),
                      AuthTextField(
                        controller: _usernameController,
                        label: 'Username',
                        hint: 'Masukkan username',
                        icon: Icons.person_outline_rounded,
                        enabled: !_loading,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Username wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      AuthTextField(
                        controller: _passwordController,
                        label: 'Password',
                        hint: 'Masukkan password',
                        icon: Icons.lock_outline_rounded,
                        obscure: _obscure,
                        enabled: !_loading,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(),
                        validator: (v) => (v == null || v.isEmpty)
                            ? 'Password wajib diisi'
                            : null,
                        suffix: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: AuthPalette.grey,
                            size: 20,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        _buildBanner(
                          _error!,
                          icon: Icons.error_outline_rounded,
                          color: AuthPalette.red,
                        ),
                      ],
                      const SizedBox(height: 22),
                      _buildSubmitButton(),
                      if (_slowServer) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Server sedang dibangunkan, ini bisa memakan waktu hingga 1 menit. Mohon tunggu...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AuthPalette.grey,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      _buildRegisterRow(),
                      const SizedBox(height: 4),
                      Center(
                        child: TextButton.icon(
                          onPressed: _loading ? null : _enterOffline,
                          icon: const Icon(
                            Icons.cloud_off_outlined,
                            color: AuthPalette.grey,
                            size: 18,
                          ),
                          label: const Text(
                            'Coba mode offline',
                            style: TextStyle(
                              color: AuthPalette.grey,
                              fontSize: 13,
                            ),
                          ),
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
    );
  }

  Widget _buildBrand() {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AuthPalette.cyan,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AuthPalette.cyan.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.local_library_rounded,
            color: Colors.white,
            size: 28,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppConstants.appName,
                style: TextStyle(
                  color: AuthPalette.text,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 2),
              Text(
                AppConstants.appTagline,
                style: TextStyle(color: AuthPalette.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRoleSelector() {
    return Row(
      children: [
        _buildRoleChip('MEMBER', 'Anggota', Icons.person_outline_rounded),
        const SizedBox(width: 8),
        _buildRoleChip('STAFF', 'Petugas', Icons.badge_outlined),
        const SizedBox(width: 8),
        _buildRoleChip('ADMIN', 'Admin', Icons.admin_panel_settings_outlined),
      ],
    );
  }

  Widget _buildRoleChip(String value, String label, IconData icon) {
    final selected = _role == value;

    return Expanded(
      child: InkWell(
        onTap: _loading ? null : () => setState(() => _role = value),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: selected
                ? AuthPalette.cyan.withValues(alpha: 0.15)
                : AuthPalette.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AuthPalette.cyan : AuthPalette.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AuthPalette.cyan : AuthPalette.grey,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? AuthPalette.cyan : AuthPalette.grey,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(
    String message, {
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AuthPalette.text,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _loading ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthPalette.cyan,
          disabledBackgroundColor: AuthPalette.cyan.withValues(alpha: 0.5),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : const Text(
                'Masuk',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
      ),
    );
  }

  Widget _buildRegisterRow() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'Belum punya akun?',
            style: TextStyle(color: AuthPalette.grey, fontSize: 13.5),
          ),
          TextButton(
            onPressed: _loading ? null : _openRegister,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Daftar',
              style: TextStyle(
                color: AuthPalette.cyan,
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
