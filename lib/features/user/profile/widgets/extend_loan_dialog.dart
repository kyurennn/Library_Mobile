import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

Future<void> confirmExtendLoan(BuildContext context, BorrowingItem item) async {
  final vm = context.read<CatalogViewModel>();
  if (!vm.canExtend(item)) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.card,
      title: Text(
        vm.isUsingFallback
            ? 'Simulasi perpanjangan offline'
            : 'Perpanjang Peminjaman',
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        'Perpanjang "${item.title}" selama ${BorrowingItem.extendDays} hari?\n\n'
        'Batas kembali baru: ${AppFormatters.formatDate(item.extendedDueDate)}',
        style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text(
            'Batal',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Perpanjang'),
        ),
      ],
    ),
  );
  if (!context.mounted || confirmed != true) return;
  final result = await vm.extendLoan(item);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(result.message)));
}
