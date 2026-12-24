import 'package:flutter/material.dart';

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
          color: Color(0xFF1E2D4A),
          child: Icon(Icons.menu_book_rounded, color: Colors.white70),
        );
    if (cover == null || cover.isEmpty) return fallback;

    // Gambar The Art of War berbentuk persegi dengan latar hitam.
    final square = cover.endsWith('/ARW.jpg');
    return ColoredBox(
      color: square ? Colors.black : const Color(0xFF131D33),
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
