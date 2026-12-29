import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/core/utils/text_scale.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Bottom sheet untuk memilih dan mengembalikan buku yang sedang dipinjam
Future<void> showReturnBookSheet(BuildContext context) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _ReturnBookSheetContent(),
  );
}

class _ReturnBookSheetContent extends StatefulWidget {
  const _ReturnBookSheetContent();

  @override
  State<_ReturnBookSheetContent> createState() =>
      _ReturnBookSheetContentState();
}

class _ReturnBookSheetContentState extends State<_ReturnBookSheetContent> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _amber = AppColors.warning;
  static const Color _red = AppColors.danger;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  // Ditampilkan di dalam sheet karena SnackBar tertutup oleh sheet ini
  ActionResult? _result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogViewModel>().ensureLoaded();
    });
  }

  Future<void> _confirmReturn(CatalogViewModel vm, LoanModel loan) async {
    final title = loan.book?.title.orPlaceholder('Buku #${loan.bookId}') ??
        'Buku #${loan.bookId}';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        scrollable: true,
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

    if (confirmed != true || !mounted) return;
    setState(() => _result = null);
    final result = await vm.returnLoan(loan);
    if (mounted) setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final activeLoans = vm.activeLoans;
    final result = _result;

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
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Pengembalian Buku',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Segarkan daftar pinjaman',
                          onPressed: vm.isLoading ? null : () => vm.refresh(),
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: _cyan,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${activeLoans.length}/${CatalogViewModel.maxActiveLoans} buku sedang dipinjam aktif',
                      style: const TextStyle(color: _textGrey, fontSize: 12.5),
                    ),
                    const SizedBox(height: 14),
                    if (result != null) ...[
                      _buildResult(result),
                      const SizedBox(height: 14),
                    ],
                    if (activeLoans.isNotEmpty)
                      for (final loan in activeLoans) ...[
                        if (loan != activeLoans.first)
                          const SizedBox(height: 10),
                        _buildLoanCard(vm, loan),
                      ]
                    else if (vm.isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: CircularProgressIndicator(color: _cyan),
                        ),
                      )
                    else if (vm.errorMessage != null && !vm.isUsingFallback)
                      Text(
                        vm.errorMessage!,
                        style: const TextStyle(color: _textGrey),
                      )
                    else
                      _buildEmptyState(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(ActionResult result) {
    final (color, icon) = result.success
        ? (_green, Icons.check_circle_rounded)
        : result.requiresStaffDesk
            ? (_amber, Icons.info_rounded)
            : (_red, Icons.error_rounded);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              result.message,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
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
    );
  }

  Widget _buildLoanCard(CatalogViewModel vm, LoanModel loan) {
    final title =
        loan.book?.title.orPlaceholder('Buku #${loan.bookId}') ??
        'Buku #${loan.bookId}';
    final author = loan.book?.author.orPlaceholder() ?? '-';
    final cover =
        vm.findBookById(loan.bookId)?.resolvedCover ?? loan.book?.resolvedCover;
    final dueDate = loan.dueDate;

    final button = ElevatedButton(
      onPressed: vm.isSubmitting ? null : () => _confirmReturn(vm, loan),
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
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
    // Pada huruf besar tombolnya dipindah ke bawah supaya judul tetap terbaca
    final largeText = textScaleOf(context) > 1.3;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: loan.isOverdue ? _red.withValues(alpha: 0.5) : _cardBorder,
        ),
      ),
      child: Row(
        children: [
          if (cover != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(width: 42, height: 62, child: BookCover(cover)),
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
                  style: const TextStyle(color: _textGrey, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(
                  loan.isOverdue
                      ? 'Terlambat ${loan.lateDays} hari · Denda ${AppFormatters.formatCurrency(loan.fineEstimate)}'
                      : 'Jatuh tempo: ${dueDate == null ? loan.dueAt : AppFormatters.formatDate(dueDate)}',
                  style: TextStyle(
                    color: loan.isOverdue ? _red : _amber,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (largeText) ...[const SizedBox(height: 8), button],
              ],
            ),
          ),
          if (!largeText) ...[const SizedBox(width: 10), button],
        ],
      ),
    );
  }
}
