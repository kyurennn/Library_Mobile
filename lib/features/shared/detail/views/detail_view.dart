import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/ebook/views/ebook_reader_view.dart';
import 'package:provider/provider.dart';

// Halaman detail buku beserta info stok dan aksi peminjaman
class DetailView extends StatefulWidget {
  final BookModel? bookModel;
  // Masih diterima supaya kompatibel dengan halaman lama yang mengirim SampleModel
  final SampleModel? book;
  final Widget Function(BookModel book)? ebookReaderBuilder;

  const DetailView({
    super.key,
    this.bookModel,
    this.book,
    this.ebookReaderBuilder,
  });

  @override
  State<DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<DetailView> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _amber = AppColors.warning;
  static const Color _red = AppColors.danger;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _subGrey = AppColors.textMuted;
  static const Color _chipBg = AppColors.subtle;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSearching = false;
  BookModel? _freshDetail;

  BookModel? get _initialBook => widget.bookModel ??
      (widget.book == null ? null : BookModel.fromSampleModel(widget.book!));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = context.read<CatalogViewModel>();
      final id = _initialBook?.id;
      final library = MemberLibrary.instance;
      if (!library.savedLoaded) library.loadSaved();
      if (id != null && id > 0) {
        final fresh = await vm.refreshBookDetail(id);
        if (mounted && fresh != null) {
          setState(() => _freshDetail = fresh);
        }
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatPublishedDate(BookModel book) {
    if (book.publishedAt.isUsable) {
      final parsed = DateTime.tryParse(book.publishedAt!);
      if (parsed != null) return AppFormatters.formatDate(parsed);
      return book.publishedAt!;
    }
    return book.publishYear.toString();
  }

  void _submitSearch(String value) {
    final query = value.trim();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isSearching = false;
      _searchController.clear();
    });
    context.read<CatalogViewModel>().setSearchQuery(query);
    Navigator.of(context).pushNamed(AppRoutes.catalog);
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? _red : _green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Lembar konfirmasi pinjam dengan pilihan durasi dari server
  void _showBorrowSheet(BookModel book, CatalogViewModel vm) {
    FocusManager.instance.primaryFocus?.unfocus();
    final rules = vm.rules;
    if (rules == null) return;
    int selectedDays = rules.defaultDuration;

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
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final dueDate = today.add(Duration(days: selectedDays));
            final isBusy = sheetContext.watch<CatalogViewModel>().isSubmitting;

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
                  const Text(
                    'Ajukan Peminjaman Buku',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${book.title} · ${book.author}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _textGrey, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Column(
                      children: [
                        if (vm.isUsingFallback) ...[
                          _sheetInfoRow('Mode offline', 'Simulasi peminjaman'),
                          const SizedBox(height: 8),
                        ] else if (AuthSession.instance.currentUser case final user?) ...[
                          _sheetInfoRow('Peminjam', user.name),
                          const SizedBox(height: 8),
                        ],
                        _sheetInfoRow(
                          'Stok tersedia',
                          '${book.availableCopies} dari ${book.totalCopies} buku',
                          valueColor: _green,
                        ),
                        const SizedBox(height: 8),
                        _sheetInfoRow(
                          'Kuota pinjaman kamu',
                          '${vm.activeLoanCount}/${vm.maxActiveLoans} aktif',
                        ),
                        const SizedBox(height: 8),
                        _sheetInfoRow(
                          'Perkiraan jatuh tempo',
                          AppFormatters.formatDate(dueDate),
                          valueColor: _cyan,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Pilih lama peminjaman',
                    style: TextStyle(
                      color: _textGrey,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: rules.durations.map((days) {
                      final active = selectedDays == days;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: days == rules.durations.last
                                ? 0
                                : 8,
                          ),
                          child: InkWell(
                            onTap: isBusy
                                ? null
                                : () =>
                                    setSheetState(() => selectedDays = days),
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.subtle
                                    : _bg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active ? _cyan : _cardBorder,
                                  width: active ? 1.5 : 1,
                                ),
                              ),
                              child: Text(
                                '$days hari',
                                style: TextStyle(
                                  color: active ? _cyan : _textPrimary,
                                  fontWeight: active
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Keterlambatan pengembalian dikenakan denda ${AppFormatters.formatCurrency(rules.finePerDay)}/hari.',
                    style: const TextStyle(color: _subGrey, fontSize: 11.5),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              isBusy ? null : () => Navigator.pop(sheetContext),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textPrimary,
                            minimumSize: const Size(0, 48),
                            side: const BorderSide(color: _cardBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: isBusy
                              ? null
                              : () async {
                                  final result = await vm.borrowBook(
                                    book: book,
                                    durationDays: selectedDays,
                                  );
                                  if (!mounted) return;
                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                  _showSnack(
                                    result.message,
                                    isError: !result.success,
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _cyan,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isBusy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Konfirmasi Pinjam',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetInfoRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _textGrey, fontSize: 12.5)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor ?? _textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final initial = _initialBook ?? (vm.isUsingFallback ? vm.featuredBook : null);
    if (initial == null) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: _buildAppBar(),
        body: const Center(
          child: Text('Buku tidak ditemukan.', style: TextStyle(color: _textPrimary)),
        ),
      );
    }
    final book = vm.findBookById(initial.id) ?? _freshDetail ?? initial;

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: _buildAppBar(),
        body: Scrollbar(
          controller: _scrollController,
          child: SingleChildScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              BottomPadding.of(context, minimum: 24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderSection(book),
                const SizedBox(height: 18),
                _buildAvailabilityBanner(book, vm),
                const SizedBox(height: 24),
                _buildSynopsis(book),
                const SizedBox(height: 24),
                _buildInfoCard(book),
                const SizedBox(height: 24),
                _buildActions(book, vm),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final backButton = IconButton(
      icon: const Icon(Icons.arrow_back, color: _textPrimary),
      onPressed: () {
        if (_isSearching) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() {
            _isSearching = false;
            _searchController.clear();
          });
        } else if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      },
    );

    if (_isSearching) {
      return AppBar(
        backgroundColor: _bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: backButton,
        titleSpacing: 0,
        title: TextField(
          controller: _searchController,
          autofocus: true,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          style: const TextStyle(color: _textPrimary, fontSize: 16),
          cursorColor: _cyan,
          decoration: const InputDecoration(
            hintText: 'Cari judul, penulis, atau ISBN...',
            hintStyle: TextStyle(color: _textGrey, fontSize: 14),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            contentPadding: EdgeInsets.zero,
          ),
          onSubmitted: _submitSearch,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: _textGrey, size: 24),
            onPressed: () => _submitSearch(_searchController.text),
          ),
          const SizedBox(width: 4),
        ],
      );
    }

    return AppBar(
      backgroundColor: _bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: backButton,
      titleSpacing: 0,
      title: const Text(
        'Detail Buku',
        style: TextStyle(
          color: _textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        if ((_freshDetail ?? _initialBook) case final BookModel book)
          if (AuthSession.instance.isMember)
            ListenableBuilder(
              listenable: MemberLibrary.instance,
              builder: (context, _) {
                final library = MemberLibrary.instance;
                final saved = library.contains(book.id);
                return IconButton(
                  tooltip: saved ? 'Hapus dari tersimpan' : 'Simpan buku',
                  icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_outline, color: _cyan),
                  onPressed: library.updating(book.id)
                      ? null
                      : () async {
                          try {
                            await library.setSaved(book, !saved);
                            if (mounted) _showSnack(saved ? 'Buku dihapus dari tersimpan.' : 'Buku disimpan.');
                          } catch (_) {
                            if (mounted) _showSnack('Gagal memperbarui buku tersimpan.', isError: true);
                          }
                        },
                );
              },
            ),
        IconButton(
          tooltip: 'Cari buku lain',
          icon: const Icon(Icons.search, color: _textGrey, size: 24),
          onPressed: () => setState(() => _isSearching = true),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildHeaderSection(BookModel book) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 126,
          child: Container(
            width: 126,
            height: 184,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: AppColors.textPrimary.withValues(alpha: 0.14),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _buildCover(book),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                (book.genre.isUsable ? book.genre! : 'KOLEKSI PERPUSTAKAAN')
                    .toUpperCase(),
                style: const TextStyle(
                  color: _cyan,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                book.title,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  height: 1.18,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                book.author.orPlaceholder(),
                style: const TextStyle(color: _textGrey, fontSize: 14.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildChip(book.categoryName.orPlaceholder()),
                  _buildChip(book.publishYear.toString()),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAvailabilityBanner(BookModel book, CatalogViewModel vm) {
    final alreadyBorrowed = vm.isBookBorrowedByMe(book.id);
    final reservation = vm.reservationFor(book.id);
    final waiting = reservation != null && !reservation.canBorrow(book);
    final available = book.isAvailable && !waiting;
    final Color accent = alreadyBorrowed
        ? _cyan
        : available
            ? _green
            : _amber;
    final IconData icon = alreadyBorrowed
        ? Icons.bookmark_added_rounded
        : available
            ? Icons.check_circle_outline_rounded
            : Icons.hourglass_empty_rounded;
    final String title = alreadyBorrowed
        ? 'Sedang Kamu Pinjam'
        : available
            ? 'Tersedia untuk Dipinjam'
            : waiting
                ? 'Menunggu giliran · Antrean ${reservation.position}'
                : 'Stok Habis · Sedang Dipinjam';
    final String subtitle =
        '${book.availableCopies} tersedia dari ${book.totalCopies} eksemplar · ${book.activeLoans} sedang dipinjam';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(color: _textGrey, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: _chipBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _cyan,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildCover(BookModel book) {
    return BookCover(book.resolvedCover, placeholder: _buildPlaceholder());
  }

  Widget _buildPlaceholder() {
    return Container(
      color: _chipBg,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.auto_stories_rounded, color: _cyan, size: 30),
            SizedBox(height: 8),
            Text(
              'Cover belum\ntersedia',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textGrey,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSynopsis(BookModel book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sinopsis',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          book.synopsis.orPlaceholder('Sinopsis belum tersedia.'),
          style: const TextStyle(color: _textGrey, fontSize: 14.5, height: 1.55),
        ),
      ],
    );
  }

  Widget _buildInfoCard(BookModel book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Informasi Buku',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            children: [
              _buildInfoRow('Penulis', book.author.orPlaceholder()),
              const SizedBox(height: 12),
              _buildInfoRow('ISBN', book.isbn.orPlaceholder('Belum terdaftar')),
              const SizedBox(height: 12),
              _buildInfoRow('Terbit', _formatPublishedDate(book)),
              const SizedBox(height: 12),
              _buildInfoRow(
                'Stok',
                '${book.availableCopies} tersedia / ${book.totalCopies} total',
                valueColor: book.isAvailable ? _green : _amber,
              ),
              const SizedBox(height: 14),
              const Divider(color: _cardBorder, height: 1),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _chipBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      color: _cyan,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Lokasi Rak',
                          style: TextStyle(color: _textGrey, fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          book.fullLocation.orPlaceholder(),
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: const TextStyle(color: _subGrey, fontSize: 13.5),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: valueColor ?? _textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // Stok buku menentukan tombol yang tampil: pinjam atau masuk antrean reservasi
  Widget _buildActions(BookModel book, CatalogViewModel vm) {
    final alreadyBorrowed = vm.isBookBorrowedByMe(book.id);
    final limitReached = vm.isLoanLimitReached;
    final reservation = vm.reservationFor(book.id);

    String buttonLabel;
    IconData buttonIcon;
    String? helperNote;
    VoidCallback? onPressed;

    if (!vm.hasLoaded || vm.findBookById(book.id) == null) {
      buttonLabel = vm.isLoading ? 'Memuat data buku' : 'Muat ulang katalog';
      buttonIcon = Icons.refresh;
      helperNote = vm.errorMessage;
      if (!vm.isLoading) onPressed = vm.refresh;
    } else if (alreadyBorrowed) {
      buttonLabel = 'Sedang Kamu Pinjam';
      buttonIcon = Icons.check_circle_rounded;
      helperNote = 'Kembalikan buku ini terlebih dahulu sebelum meminjam lagi.';
    } else if (reservation != null && !reservation.canBorrow(book)) {
      buttonLabel = 'Lihat Reservasi';
      buttonIcon = Icons.bookmark_added_rounded;
      helperNote = 'Nomor antrean kamu ${reservation.position}.';
      onPressed = () => Navigator.pushNamed(context, AppRoutes.bookReservations);
    } else if (book.availableCopies == 0) {
      if (vm.isUsingFallback) {
        buttonLabel = 'Stok Sedang Habis';
        buttonIcon = Icons.cloud_off;
        helperNote = 'Reservasi memerlukan koneksi ke server.';
      } else {
        buttonLabel = 'Reservasi';
        buttonIcon = Icons.bookmark_add_outlined;
        helperNote = 'Stok Sedang Habis';
        onPressed = () async {
          final result = await vm.reserveBook(book);
          if (mounted) _showSnack(result.message, isError: !result.success);
        };
      }
    } else if (!book.isAvailable) {
      buttonLabel = 'Stok Sedang Habis';
      buttonIcon = Icons.hourglass_disabled_rounded;
      helperNote = 'Buku ini belum dapat dipinjam.';
    } else if (vm.rules == null) {
      buttonLabel = 'Muat ulang aturan pinjam';
      buttonIcon = Icons.refresh;
      helperNote = CatalogViewModel.missingRules;
      if (!vm.isLoading) onPressed = vm.refresh;
    } else if (limitReached) {
      buttonLabel =
          'Batas ${vm.maxActiveLoans} Pinjaman Tercapai';
      buttonIcon = Icons.block_rounded;
      helperNote =
          'Kamu sedang meminjam ${vm.activeLoanCount}/${vm.maxActiveLoans} buku aktif.';
    } else {
      buttonLabel = 'Ajukan Peminjaman';
      if (vm.isUsingFallback) helperNote = CatalogViewModel.offlineMessage;
      buttonIcon = Icons.menu_book_rounded;
      onPressed = () => _showBorrowSheet(book, vm);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: vm.isSubmitting ? null : onPressed,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: _cyan,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.subtleAlt,
              disabledForegroundColor: _textGrey,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: onPressed != null
                    ? BorderSide.none
                    : const BorderSide(color: _cardBorder),
              ),
            ),
            icon: Icon(buttonIcon, size: 20),
            label: Text(
              buttonLabel,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        if (helperNote != null) ...[
          const SizedBox(height: 8),
          Text(
            helperNote,
            style: const TextStyle(color: _textGrey, fontSize: 12, height: 1.4),
          ),
        ],
        if (book.hasEbook) ...[
          const SizedBox(height: 12),
          _buildReadEbookAction(book, vm),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {
              if (Navigator.canPop(context)) Navigator.pop(context);
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: _textPrimary,
              side: const BorderSide(color: _cardBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Kembali',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadEbookAction(BookModel book, CatalogViewModel vm) {
    final canReadOnline = !vm.isUsingFallback;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: canReadOnline
                ? () {
                    final reader =
                        widget.ebookReaderBuilder?.call(book) ??
                        EbookReaderView(book: book);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => reader),
                    );
                  }
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: canReadOnline ? _chipBg : AppColors.subtleAlt,
              foregroundColor: _cyan,
              disabledForegroundColor: _textGrey,
              side: BorderSide(color: canReadOnline ? _cyan : _cardBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.auto_stories_rounded, size: 20),
            label: const Text(
              'Baca E-book',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          canReadOnline
              ? 'Bisa dibaca langsung tanpa meminjam buku fisik.'
              : 'E-book memerlukan koneksi ke server.',
          style: const TextStyle(color: _textGrey, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}
