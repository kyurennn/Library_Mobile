import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';

// Palet warna halaman autentikasi (Soft Daylight Academic)
class AuthPalette {
  AuthPalette._();

  static const Color bg = AppColors.bg;
  static const Color card = AppColors.card;
  static const Color border = AppColors.border;
  static const Color cyan = AppColors.primary;
  static const Color accent = AppColors.accent;
  static const Color text = AppColors.textPrimary;
  static const Color grey = AppColors.textSecondary;
  static const Color subGrey = AppColors.textMuted;
  static const Color red = AppColors.danger;
}

// Kolom isian dengan label di atas, dipakai di Login, Register, dan Edit Profil
class AuthTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;

  const AuthTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.hint,
    this.obscure = false,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onSubmitted,
    this.autofillHints,
    this.enabled = true,
  });

  OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AuthPalette.text,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          enabled: enabled,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          cursorColor: AuthPalette.cyan,
          style: const TextStyle(color: AuthPalette.text, fontSize: 14.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AuthPalette.subGrey, fontSize: 14),
            prefixIcon: Icon(icon, color: AuthPalette.grey, size: 20),
            suffixIcon: suffix,
            filled: true,
            fillColor: AuthPalette.card,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: _border(AuthPalette.border),
            enabledBorder: _border(AuthPalette.border),
            disabledBorder: _border(AuthPalette.border),
            focusedBorder: _border(AuthPalette.cyan, width: 1.6),
            errorBorder: _border(AuthPalette.red),
            focusedErrorBorder: _border(AuthPalette.red, width: 1.6),
            errorStyle: const TextStyle(color: AuthPalette.red, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
