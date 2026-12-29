import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/dummy/event_dummy.dart';
import 'package:library_mobile/data/models/event_model.dart';
import 'package:library_mobile/data/services/event_service.dart';

// Halaman detail kabar & acara (terhubung ke GET /api/events/:id)
class EventDetailView extends StatefulWidget {
  // Nullable karena AppRoutes meneruskan arguments sebagai EventItem?
  final EventItem? event;
  final EventService? eventService;

  const EventDetailView({super.key, this.event, this.eventService});

  @override
  State<EventDetailView> createState() => _EventDetailViewState();
}

class _EventDetailViewState extends State<EventDetailView> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBorder = AppColors.border;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  late final EventService _eventService;
  EventItem? _event;
  String? _error;

  @override
  void initState() {
    super.initState();
    _eventService = widget.eventService ?? EventService();
    // Data dari halaman daftar tampil dulu, lalu diperbarui dari server
    _event = widget.event ??
        (AuthSession.instance.isOffline ? EventDummy.events.first : null);
    _refreshEvent();
  }

  Future<void> _refreshEvent() async {
    final id = _event?.id;
    if (id == null || AuthSession.instance.isOffline) return;

    try {
      final fresh = await _eventService.getEventDetail(id);
      if (!mounted) return;
      setState(() {
        _event = fresh;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memperbarui detail acara dari server.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _event;
    if (e == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Acara')),
        body: const Center(child: Text('Data acara tidak tersedia.')),
      );
    }
    final headline = e.headline ?? e.title;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _cardBorder),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _textPrimary),
          onPressed: () {
            if (Navigator.canPop(context)) Navigator.pop(context);
          },
        ),
        title: const Text(
          'Kabar & Acara',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refreshEvent,
        child: Scrollbar(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              20,
              16,
              BottomPadding.of(context, minimum: 28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_error != null) ...[
                  _buildErrorNotice(_error!),
                  const SizedBox(height: 14),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildTagPill(e.category, AppColors.primary, AppColors.subtle),
                    if (e.badge != null && e.badge!.isNotEmpty)
                      _buildTagPill(e.badge!, AppColors.accentDark, AppColors.primarySoft),
                    if (e.meta != null && e.meta!.isNotEmpty)
                      _buildTagPill(e.meta!, _textGrey, AppColors.card),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  headline,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    height: 1.35,
                  ),
                ),
                if (e.publishedDate != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    e.publishedDate!,
                    style: const TextStyle(color: _textGrey, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 16),
                _buildImage(e),
                const SizedBox(height: 18),
                if (e.paragraphs.isEmpty)
                  const Text(
                    'Deskripsi acara belum tersedia.',
                    style: TextStyle(color: _textGrey, fontSize: 13),
                  )
                else
                  for (final p in e.paragraphs) ...[
                    Text(
                      p,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Pemberitahuan saat data terbaru gagal dimuat; isi lama tetap terbaca
  Widget _buildErrorNotice(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: _textGrey, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: _refreshEvent, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }

  Widget _buildTagPill(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _cardBorder),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildImage(EventItem e) {
    final url = e.imageUrl;
    final asset = e.imageAsset;
    if ((url == null || url.isEmpty) && (asset == null || asset.isEmpty)) {
      return const SizedBox.shrink();
    }

    Widget fallback() => Container(
          color: AppColors.subtle,
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_not_supported_outlined,
                color: _textGrey,
                size: 32,
              ),
              SizedBox(height: 8),
              Text(
                'Gambar belum tersedia',
                style: TextStyle(color: _textGrey, fontSize: 12),
              ),
            ],
          ),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: url != null && url.isNotEmpty
            ? Image.network(
                url,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              )
            : Image.asset(
                asset!,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              ),
      ),
    );
  }
}
