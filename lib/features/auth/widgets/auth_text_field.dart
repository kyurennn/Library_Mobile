import 'package:flutter/material.dart';

// Palet warna halaman autentikasi (sama dengan halaman Home/Katalog)
class AuthPalette {
  AuthPalette._();

  static const Color bg = Color(0xFF0B132B);
  static const Color card = Color(0xFF131D33);
  static const Color border = Color(0xFF1E2D4A);
  static const Color cyan = Color(0xFF00A8E8);
  static const Color grey = Color(0xFF8E9BAE);
  static const Color subGrey = Color(0xFF64748B);
  static const Color red = Color(0xFFF87171);
}

// Kolom isian bergaya gelap dengan label di atas, dipakai Login, Register, dan Edit Profil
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
            color: Colors.white,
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
          style: const TextStyle(color: Colors.white, fontSize: 14.5),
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
