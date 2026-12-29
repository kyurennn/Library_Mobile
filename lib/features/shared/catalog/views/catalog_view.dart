import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/core/utils/text_scale.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:provider/provider.dart';

// Halaman jelajah dan pencarian katalog buku
class CatalogView extends StatefulWidget {
  final VoidCallback? onBackToHome;
  final String? initialQuery;

  const CatalogView({super.key, this.onBackToHome, this.initialQuery});

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _amber = AppColors.warning;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _subGrey = AppColors.textMuted;
  static const Color _availCyan = AppColors.success;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final CatalogViewModel _vm;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _vm = context.read<CatalogViewModel>()..addListener(_syncSearchBox);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _vm.ensureLoaded();
      final q = widget.initialQuery?.trim();
      if (q != null && q.isNotEmpty) _vm.setSearchQuery(q);
      _syncSearchBox();
    });
  }

  // Kata kunci juga bisa datang dari Beranda, jadi kotaknya harus ikut berubah
  void _syncSearchBox() {
    final query = _vm.searchQuery;
    if (_searchController.text == query) return;
    _searchController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
  }

  @override
  void dispose() {
    _vm.removeListener(_syncSearchBox);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _navigateBackToHome() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.onBackToHome != null) {
      widget.onBackToHome!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.main);
    }
  }

  void _openDetail(BookModel book) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailView(bookModel: book)),
    );
  }

  void _showFilterSheet(CatalogViewModel vm) {
    FocusManager.instance.primaryFocus?.unfocus();
    var onlyAvailable = vm.onlyAvailable;
    var selectedSort = vm.selectedSort;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                BottomPadding.of(sheetContext, minimum: 20),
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
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter & Urutkan',
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            onlyAvailable = false;
                            selectedSort = CatalogViewModel.sortOptions.first;
                          });
                        },
                        child: const Text(
                          'Reset',
                          style: TextStyle(color: _cyan, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: _bg,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: _cardBorder),
                    ),
                    child: SwitchListTile(
                      value: onlyAvailable,
                      onChanged: (val) =>
                          setSheetState(() => onlyAvailable = val),
                      activeThumbColor: _cyan,
                      title: const Text(
                        'Hanya buku tersedia',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Sembunyikan buku yang stoknya sedang habis',
                        style: TextStyle(color: _textGrey, fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Urutkan koleksi',
                    style: TextStyle(
                      color: _textGrey,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CatalogViewModel.sortOptions.map((option) {
                      final active = selectedSort == option;
                      return ChoiceChip(
                        label: Text(option),
                        selected: active,
                        onSelected: (_) =>
                            setSheetState(() => selectedSort = option),
                        selectedColor: _cyan,
                        backgroundColor: _bg,
                        side: BorderSide(color: active ? _cyan : _cardBorder),
                        labelStyle: TextStyle(
                          color: active ? Colors.white : _textPrimary,
                          fontWeight:
                              active ? FontWeight.bold : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () {
                        vm.setOnlyAvailable(onlyAvailable);
                        vm.setSort(selectedSort);
                        Navigator.pop(sheetContext);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _cyan,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Terapkan Filter',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final allFiltered = vm.filteredBooks;
    final hasActiveSearchOrFilter =
        vm.searchQuery.trim().isNotEmpty ||
        vm.selectedCategory != 'Semua' ||
        vm.onlyAvailable;
    final displayedBooks =
        (_showAll || hasActiveSearchOrFilter || allFiltered.length <= 6)
            ? allFiltered
            : allFiltered.take(6).toList();

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: _textPrimary, size: 24),
            tooltip: 'Kembali ke Beranda',
            onPressed: _navigateBackToHome,
          ),
          titleSpacing: 0,
          title: const Text(
            'Katalog Buku',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Muat ulang katalog',
              icon: const Icon(Icons.refresh_rounded, color: _textPrimary, size: 22),
              onPressed: vm.isLoading ? null : () => vm.refresh(),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: RefreshIndicator(
          color: _cyan,
          backgroundColor: _cardBg,
          onRefresh: vm.refresh,
          child: Scrollbar(
            controller: _scrollController,
            child: SingleChildScrollView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        const Text(
                          'Temukan bacaanmu',
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Cari berdasarkan judul, penulis, kategori, atau ISBN.',
                          style: TextStyle(color: _textGrey, fontSize: 13.5),
                        ),
                        const SizedBox(height: 16),
                        _buildSearchBar(vm),
                        if (vm.isUsingFallback)
                          const Text(CatalogViewModel.offlineMessage, style: TextStyle(color: _amber)),
                        if (vm.errorMessage != null && !vm.isUsingFallback) ...[
                          const SizedBox(height: 12),
                          _buildOfflineBanner(vm),
                        ],
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                  // Chip kategori dibuat penuh tepi ke tepi agar tidak terpotong padding
                  _buildCategoryChips(vm),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (vm.isLoading && vm.books.isEmpty) ...[
                          const SizedBox(height: 48),
                          const Center(
                            child: Column(
                              children: [
                                CircularProgressIndicator(color: _cyan),
                                SizedBox(height: 14),
                                Text(
                                  'Memuat koleksi perpustakaan...',
                                  style: TextStyle(
                                    color: _textGrey,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 48),
                        ] else ...[
                          if (!hasActiveSearchOrFilter &&
                              vm.featuredBook != null) ...[
                            const SizedBox(height: 24),
                            _buildFeaturedSection(vm.featuredBook!),
                          ],
                          const SizedBox(height: 24),
                          _buildCollectionHeader(vm, allFiltered.length),
                          const SizedBox(height: 16),
                          if (displayedBooks.isEmpty)
                            _buildEmptyState(vm)
                          else ...[
                            _buildGrid(displayedBooks),
                            if (!_showAll &&
                                allFiltered.length > 6 &&
                                !hasActiveSearchOrFilter) ...[
                              const SizedBox(height: 20),
                              _buildShowMoreButton(allFiltered.length),
                            ],
                          ],
                        ],
                        const BottomPadding(minimum: 28),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineBanner(CatalogViewModel vm) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: _amber, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              vm.errorMessage!,
              style: const TextStyle(color: _textPrimary, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: vm.isLoading ? null : () => vm.refresh(),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Coba Lagi',
              style: TextStyle(
                color: _amber,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(CatalogViewModel vm) {
    final filterCount = vm.activeFilterCount;

    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _cardBorder),
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: _textPrimary, fontSize: 14),
        cursorColor: _cyan,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        onChanged: vm.setSearchQuery,
        onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        decoration: InputDecoration(
          filled: false,
          hintText: 'Cari judul, penulis, atau ISBN',
          hintStyle: const TextStyle(color: _subGrey, fontSize: 13.5),
          prefixIcon: const Icon(Icons.search, color: _subGrey, size: 22),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (vm.searchQuery.isNotEmpty)
                IconButton(
                  tooltip: 'Hapus pencarian',
                  icon: const Icon(Icons.clear, color: _textGrey, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    vm.setSearchQuery('');
                  },
                ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    tooltip: 'Filter & Urutkan',
                    icon: const Icon(Icons.tune_rounded, color: _cyan, size: 20),
                    onPressed: () => _showFilterSheet(vm),
                  ),
                  if (filterCount > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: _amber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(CatalogViewModel vm) {
    final labels = vm.categoryLabels;
    return SizedBox(
      height: 20 + 18 * textScaleOf(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, index) {
          final category = labels[index];
          final isSelected = vm.selectedCategory == category;
          return InkWell(
            onTap: () => vm.setCategory(category),
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? _cyan : _cardBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: isSelected ? _cyan : _cardBorder),
              ),
              child: Text(
                category,
                style: TextStyle(
                  color: isSelected ? Colors.white : _textGrey,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFeaturedSection(BookModel book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilihan pustakawan',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 95,
                  height: 138,
                  child: _buildCover(book),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (book.genre.isUsable ? book.genre! : book.categoryName)
                          .toUpperCase(),
                      style: const TextStyle(
                        color: _cyan,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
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
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _textGrey, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${book.publishYear} · ${book.isAvailable ? 'Tersedia ${book.availableCopies}/${book.totalCopies}' : 'Stok habis'}',
                      style: TextStyle(
                        color: book.isAvailable ? _green : _amber,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => _openDetail(book),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCollectionHeader(CatalogViewModel vm, int totalCount) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 8,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Jelajahi koleksi',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$totalCount buku ditemukan${vm.onlyAvailable ? ' (tersedia)' : ''}',
                style: const TextStyle(color: _textGrey, fontSize: 12),
              ),
            ],
          ),
          PopupMenuButton<String>(
            initialValue: vm.selectedSort,
            onSelected: vm.setSort,
            color: _cardBg,
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: _cardBorder),
            ),
            offset: const Offset(0, 32),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    vm.selectedSort,
                    style: const TextStyle(
                      color: _textGrey,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _textGrey,
                    size: 18,
                  ),
                ],
              ),
            ),
            itemBuilder: (_) => CatalogViewModel.sortOptions
                .map((label) => _buildSortItem(vm, label))
                .toList(),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _buildSortItem(CatalogViewModel vm, String label) {
    final isSelected = vm.selectedSort == label;
    return PopupMenuItem<String>(
      value: label,
      height: 40,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isSelected ? _cyan : _textPrimary,
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          if (isSelected)
            const Icon(Icons.check_rounded, color: _cyan, size: 16),
        ],
      ),
    );
  }

  Widget _buildGrid(List<BookModel> books) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: books.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 18,
        // Kartu ikut memanjang saat teks dibesarkan supaya sampul tidak terjepit
        childAspectRatio: 0.56 / (0.75 + 0.25 * textScaleOf(context)),
      ),
      itemBuilder: (_, index) => _buildBookCard(books[index]),
    );
  }

  Widget _buildBookCard(BookModel book) {
    final availText = book.isAvailable
        ? '• ${book.availableCopies}/${book.totalCopies} tersedia'
        : '• Sedang dipinjam semua';

    return InkWell(
      onTap: () => _openDetail(book),
      borderRadius: BorderRadius.circular(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: double.infinity,
                child: _buildCover(book),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _textGrey, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            '${book.categoryName} · ${book.publishYear}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _subGrey, fontSize: 11),
          ),
          const SizedBox(height: 3),
          Text(
            availText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: book.isAvailable ? _availCyan : _amber,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCover(BookModel book) {
    return BookCover(book.resolvedCover, placeholder: _buildPlaceholder(book));
  }

  // Pengganti gambar sampul. Judulnya sudah tampil di kartu, jadi teks di sini
  // tidak ikut dibesarkan supaya tetap muat
  Widget _buildPlaceholder(BookModel book) {
    return MediaQuery.withNoTextScaling(
      child: Container(
        color: AppColors.subtle,
        padding: const EdgeInsets.all(10),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_stories_rounded, color: _cyan, size: 32),
              const SizedBox(height: 8),
              Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                book.categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textGrey, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShowMoreButton(int totalCount) {
    return InkWell(
      onTap: () => setState(() => _showAll = true),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _cardBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                'Tampilkan semua ($totalCount buku)',
                style: const TextStyle(
                  color: _textGrey,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: _textGrey,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(CatalogViewModel vm) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const Icon(Icons.search_off_rounded, color: _textGrey, size: 54),
            const SizedBox(height: 14),
            const Text(
              'Buku tidak ditemukan',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Coba cari judul, penulis, atau ISBN lain, atau reset filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textGrey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _cyan,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                _searchController.clear();
                vm.resetFilters();
              },
              child: const Text(
                'Reset Pencarian',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
