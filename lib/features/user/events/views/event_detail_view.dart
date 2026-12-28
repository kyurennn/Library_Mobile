import 'package:library_mobile/core/network/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/dummy/event_dummy.dart';
import 'package:library_mobile/data/models/event_model.dart';

// Halaman detail kabar & acara
class EventDetailView extends StatelessWidget {
  // Nullable karena AppRoutes meneruskan arguments sebagai EventItem?
  final EventItem? event;

  const EventDetailView({super.key, this.event});

  static const Color _bg = AppColors.bg;
  static const Color _cardBorder = AppColors.border;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  // Data cadangan jika halaman dibuka tanpa arguments

  @override
  Widget build(BuildContext context) {
    final e = event ?? (AuthSession.instance.isOffline ? EventDummy.events.first : null);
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
      body: Scrollbar(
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
