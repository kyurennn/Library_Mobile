import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/library_info_model.dart';
import 'package:library_mobile/data/services/library_service.dart';
import 'package:library_mobile/features/user/profile/widgets/member_card_tile.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:provider/provider.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:library_mobile/features/user/profile/views/edit_profile_view.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:library_mobile/features/user/profile/views/library_location_detail_view.dart';
import 'package:library_mobile/features/user/profile/views/reading_history_view.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  LibraryInfo _libraryInfo = LibraryInfo.fallback;

  @override
  void initState() {
    super.initState();
    _loadLibraryInfo();
  }

  Future<void> _loadLibraryInfo() async {
    final session = AuthSession.instance;
    if (session.isOffline || !session.isAuthenticated) return;
    try {
      final info = await LibraryService().getLibraryInfo();
      if (mounted) setState(() => _libraryInfo = info);
    } catch (_) {
      // Tetap gunakan cadangan jika endpoint belum ter-deploy di server
    }
  }

  // Buka halaman lalu refresh ringkasan saat kembali (data bisa berubah)
  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page))
        .then((_) => setState(() {}));
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Anda perlu masuk lagi untuk memakai akun ini.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Keluar',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    AuthService().logout();
    context.read<CatalogViewModel>().reset();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final activeCount = vm.activeLoanCount;
    final outstandingFine = vm.outstandingFine;
    final hasSimulation = vm.borrowings.any((item) => item.finePaidDate != null);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bagian Header: Foto, Sapaan, & Ikon Notifikasi
              Row(
                children: [
                  const CircleAvatar(
                    radius: 24,
                    backgroundImage: AssetImage(
                      'assets/images/profile_avatar.jpg',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hi, ${MemberCard.firstName}!',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          MemberCard.headerLabel,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: AppColors.primary,
                    ),
                    onPressed: () => _open(const EditProfileView()),
                  ),
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      FriendDummy.changes,
                      NotificationsView.readIds,
                    ]),
                    builder: (context, _) {
                      final hasUnread = NotificationsView.unreadCount(vm) > 0;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          IconButton(
                            tooltip: 'Notifikasi',
                            icon: const Icon(
                              Icons.notifications_outlined,
                              color: AppColors.primary,
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              AppRoutes.notifications,
                            ),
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
              ),
              const SizedBox(height: 20),
              const MemberCardTile(),
              const SizedBox(height: 24),

              if (vm.isUsingFallback)
                const Text(
                  CatalogViewModel.offlineMessage,
                  style: TextStyle(color: AppColors.warning),
                ),
              // Peminjaman Section
              const Text(
                'Peminjaman',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              _buildMenuCard(
                icon: Icons.menu_book,
                title: 'Daftar Peminjaman',
                subtitle: 'Daftar peminjaman buku yang...',
                trailingInfo: vm.hasLoaded ? '$activeCount Aktif' : '-',
                trailingColor: AppColors.primary,
                onTap: () => _open(const BorrowingListPage()),
              ),
              const SizedBox(height: 8),
              _buildMenuCard(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Denda',
                subtitle: hasSimulation
                    ? 'Termasuk simulasi pembayaran'
                    : 'Denda yang sudah dan harus...',
                trailingInfo: !vm.hasLoaded
                    ? '-'
                    : outstandingFine == 0
                    ? 'Rp 0 (Lunas)'
                    : AppFormatters.formatCurrency(outstandingFine),
                trailingColor:
                    outstandingFine == 0 ? AppColors.success : AppColors.danger,
                onTap: () => _open(const FinePage()),
              ),
              const SizedBox(height: 24),

              // Koleksi & Aktivitas Section
              const Text(
                'Koleksi & Aktivitas',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildSmallCard(
                      icon: Icons.history,
                      title: 'Riwayat Baca',
                      subtitle: '14 judul selesai',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ReadingHistoryView(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSmallCard(
                      icon: Icons.bookmark_outline,
                      title: 'Buku Tersimpan',
                      subtitle: '8 daftar bacaan',
                      onTap: () {
                        Navigator.pushNamed(context, AppRoutes.saved);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(
                valueListenable: FriendDummy.changes,
                builder: (context, _, _) {
                  final friendCount = FriendDummy.friends.length;
                  final requestCount = FriendDummy.requests.length;
                  return _buildMenuCard(
                    icon: Icons.people_outline,
                    title: 'Teman',
                    subtitle: requestCount > 0
                        ? '$requestCount permintaan pertemanan menunggu'
                        : 'Daftar teman, permintaan, dan tambah teman',
                    trailingInfo: '$friendCount Teman',
                    trailingColor: AppColors.primary,
                    onTap: () => Navigator.pushNamed(context, AppRoutes.friends),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Kontak Kami Section
              const Text(
                'Kontak Kami',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // Lokasi Perpustakaan
              _buildLocationItem(
                name: _libraryInfo.name,
                address: _libraryInfo.shortAddress,
                code: _libraryInfo.code,
                category: _libraryInfo.category,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          LibraryLocationDetailView(info: _libraryInfo),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Tombol Keluar
              Center(
                child: TextButton.icon(
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout, color: AppColors.danger),
                  label: const Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Footer Info Versi
              const Center(
                child: Text(
                  'Athenaeum Digital v2.4.0 • OpenLibrary Connect',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String trailingInfo,
    required Color trailingColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.subtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          trailingInfo,
                          style: TextStyle(
                            color: trailingColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right,
                color: AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSmallCard({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.subtle,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, color: AppColors.primary, size: 19),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationItem({
    required String name,
    required String address,
    required String code,
    required String category,
    VoidCallback? onTap,
  }) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.subtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.apartment,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      address,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          code,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '• $category',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
