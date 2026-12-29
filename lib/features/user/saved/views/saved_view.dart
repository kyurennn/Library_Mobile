import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:provider/provider.dart';

// Halaman Tersimpan (SavedView)
class SavedView extends StatefulWidget {
  final VoidCallback? onBackToHome;

  const SavedView({super.key, this.onBackToHome});

  @override
  State<SavedView> createState() => _SavedViewState();
}

class _SavedViewState extends State<SavedView> {
  // Skema warna Soft Daylight Academic
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _accent = AppColors.accent;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _subGrey = AppColors.textMuted;

  // Controller untuk fitur pencarian judul buku
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';

  final _library = MemberLibrary.instance;

  @override
  void initState() {
    super.initState();
    _library.loadSaved();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _removeBook(BookModel book) async {
    try {
      await _library.setSaved(book, false);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('${book.title} dihapus dari tersimpan'),
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Urungkan',
              textColor: _cyan,
              onPressed: () async {
                if (!mounted) return;
                try {
                  await _library.setSaved(book, true);
                } catch (_) {
                  _showError();
                }
              },
            ),
          ),
        );
    } catch (_) {
      _showError();
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Perubahan buku tersimpan gagal disimpan.')),
    );
  }

  // Sebagai tab di MainView tidak ada halaman yang bisa di-pop
  void _navigateBack() {
    if (widget.onBackToHome != null) {
      widget.onBackToHome!();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.main);
    }
  }

  // Navigasi ke halaman detail buku
  void _openDetail(BookModel book) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailView(bookModel: book)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogViewModel>();

    return Scaffold(
      backgroundColor: _bg,
      appBar: _buildAppBar(),
      body: ListenableBuilder(
        listenable: _library,
        builder: (context, _) {
          if (_library.savedError != null) {
            return Center(
              child: TextButton.icon(
                icon: const Icon(Icons.refresh),
                label: Text('${_library.savedError} Coba lagi'),
                onPressed: _library.loadSaved,
              ),
            );
          }
          if (!_library.savedLoaded) {
            return const Center(child: CircularProgressIndicator());
          }
          final query = _searchQuery.trim().toLowerCase();
          // Stok diambil dari katalog karena daftar tersimpan jarang dimuat ulang
          final books = _library.saved
              .where((book) => book.title.toLowerCase().contains(query))
              .map((book) => catalog.findBookById(book.id) ?? book)
              .toList();
          return RefreshIndicator(
            onRefresh: _library.loadSaved,
            child: books.isEmpty
                ? CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: books.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) =>
                        _buildBookCard(books[index]),
                  ),
          );
        },
      ),
    );
  }

  // Header / AppBar dengan tombol kembali, judul, pencarian, dan menu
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
            hintText: 'Cari judul buku...',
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
        tooltip: 'Kembali ke Beranda',
        onPressed: _navigateBack,
      ),
      titleSpacing: 0,
      title: const Text(
        'Tersimpan',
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

  // Tampilan ketika daftar buku kosong
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bookmark_remove_rounded,
              size: 64,
              color: _subGrey.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Buku tidak ditemukan'
                  : 'Belum ada buku tersimpan',
              style: const TextStyle(
                color: _textGrey,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Kartu buku horizontal
  Widget _buildBookCard(BookModel book) {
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
          // Detail buku di sebelah kanan
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kategori
                Text(
                  book.categoryName.toUpperCase(),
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
                // Penulis
                Text(
                  book.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _textGrey, fontSize: 12.5),
                ),
                const SizedBox(height: 4),
                // Tahun terbit dan stok dari katalog
                Text(
                  '${book.publishYear} · ${book.availableCopies} tersedia',
                  style: const TextStyle(color: _subGrey, fontSize: 11.5),
                ),
                const SizedBox(height: 10),
                // Baris aksi: tombol "Lihat buku" dan icon bookmark
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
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
                                    'Lihat buku',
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
                      IconButton(
                        icon: const Icon(
                          Icons.bookmark_rounded,
                          color: _cyan,
                          size: 24,
                        ),
                        splashRadius: 20,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Hapus dari tersimpan',
                        onPressed: _library.updating(book.id)
                            ? null
                            : () => _removeBook(book),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCover(BookModel book) =>
      BookCover(book.resolvedCover, placeholder: _buildPlaceholder());

  // Placeholder sederhana jika file asset cover belum tersedia
  Widget _buildPlaceholder() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              color: _textGrey,
              size: 24,
            ),
            SizedBox(height: 6),
            Text(
              'Cover belum\ntersedia',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textGrey,
                fontSize: 10,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
