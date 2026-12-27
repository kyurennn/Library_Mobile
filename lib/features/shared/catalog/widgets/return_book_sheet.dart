import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Bottom sheet untuk memilih dan mengembalikan buku yang sedang dipinjam
Future<void> showReturnBookSheet(BuildContext context) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final vm = context.read<CatalogViewModel>();
  await vm.ensureLoaded();
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _ReturnBookSheetContent(),
  );
}

class _ReturnBookSheetContent extends StatelessWidget {
  const _ReturnBookSheetContent();

  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _amber = AppColors.warning;
  static const Color _red = AppColors.danger;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  Future<void> _confirmReturn(
    BuildContext context,
    CatalogViewModel vm,
    LoanModel loan,
  ) async {
    final title = loan.book?.title.orPlaceholder('Buku #${loan.bookId}') ??
        'Buku #${loan.bookId}';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        title: Text(
          vm.isUsingFallback ? 'Simulasi pengembalian offline' : 'Kembalikan Buku?',
          style: const TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Ajukan pengembalian untuk "$title" (ID Pinjam #${loan.id})?'
          '${loan.fineEstimate > 0 ? '\n\nEstimasi denda keterlambatan: ${AppFormatters.formatCurrency(loan.fineEstimate)}.' : ''}',
          style: const TextStyle(color: _textGrey, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal', style: TextStyle(color: _textGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Kembalikan',
              style: TextStyle(color: _cyan, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final result = await vm.returnLoan(loan);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success
            ? _green
            : result.requiresStaffDesk
                ? _amber
                : _red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final activeLoans = vm.activeLoans;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          BottomPadding.of(context, minimum: 20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Pengembalian Buku',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  tooltip: 'Segarkan daftar pinjaman',
                  onPressed: vm.isLoading ? null : () => vm.refresh(),
                  icon: const Icon(Icons.refresh_rounded, color: _cyan, size: 20),
                ),
              ],
            ),
            Text(
              '${activeLoans.length}/${CatalogViewModel.maxActiveLoans} buku sedang dipinjam aktif',
              style: const TextStyle(color: _textGrey, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            if (vm.isLoading && activeLoans.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator(color: _cyan)),
              )
            else if (vm.errorMessage != null && activeLoans.isEmpty)
              Text(vm.errorMessage!, style: const TextStyle(color: _textGrey))
            else if (activeLoans.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cardBorder),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.task_alt_rounded, color: _green, size: 42),
                    SizedBox(height: 10),
                    Text(
                      'Tidak ada pinjaman aktif',
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Kamu sedang tidak meminjam buku apa pun saat ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _textGrey, fontSize: 12.5),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: activeLoans.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final loan = activeLoans[index];
                    final title = loan.book?.title
                            .orPlaceholder('Buku #${loan.bookId}') ??
                        'Buku #${loan.bookId}';
                    final author = loan.book?.author.orPlaceholder() ?? '-';
                    final cover = vm.findBookById(loan.bookId)?.resolvedCover ??
                        loan.book?.resolvedCover;

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: loan.isOverdue
                              ? _red.withValues(alpha: 0.5)
                              : _cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (cover != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: SizedBox(
                                width: 42,
                                height: 62,
                                child: BookCover(cover),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _textGrey,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  loan.isOverdue
                                      ? 'Terlambat ${loan.lateDays} hari · Denda ${AppFormatters.formatCurrency(loan.fineEstimate)}'
                                        : 'Jatuh tempo: ${loan.dueAt}',
                                  style: TextStyle(
                                    color: loan.isOverdue ? _red : _amber,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: vm.isSubmitting
                                ? null
                                : () => _confirmReturn(context, vm, loan),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _cyan,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Kembalikan',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
