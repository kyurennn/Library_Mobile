import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/widgets/member_avatar.dart';
import 'package:library_mobile/data/services/auth_service.dart';

// Halaman ubah profil (foto, username, email) dan ganti password
class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key, this.pickPhoto});

  // Bisa diganti saat pengujian; bawaannya membuka galeri/kamera HP
  final Future<XFile?> Function(ImageSource source)? pickPhoto;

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

  // Sama dengan batas di server
  static const _maxPhotoBytes = 2 * 1024 * 1024;

  bool _savingPhoto = false;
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

  // Foto dikecilkan dan dikompres, jadi hasil kamera pun biasanya jauh di bawah 2 MB
  Future<XFile?> _pickFromDevice(ImageSource source) => ImagePicker().pickImage(
    source: source,
    maxWidth: 1024,
    maxHeight: 1024,
    imageQuality: 85,
  );

  Future<void> _changePhoto(ImageSource source) => _runPhoto(() async {
    final photo = await (widget.pickPhoto ?? _pickFromDevice)(source);
    if (photo == null) return null;
    final bytes = await photo.readAsBytes();
    if (bytes.length > _maxPhotoBytes) {
      throw const ApiException('Ukuran foto maksimal 2 MB.');
    }
    await _authService.uploadAvatar(bytes);
    return 'Foto profil berhasil diganti.';
  });

  Future<void> _deletePhoto() => _runPhoto(() async {
    await _authService.deleteAvatar();
    return 'Foto profil dihapus.';
  });

  // Mengembalikan pesan sukses, atau null kalau pengguna batal memilih
  Future<void> _runPhoto(Future<String?> Function() action) async {
    setState(() => _savingPhoto = true);
    try {
      final message = await action();
      if (mounted && message != null) _toast(message);
    } on ApiException catch (e) {
      if (!mounted) return;
      _toast(
        e.statusCode == 404
            ? 'Server belum diperbarui untuk fitur ini.'
            : e.message,
        error: true,
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      _toast(
        e.code.contains('access_denied')
            ? 'Izinkan akses kamera/galeri di pengaturan HP.'
            : 'Foto tidak bisa dibuka.',
        error: true,
      );
    } catch (_) {
      if (mounted) _toast('Gagal mengganti foto profil.', error: true);
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }

  Future<void> _showPhotoOptions(bool hasPhoto) async {
    FocusScope.of(context).unfocus();
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      backgroundColor: _card,
      builder: (sheet) {
        Widget option(
          IconData icon,
          String label,
          VoidCallback action, {
          Color color = _text,
        }) => ListTile(
          leading: Icon(icon, color: color),
          title: Text(label, style: TextStyle(color: color)),
          onTap: () => Navigator.pop(sheet, action),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                option(
                  Icons.photo_library_outlined,
                  'Pilih dari galeri',
                  () => _changePhoto(ImageSource.gallery),
                ),
                option(
                  Icons.photo_camera_outlined,
                  'Ambil foto',
                  () => _changePhoto(ImageSource.camera),
                ),
                if (hasPhoto)
                  option(
                    Icons.delete_outline_rounded,
                    'Hapus foto',
                    _deletePhoto,
                    color: AppColors.danger,
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (mounted) action?.call();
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

  Widget _buildPhoto(bool hasPhoto) {
    return Column(
      children: [
        SizedBox.square(
          dimension: 96,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const MemberAvatar(),
              if (_savingPhoto)
                const CircularProgressIndicator(color: _accent),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: _savingPhoto ? null : () => _showPhotoOptions(hasPhoto),
          style: TextButton.styleFrom(foregroundColor: _accent),
          icon: const Icon(Icons.photo_camera_outlined, size: 18),
          label: Text(_savingPhoto ? 'Menyimpan foto...' : 'Ganti foto'),
        ),
      ],
    );
  }

  Widget _buildForm(dynamic user) {
    final joined = user.joinedAt;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        children: [
          _buildPhoto((user.avatarUrl as String?)?.isNotEmpty ?? false),
          const SizedBox(height: 12),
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
