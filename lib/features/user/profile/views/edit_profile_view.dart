import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/services/auth_service.dart';

// Halaman ubah profil (username, email) dan ganti password
class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  static const _bg = AppColors.bg;
  static const _card = AppColors.card;
  static const _border = AppColors.border;
  static const _accent = AppColors.primary;
  static const _text = AppColors.textPrimary;
  static const _muted = AppColors.textSecondary;
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _profileKey = GlobalKey<FormState>();
  final _passwordKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  final _authService = AuthService();

  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final user = AuthSession.instance.currentUser;
    _usernameController.text = user?.username ?? '';
    _emailController.text = user?.email ?? '';
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColors.danger : AppColors.success,
        ),
      );
  }

  Future<void> _saveProfile() async {
    FocusScope.of(context).unfocus();
    if (!_profileKey.currentState!.validate()) return;
    final username = _usernameController.text.trim();
    final renamed = username != AuthSession.instance.currentUser?.username;
    setState(() => _savingProfile = true);
    try {
      final user = await _authService.updateProfile(
        username: renamed ? username : null,
        email: _emailController.text,
      );
      if (!mounted) return;
      _usernameController.text = user.username;
      _emailController.text = user.email;
      _toast(
        renamed
            ? 'Username diganti. Login berikutnya pakai "${user.username}".'
            : 'Profil berhasil diperbarui.',
      );
    } on ApiException catch (e) {
      if (mounted) _toast(e.message, error: true);
    } catch (_) {
      if (mounted) _toast('Gagal menyimpan profil.', error: true);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _savePassword() async {
    FocusScope.of(context).unfocus();
    if (!_passwordKey.currentState!.validate()) return;
    setState(() => _savingPassword = true);
    try {
      await _authService.changePassword(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
      );
      if (!mounted) return;
      _currentController.clear();
      _newController.clear();
      _confirmController.clear();
      _toast('Password berhasil diganti.');
    } on ApiException catch (e) {
      if (mounted) {
        _toast(
          e.isUnauthorized ? 'Password saat ini salah.' : e.message,
          error: true,
        );
      }
    } catch (_) {
      if (mounted) _toast('Gagal mengganti password.', error: true);
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c),
        );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _muted),
      prefixIcon: Icon(icon, color: _muted, size: 20),
      filled: true,
      fillColor: _bg,
      enabledBorder: border(_border),
      focusedBorder: border(_accent),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthSession.instance.currentUser;
    final editable = user != null && !AuthSession.instance.isOffline;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: _text),
        title: const Text(
          'Edit Profil',
          style: TextStyle(color: _text, fontWeight: FontWeight.bold),
        ),
      ),
      body: editable ? _buildForm(user) : _buildLocked(),
    );
  }

  Widget _buildLocked() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Masuk dengan akun Anda untuk mengubah profil.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 14),
        ),
      ),
    );
  }

  Widget _section(String title, Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _text,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: _muted, fontSize: 13)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _text,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(String label, bool loading, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildForm(dynamic user) {
    final joined = user.joinedAt;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        children: [
          _section(
            'Informasi Akun',
            Column(
              children: [
                _infoRow('Username', user.username as String),
                if (MemberCard.hasNumber)
                  _infoRow('Nomor Kartu', MemberCard.displayNumber),
                if (joined != null)
                  _infoRow('Bergabung', AppFormatters.formatDate(joined)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            'Data Diri',
            Form(
              key: _profileKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _usernameController,
                    enabled: !_savingProfile,
                    style: const TextStyle(color: _text),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [LengthLimitingTextInputFormatter(40)],
                    decoration: _decoration(
                      'Username',
                      Icons.person_outline_rounded,
                    ),
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Username minimal 3 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _emailController,
                    enabled: !_savingProfile,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: _text),
                    decoration: _decoration('Email', Icons.mail_outline_rounded),
                    validator: (v) => !_emailPattern.hasMatch(v?.trim() ?? '')
                        ? 'Format email tidak valid'
                        : null,
                  ),
                  const SizedBox(height: 18),
                  _button('Simpan Perubahan', _savingProfile, _saveProfile),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _section(
            'Ganti Password',
            Form(
              key: _passwordKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _currentController,
                    enabled: !_savingPassword,
                    obscureText: _obscure,
                    style: const TextStyle(color: _text),
                    textInputAction: TextInputAction.next,
                    decoration: _decoration(
                      'Password saat ini',
                      Icons.lock_outline_rounded,
                    ).copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: _muted,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Password saat ini wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _newController,
                    enabled: !_savingPassword,
                    obscureText: _obscure,
                    style: const TextStyle(color: _text),
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Password baru', Icons.lock_reset_rounded),
                    validator: (v) => (v == null || v.length < 8)
                        ? 'Minimal 8 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirmController,
                    enabled: !_savingPassword,
                    obscureText: _obscure,
                    style: const TextStyle(color: _text),
                    decoration: _decoration(
                      'Konfirmasi password baru',
                      Icons.lock_reset_rounded,
                    ),
                    validator: (v) =>
                        v != _newController.text ? 'Password tidak sama' : null,
                  ),
                  const SizedBox(height: 18),
                  _button('Ganti Password', _savingPassword, _savePassword),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
