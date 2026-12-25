import 'package:flutter/material.dart';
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
              style: TextStyle(color: Colors.redAccent),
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
      backgroundColor: const Color(0xFF0F172A), // Warna latar belakang gelap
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
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          MemberCard.headerLabel,
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: Colors.blueAccent,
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
                              color: Colors.blueAccent,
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
                                  color: Color(0xFFFF3B30),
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
                const Text(CatalogViewModel.offlineMessage, style: TextStyle(color: Colors.amber)),
              // Peminjaman Section
              const Text(
                'Peminjaman',
                style: TextStyle(
                  color: Colors.white,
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
                trailingColor: Colors.blue,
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
                    outstandingFine == 0 ? Colors.green : Colors.redAccent,
                onTap: () => _open(const FinePage()),
              ),
              const SizedBox(height: 24),

              // Koleksi & Aktivitas Section
              const Text(
                'Koleksi & Aktivitas',
                style: TextStyle(
                  color: Colors.white,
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
                    trailingColor: Colors.blue,
                    onTap: () => Navigator.pushNamed(context, AppRoutes.friends),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Kontak Kami Section
              const Text(
                'Kontak Kami',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // List Lokasi Perpustakaan
              _buildLocationItem(
                name: 'Perpustakaan Umum Bandung - Pusat',
                address: 'Jl. Merdeka No. 1 Bandung 40111 Indonesia',
                code: '3204122D00000002',
                category: 'Layanan Utama',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LibraryLocationDetailView(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              _buildLocationItem(
                name: 'Perpustakaan Umum Bandung - Taman Baca Cikapundung',
                address: 'Jl. Cikapundung Timur No. 10 Bandung Indonesia',
                code: '3204122D00000002',
                category: 'Koleksi Keluarga',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LibraryLocationDetailView(
                        name:
                            'Perpustakaan Umum Bandung - Taman Baca Cikapundung',
                        subtitle: 'Taman Baca Cikapundung',
                        code: '3204122D00000002',
                        address:
                            'Jl. Cikapundung Timur No. 10 Bandung Indonesia',
                        openingHours: 'Selasa – Minggu • 09.00 – 18.00 WIB',
                        phone: '+62 33 0000 0000',
                        email: 'layanan@example.id',
                        facilities: [
                          'Ruang Baca',
                          'Wi-Fi',
                          'Area Anak',
                          'Taman Baca',
                        ],
                        about:
                            'Taman baca terbuka dengan koleksi untuk anak dan keluarga, cocok untuk membaca santai bersama.',
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              _buildLocationItem(
                name: 'Perpustakaan Umum Bandung - Pojok Baca Balai Kota',
                address: 'Jl. Wastukencana No. 2 Bandung 40117 Indonesia',
                code: '3204122D00000002',
                category: 'Pustaka Umum',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LibraryLocationDetailView(
                        name:
                            'Perpustakaan Umum Bandung - Pojok Baca Balai Kota',
                        subtitle: 'Pojok Baca Balai Kota',
                        code: '3204122D00000002',
                        address:
                            'Jl. Wastukencana No. 2 Bandung 40117 Indonesia',
                        openingHours: 'Senin – Jumat • 08.00 – 16.00 WIB',
                        phone: '+62 44 0000 0000',
                        email: 'layanan@example.id',
                        facilities: [
                          'Ruang Baca',
                          'Wi-Fi',
                          'Koran & Majalah',
                          'Ruang Diskusi',
                        ],
                        about:
                            'Pojok baca di area balai kota dengan koran, majalah, dan buku umum untuk pengunjung dan masyarakat.',
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Tombol Keluar
              Center(
                child: TextButton.icon(
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout, color: Colors.redAccent),
                  label: const Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      color: Colors.redAccent,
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
                  style: TextStyle(color: Colors.grey, fontSize: 10),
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
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white70, size: 24),
              const SizedBox(width: 16),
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
                            color: Colors.white,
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
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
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
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: Colors.white70, size: 22),
                  const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.grey, fontSize: 11),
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
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 2.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2.0),
                child: Icon(
                  Icons.apartment,
                  color: Colors.white70,
                  size: 24,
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
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      address,
                      style: const TextStyle(
                        color: Colors.grey,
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
                            color: Colors.grey,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '• $category',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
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
