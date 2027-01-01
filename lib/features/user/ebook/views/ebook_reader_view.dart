import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/services/ebook_service.dart';
import 'package:library_mobile/features/user/ebook/ebook_progress_store.dart';
import 'package:pdfx/pdfx.dart';

typedef PdfDocumentOpener = Future<PdfDocument> Function(Uint8List bytes);

// Pembaca e-book PDF baca-saja (tanpa unduhan): buka PDF, pindah halaman, ingat halaman terakhir.
class EbookReaderView extends StatefulWidget {
  const EbookReaderView({
    super.key,
    required this.book,
    this.ebookService,
    this.progressStore = const EbookProgressStore(),
    this.authSession,
    this.openDocument = PdfDocument.openData,
  });

  final BookModel book;
  final EbookService? ebookService;
  final EbookProgressStore progressStore;
  final AuthSession? authSession;
  final PdfDocumentOpener openDocument;

  @override
  State<EbookReaderView> createState() => _EbookReaderViewState();
}

class _EbookReaderViewState extends State<EbookReaderView> {
  static const Duration _pageDuration = Duration(milliseconds: 220);

  late final EbookService _ebookService;
  PdfDocument? _document;
  PdfController? _controller;

  bool _loading = true;
  String? _error;
  int _currentPage = 1;
  int _totalPages = 0;
  int _loadToken = 0;

  AuthSession get _session => widget.authSession ?? AuthSession.instance;
  int? get _userId => _session.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _ebookService = widget.ebookService ?? EbookService.instance;
    _loadEbook();
  }

  @override
  void dispose() {
    _loadToken++;
    if (_totalPages > 0) {
      unawaited(
        widget.progressStore.savePage(
          bookId: widget.book.id,
          page: _currentPage,
          userId: _userId,
        ),
      );
    }
    _disposeReader();
    super.dispose();
  }

  void _disposeReader() {
    final controller = _controller;
    final document = _document;
    _controller = null;
    _document = null;
    controller?.dispose();
    if (document != null && !document.isClosed) {
      unawaited(document.close().catchError((_) {}));
    }
  }

  Future<void> _loadEbook() async {
    final token = ++_loadToken;
    _disposeReader();

    if (_session.isOffline) {
      setState(() {
        _loading = false;
        _error = 'E-book memerlukan koneksi ke server.';
        _totalPages = 0;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait<Object>([
        widget.progressStore.loadPage(
          bookId: widget.book.id,
          userId: _userId,
        ),
        _ebookService.fetchPdf(widget.book.id),
      ]);
      if (!mounted || token != _loadToken) return;

      final savedPage = results[0] as int;
      final bytes = results[1] as Uint8List;
      final doc = await widget.openDocument(bytes);

      if (!mounted || token != _loadToken) {
        if (!doc.isClosed) unawaited(doc.close().catchError((_) {}));
        return;
      }

      if (doc.pagesCount <= 0) {
        if (!doc.isClosed) unawaited(doc.close().catchError((_) {}));
        setState(() {
          _loading = false;
          _error = 'Dokumen PDF tidak memiliki halaman.';
          _totalPages = 0;
        });
        return;
      }

      final startPage = savedPage.clamp(1, doc.pagesCount);
      if (startPage != savedPage) {
        unawaited(
          widget.progressStore.savePage(
            bookId: widget.book.id,
            page: startPage,
            userId: _userId,
          ),
        );
      }

      final controller = PdfController(
        document: Future.value(doc),
        initialPage: startPage,
      );

      setState(() {
        _document = doc;
        _controller = controller;
        _totalPages = doc.pagesCount;
        _currentPage = startPage;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _error = e.message;
        _totalPages = 0;
      });
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _error = 'Gagal membuka berkas e-book.';
        _totalPages = 0;
      });
    }
  }

  void _onPageChanged(int page) {
    final safePage = _totalPages > 0 ? page.clamp(1, _totalPages) : page;
    if (mounted && _currentPage != safePage) {
      setState(() => _currentPage = safePage);
    }
    unawaited(
      widget.progressStore.savePage(
        bookId: widget.book.id,
        page: safePage,
        userId: _userId,
      ),
    );
  }

  Future<void> _goToPage(int target, {bool animate = false}) async {
    final controller = _controller;
    if (controller == null || _totalPages <= 0) return;
    final page = target.clamp(1, _totalPages);
    if (page == _currentPage) return;

    if (animate) {
      await controller.animateToPage(
        page,
        duration: _pageDuration,
        curve: Curves.easeOut,
      );
    } else {
      controller.jumpToPage(page);
    }
    _onPageChanged(page);
  }

  Future<void> _showJumpToPageDialog() async {
    if (_totalPages <= 1) return;
    final chosen = await showDialog<int>(
      context: context,
      builder: (_) => _JumpToPageDialog(
        currentPage: _currentPage,
        totalPages: _totalPages,
      ),
    );
    if (!mounted || chosen == null) return;
    await _goToPage(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              widget.book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          if (!_loading && _error == null && _totalPages > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: InkWell(
                  onTap: _totalPages > 1 ? _showJumpToPageDialog : null,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.subtle,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '$_currentPage / $_totalPages',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: !_loading && _error == null && _totalPages > 0
          ? _buildNavigationBar(context)
          : null,
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 14),
            Text(
              'Memuat e-book...',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
            ),
          ],
        ),
      );
    }

    if (_error != null || _controller == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  color: AppColors.danger,
                  size: 42,
                ),
                const SizedBox(height: 12),
                Text(
                  _error ?? 'E-book tidak dapat ditampilkan.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _loadEbook,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Coba Lagi'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(150, 44),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PdfView(
      controller: _controller!,
      scrollDirection: Axis.horizontal,
      pageSnapping: true,
      backgroundDecoration: const BoxDecoration(color: AppColors.bg),
      onPageChanged: _onPageChanged,
      onDocumentError: (_) {
        if (!mounted) return;
        setState(() {
          _error = 'Gagal menampilkan dokumen e-book.';
          _totalPages = 0;
        });
      },
      builders: PdfViewBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        pageLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        errorBuilder: (_, _) => const Center(
          child: Text(
            'Gagal merender halaman PDF.',
            style: TextStyle(color: AppColors.danger),
          ),
        ),
      ),
    );
  }

  Widget _buildNavigationBar(BuildContext context) {
    final hasPrev = _currentPage > 1;
    final hasNext = _currentPage < _totalPages;

    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        BottomPadding.of(context, minimum: 12),
      ),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_totalPages > 1)
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              ),
              child: Slider(
                value: _currentPage.toDouble().clamp(1, _totalPages.toDouble()),
                min: 1,
                max: _totalPages.toDouble(),
                divisions: _totalPages - 1,
                activeColor: AppColors.primary,
                inactiveColor: AppColors.border,
                onChanged: (value) => _goToPage(value.round()),
              ),
            ),
          Row(
            children: [
              IconButton(
                tooltip: 'Halaman sebelumnya',
                onPressed: hasPrev
                    ? () => _goToPage(_currentPage - 1, animate: true)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppColors.primary,
                disabledColor: AppColors.textMuted,
              ),
              Expanded(
                child: Center(
                  child: TextButton(
                    onPressed: _totalPages > 1 ? _showJumpToPageDialog : null,
                    child: Text(
                      'Halaman $_currentPage dari $_totalPages',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Halaman berikutnya',
                onPressed: hasNext
                    ? () => _goToPage(_currentPage + 1, animate: true)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
                color: AppColors.primary,
                disabledColor: AppColors.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _JumpToPageDialog extends StatefulWidget {
  const _JumpToPageDialog({
    required this.currentPage,
    required this.totalPages,
  });

  final int currentPage;
  final int totalPages;

  @override
  State<_JumpToPageDialog> createState() => _JumpToPageDialogState();
}

class _JumpToPageDialogState extends State<_JumpToPageDialog> {
  late final TextEditingController _controller;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.currentPage}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1 || parsed > widget.totalPages) {
      setState(() {
        _validationError = 'Pilih angka 1–${widget.totalPages}.';
      });
      return;
    }
    Navigator.pop(context, parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      title: const Text(
        'Pindah ke Halaman',
        style: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.bold,
          fontSize: 17,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Masukkan nomor halaman antara 1 sampai ${widget.totalPages}.',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Nomor halaman',
              errorText: _validationError,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Batal',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text(
            'Buka',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
