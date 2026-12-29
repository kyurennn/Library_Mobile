import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/core/widgets/member_avatar.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/dummy/event_dummy.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/event_model.dart';
import 'package:library_mobile/data/services/event_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/catalog/widgets/return_book_sheet.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:library_mobile/features/user/profile/widgets/extend_loan_dialog.dart';
import 'package:provider/provider.dart';

class HomeView extends StatefulWidget {
  // Dipanggil saat foto profil ditekan (mis. pindah ke tab Akun)
  final VoidCallback? onProfileTap;

  const HomeView({super.key, this.onProfileTap});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  // Skema warna Soft Daylight Academic
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _gold = AppColors.warning;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  // Menu pintasan layanan
  static const List<_ServiceItem> _services = [
    _ServiceItem(
      label: 'Ruangan',
      icon: Icons.meeting_room_outlined,
      route: AppRoutes.rooms,
    ),
    _ServiceItem(
      label: 'Pesan Ruang',
      icon: Icons.calendar_month_outlined,
      route: AppRoutes.reservation,
    ),
    _ServiceItem(
      label: 'Kembalikan',
      icon: Icons.assignment_return_outlined,
      message: 'Pengembalian',
    ),
    _ServiceItem(
      label: 'Katalog',
      icon: Icons.search_rounded,
      route: AppRoutes.catalog,
    ),
  ];

  final _eventsKey = GlobalKey<_HomeEventsSectionState>();

  // Tarik ke bawah untuk memuat ulang seluruh isi Beranda
  Future<void> _refresh() async {
    final catalog = context.read<CatalogViewModel>();
    final library = MemberLibrary.instance;
    await Future.wait([
      catalog.refresh(),
      library.loadInfo(),
      library.loadNotifications(),
      ?_eventsKey.currentState?._load(),
    ]);
    if (!mounted) return;

    final failed =
        (catalog.errorMessage != null && !catalog.isUsingFallback) ||
        library.infoError != null ||
        library.notificationsError != null ||
        _eventsKey.currentState?._error != null;
    if (failed) _notify(context, 'Sebagian data gagal dimuat ulang.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: RefreshIndicator(
          color: _cyan,
          onRefresh: _refresh,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  _buildHeader(context),
                  const SizedBox(height: 22),
                  _buildServiceMenu(context),
                  const SizedBox(height: 22),
                  _buildActiveLoanCard(context),
                  const SizedBox(height: 24),
                  ListenableBuilder(
                    listenable: MemberLibrary.instance,
                    builder: (context, _) => _buildMapCard(context),
                  ),
                  const SizedBox(height: 24),
                  _HomeEventsSection(key: _eventsKey),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleProfileTap(BuildContext context) {
    if (widget.onProfileTap != null) {
      widget.onProfileTap!();
    } else {
      MainView.switchTab(context, 3);
    }
  }

  // Header: avatar pengguna, nama, ID kartu, dan notifikasi
  Widget _buildHeader(BuildContext context) {
    // Ikuti perubahan state agar nama & ID kartu otomatis sinkron setelah sesi API aktif
    final vm = context.watch<CatalogViewModel>();
    final firstName = MemberCard.firstName;
    final cardNumber = MemberCard.displayNumber;

    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _handleProfileTap(context),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _cyan.withValues(alpha: 0.5),
                        width: 1.8,
                      ),
                    ),
                    child: const MemberAvatar(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hi, $firstName!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Library Card : $cardNumber',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([
            MemberLibrary.instance,
            NotificationsView.readIds,
          ]),
          builder: (context, _) {
            final hasUnread = NotificationsView.unreadCount(vm) > 0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: 'Notifikasi',
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.notifications),
                  icon: const Icon(
                    Icons.notifications_none_rounded,
                    color: _cyan,
                    size: 26,
                  ),
                  splashRadius: 22,
                ),
                if (hasUnread)
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // Baris menu layanan
  Widget _buildServiceMenu(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Service',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _services
              .map((item) => _buildServiceItem(context, item))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildServiceItem(BuildContext context, _ServiceItem item) {
    return Expanded(
      child: InkWell(
        onTap: () {
          if (item.route != null) {
            Navigator.of(context).pushNamed(item.route!);
          } else if (item.message == 'Pengembalian') {
            showReturnBookSheet(context);
          } else if (item.message != null) {
            _notify(context, item.message!);
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.subtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _cardBorder),
              ),
              child: Icon(item.icon, color: _cyan, size: 28),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveLoanCard(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final item = vm.nextDue;
    void openLoans() {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BorrowingListPage()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.isUsingFallback)
          const Text(
            CatalogViewModel.offlineMessage,
            style: TextStyle(color: _gold),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Pinjaman Aktif (${vm.activeLoanCount})',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              onPressed: openLoans,
              style: TextButton.styleFrom(foregroundColor: _cyan),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        Material(
          color: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              InkWell(
                onTap: openLoans,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: item != null
                      ? _buildLoanSummary(context, item, vm)
                      : vm.isLoading
                      ? const LinearProgressIndicator(color: _cyan)
                      : vm.errorMessage != null
                      ? TextButton.icon(
                          onPressed: vm.refresh,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Gagal memuat pinjaman. Coba lagi'),
                          style: TextButton.styleFrom(foregroundColor: _gold),
                        )
                      : const Text(
                          'Belum ada pinjaman aktif.',
                          style: TextStyle(color: _textGrey),
                        ),
                ),
              ),
              const Divider(height: 1, color: _cardBorder),
              ListTile(
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.bookReservations),
                leading: const Icon(
                  Icons.bookmark_border_rounded,
                  color: _cyan,
                ),
                title: const Text(
                  'Reservasi Buku',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      vm.reservationError == null
                          ? '${vm.myReservations.length}'
                          : '–',
                      style: const TextStyle(color: _textGrey),
                    ),
                    const Icon(Icons.chevron_right, color: _textGrey),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoanSummary(
    BuildContext context,
    BorrowingItem item,
    CatalogViewModel vm,
  ) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 48,
            height: 66,
            child: BookCover(item.coverAsset),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Batas kembali ${AppFormatters.formatDate(item.dueDate)}',
                style: const TextStyle(color: _textGrey, fontSize: 12),
              ),
              Text(
                item.status == BorrowStatus.overdue
                    ? 'Terlambat ${item.lateDays} hari'
                    : item.daysLeft == 0
                    ? 'Jatuh tempo hari ini'
                    : 'Sisa ${item.daysLeft} hari',
                style: const TextStyle(color: _gold, fontSize: 12),
              ),
              if (item.status == BorrowStatus.active && !vm.canExtend(item))
                Text(
                  item.hasOtherReservation
                      ? 'Direservasi anggota lain'
                      : 'Sudah diperpanjang',
                  style: const TextStyle(color: _textGrey, fontSize: 12),
                ),
            ],
          ),
        ),
        if (vm.canExtend(item))
          TextButton(
            onPressed: vm.isSubmitting || vm.isLoading
                ? null
                : () => confirmExtendLoan(context, item),
            style: TextButton.styleFrom(foregroundColor: _cyan),
            child: const Text('Perpanjang'),
          ),
      ],
    );
  }

  // Bagian kartu peta & denah perpustakaan
  Widget _buildMapCard(BuildContext context) {
    final library = MemberLibrary.instance;
    final info = library.info;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Peta & Fasilitas',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (library.offline)
                Container(
                  height: 190,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppColors.subtle,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(15),
                    ),
                    border: Border(
                      bottom: BorderSide(color: _cardBorder, width: 1),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/images/map/hpmap.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(
                      child: Text(
                        'Coming Soon',
                        style: TextStyle(
                          color: _cyan,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            info?.name ?? 'Lokasi perpustakaan',
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _green.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                          child: const Text(
                            'Peta',
                            style: TextStyle(
                              color: _green,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      info == null
                          ? library.infoError ??
                                'Memuat informasi perpustakaan…'
                          : [info.shortAddress, info.openingHours].join('\n'),
                      style: const TextStyle(
                        color: _textGrey,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    if (info == null && library.infoError != null)
                      TextButton.icon(
                        onPressed: library.loadInfo,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Coba Lagi'),
                        style: TextButton.styleFrom(foregroundColor: _gold),
                      ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: () =>
                          Navigator.of(context).pushNamed(AppRoutes.map),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 44,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.subtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _cyan.withValues(alpha: 0.35),
                            width: 1.2,
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              color: _cyan,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Buka Peta',
                              style: TextStyle(
                                color: _cyan,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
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

  void _notify(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }
}

// Daftar agenda & kabar perpustakaan (mengambil dari API saat online)
class _HomeEventsSection extends StatefulWidget {
  const _HomeEventsSection({super.key});

  @override
  State<_HomeEventsSection> createState() => _HomeEventsSectionState();
}

class _HomeEventsSectionState extends State<_HomeEventsSection> {
  final EventService _eventService = EventService();
  List<EventItem> _events = const [];
  bool _loading = true;
  String? _error;

  bool get _isOffline => AuthSession.instance.isOffline;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_isOffline) {
      setState(() {
        _events = EventDummy.events;
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final fetched = await _eventService.getEvents();
      if (!mounted) return;
      setState(() {
        _events = fetched;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat kabar & acara.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(
              child: Text(
                'Kabar & Acara',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.events),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Lihat Semua',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_loading && _events.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (_error != null && _events.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                TextButton(onPressed: _load, child: const Text('Coba Lagi')),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _events.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final event = _events[index];
              return InkWell(
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.eventDetail, arguments: event),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 52,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.subtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              event.month,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              event.day,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.category,
                              style: const TextStyle(
                                color: AppColors.accent,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              event.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              event.locationAndTime,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: AppColors.textMuted,
                        size: 14,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _ServiceItem {
  final String label;
  final IconData icon;
  final String? route;
  final String? message;

  const _ServiceItem({
    required this.label,
    required this.icon,
    this.route,
    this.message,
  });
}
