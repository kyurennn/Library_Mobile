import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';

// Tab kategori ruangan yang bisa digeser horizontal
class CategoryTabs extends StatelessWidget {
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onChanged;

  const CategoryTabs({
    super.key,
    required this.categories,
    required this.selected,
    required this.onChanged,
  });

  static const Color _primary = AppColors.primary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _border = AppColors.border;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _border, width: 1)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: categories.map((c) {
            final isSelected = c == selected;
            return InkWell(
              onTap: () => onChanged(c),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isSelected ? _primary : Colors.transparent,
                      width: 2.2,
                    ),
                  ),
                ),
                child: Text(
                  c,
                  style: TextStyle(
                    color: isSelected ? _primary : _textGrey,
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
