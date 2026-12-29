import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';

// Halaman Riwayat Baca (Reading History Page)
class ReadingHistoryView extends StatefulWidget {
  const ReadingHistoryView({super.key});

  @override
  State<ReadingHistoryView> createState() => _ReadingHistoryViewState();
}

class _ReadingHistoryViewState extends State<ReadingHistoryView> {
  // Skema warna Soft Daylight Academic
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _accent = AppColors.accent;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _subGrey = AppColors.textMuted;

  // Controller untuk fitur pencarian judul / penulis buku
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogViewModel>().refresh();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Filter daftar riwayat berdasarkan kata kunci pencarian
  List<BorrowingItem> _filteredBooks(List<BorrowingItem> books) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return books;
    }
    return books.where((book) {
      return book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query);
    }).toList();
  }

  // Navigasi ke halaman detail buku saat tombol "Detail Buku" ditekan
  void _openDetail(BorrowingItem book) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailView(book: book.toSampleModel())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final books = _filteredBooks(vm.readingHistory);

    return Scaffold(
      backgroundColor: _bg,
      appBar: _buildAppBar(),
      body: vm.isLoading
          ? const Center(child: CircularProgressIndicator())
          : (!vm.hasLoaded || (!vm.isUsingFallback && vm.errorMessage != null))
          ? Center(
              child: FilledButton.icon(
                onPressed: vm.refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Muat ulang riwayat'),
              ),
            )
          : books.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              itemCount: books.length + (!_isSearching ? 1 : 0),
              itemBuilder: (context, index) {
                // Header ringkasan aktivitas membaca (jika tidak sedang mencari)
                if (!_isSearching && index == 0) {
                  return _buildSummaryHeader(vm.finishedTitleCount);
                }
                final bookIndex = !_isSearching ? index - 1 : index;
                final book = books[bookIndex];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14.0),
                  child: _buildBookCard(book),
                );
              },
            ),
    );
  }

  // Header / AppBar dengan tombol kembali, judul "Riwayat Baca", dan pencarian
  PreferredSizeWidget _buildAppBar() {
    if (_isSearching) {
      return AppBar(
        backgroundColor: _bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _textPrimary),
          onPressed: () {
            setState(() {
              _isSearching = false;
              _searchQuery = '';
              _searchController.clear();
            });
          },
        ),
        titleSpacing: 0,
        title: TextField(
          controller: _searchController,
          autofocus: true,
          style: const TextStyle(color: _textPrimary, fontSize: 16),
          cursorColor: _cyan,
          decoration: const InputDecoration(
            hintText: 'Cari riwayat baca...',
            hintStyle: TextStyle(color: _textGrey, fontSize: 14),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
          },
        ),
        actions: [
          if (_searchQuery.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear, color: _textGrey, size: 22),
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                });
              },
            ),
          const SizedBox(width: 4),
        ],
      );
    }

    return AppBar(
      backgroundColor: _bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: _textPrimary),
        onPressed: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        },
      ),
      titleSpacing: 0,
      title: const Text(
        'Riwayat Baca',
        style: TextStyle(
          color: _textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.search, color: _textGrey, size: 24),
          onPressed: () {
            setState(() {
              _isSearching = true;
            });
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  // Ringkasan aktivitas membaca pengguna
  Widget _buildSummaryHeader(int totalCount) {
    return Padding(
      padding: const EdgeInsets.only(top: 4.0, bottom: 14.0),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          const Text(
            'Aktivitas Membaca',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '$totalCount judul selesai',
            style: const TextStyle(
              color: _cyan,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Tampilan ketika daftar riwayat kosong
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.menu_book_rounded,
              size: 64,
              color: _subGrey.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Buku tidak ditemukan'
                  : 'Belum Ada Riwayat Baca',
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Coba gunakan kata kunci pencarian yang lain.'
                  : 'Buku yang sudah kamu kembalikan akan muncul di sini.',
              style: const TextStyle(color: _textGrey, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Kartu buku riwayat baca horizontal sesuai screenshot referensi
  Widget _buildBookCard(BorrowingItem book) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cover buku
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 90, height: 132, child: _buildCover(book)),
          ),
          const SizedBox(width: 14),
          // Detail informasi buku
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kategori
                Text(
                  book.category.toUpperCase(),
                  style: const TextStyle(
                    color: _accent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                // Judul buku
                Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                // Nama penulis
                Text(
                  book.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _textGrey, fontSize: 12.5),
                ),
                const SizedBox(height: 4),
                // Tanggal pinjam dan kembali dari transaksi.
                Text(
                  'Dipinjam ${AppFormatters.formatDate(book.borrowDate)}',
                  style: const TextStyle(color: _subGrey, fontSize: 11.5),
                ),
                const SizedBox(height: 4),
                // Status dan tanggal selesai membaca
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                      size: 13,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Selesai: ${AppFormatters.formatDate(book.returnDate!)}',
                        style: const TextStyle(color: _textGrey, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Tombol "Detail Buku ->"
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _openDetail(book),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _cyan,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Detail Buku',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCover(BorrowingItem book) => BookCover(book.coverAsset);
}
