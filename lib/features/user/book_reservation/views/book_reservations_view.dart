import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

class BookReservationsView extends StatefulWidget {
  const BookReservationsView({super.key});

  @override
  State<BookReservationsView> createState() => _BookReservationsViewState();
}

class _BookReservationsViewState extends State<BookReservationsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogViewModel>().refresh();
    });
  }

  static const _bg = AppColors.bg;
  static const _card = AppColors.card;
  static const _border = AppColors.border;
  static const _cyan = AppColors.primary;
  static const _red = AppColors.danger;
  static const _text = AppColors.textPrimary;
  static const _muted = AppColors.textSecondary;

  // Memakai context halaman, karena kartu antreannya diganti saat daftar dimuat
  // ulang sehingga pesan hasilnya tidak sempat tampil
  Future<void> _confirmCancel(BookReservation reservation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        scrollable: true,
        title: const Text(
          'Batalkan reservasi?',
          style: TextStyle(color: _text, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Kamu akan keluar dari antrean buku "${reservation.book.title}".',
          style: const TextStyle(color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Kembali',
              style: TextStyle(color: _muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, batalkan', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final result = await context.read<CatalogViewModel>().cancelReservation(
      reservation.id,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final reservations = vm.myReservations;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text(
          'Reservasi Buku',
          style: TextStyle(color: _text, fontWeight: FontWeight.bold),
        ),
        backgroundColor: _bg,
        foregroundColor: _text,
        actions: [
          IconButton(
            tooltip: 'Segarkan reservasi',
            onPressed: vm.isLoading || vm.isSubmitting ? null : vm.refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: vm.isLoading
            ? const Center(child: CircularProgressIndicator(color: _cyan))
            : vm.reservationError != null || vm.errorMessage != null || !vm.hasLoaded
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    vm.reservationError ??
                        vm.errorMessage ??
                        'Muat ulang reservasi.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted),
                  ),
                ),
              )
            : reservations.isEmpty
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.bookmark_border_rounded,
                        color: _cyan,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Belum ada reservasi buku',
                        style: TextStyle(
                          color: _text,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Pilih buku yang stoknya habis di katalog, lalu ketuk Reservasi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () =>
                            Navigator.pushNamed(context, AppRoutes.catalog),
                        child: const Text('Buka Katalog'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: reservations.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final reservation = reservations[index];
                  final book =
                      vm.findBookById(reservation.book.id) ?? reservation.book;
                  return Material(
                    color: _card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: _border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: SizedBox(
                              width: 38,
                              height: 56,
                              child: BookCover(book.resolvedCover),
                            ),
                          ),
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.detail,
                            arguments: book,
                          ),
                          title: Text(
                            book.title,
                            style: const TextStyle(
                              color: _text,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${book.author}\nDireservasi ${AppFormatters.formatDate(reservation.createdAt)}',
                            style: const TextStyle(
                              color: _muted,
                              height: 1.5,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            color: _muted,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            reservation.canBorrow(book)
                                ? 'Nomor antrean ${reservation.position} · Buku tersedia untukmu'
                                : 'Nomor antrean ${reservation.position} · Menunggu buku',
                            style: const TextStyle(color: _cyan, fontSize: 13),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: vm.isSubmitting
                                ? null
                                : () => _confirmCancel(reservation),
                            child: const Text(
                              'Batalkan Reservasi',
                              style: TextStyle(color: _red),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
