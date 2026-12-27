import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';

class BookCover extends StatelessWidget {
  const BookCover(this.source, {super.key, this.placeholder});

  final String? source;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final cover = source;
    final fallback =
        placeholder ??
        const ColoredBox(
          color: AppColors.subtle,
          child: Icon(Icons.menu_book_rounded, color: AppColors.primary),
        );
    if (cover == null || cover.isEmpty) return fallback;

    // Gambar The Art of War berbentuk persegi dengan latar hitam.
    final square = cover.endsWith('/ARW.jpg');
    return ColoredBox(
      color: square ? Colors.black : AppColors.subtleAlt,
      child: Image(
        image: cover.startsWith('http')
            ? NetworkImage(cover)
            : AssetImage(cover),
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
