import 'package:library_mobile/core/network/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/main/widgets/user_bottom_nav.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:provider/provider.dart';

enum _NotificationGroup { today, thisWeek, earlier }

enum _NotificationType { dueSoon, reservation, friendRequest }

class _NotificationItem {
  final String id;
  final _NotificationType type;
  final _NotificationGroup group;
  final DateTime date;
  final String category;
  final String title;
  final String subtitle;

  const _NotificationItem({
    required this.id,
    required this.type,
    required this.group,
    required this.date,
    required this.category,
    required this.title,
    required this.subtitle,
  });
}

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key});

  // Disimpan statis agar badge lonceng di Home/Profile/Map langsung sinkron saat dibaca.
  static final ValueNotifier<Set<String>> readIds = ValueNotifier<Set<String>>(
    <String>{},
  );

  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _unreadCardBg = Color(0xFFF0F6FF);
  static const Color _cardBorder = AppColors.border;
  static const Color _dateBg = AppColors.subtle;
  static const Color _dateBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  static const List<String> _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MEI',
    'JUN',
    'JUL',
    'AGU',
    'SEP',
    'OKT',
    'NOV',
    'DES',
  ];

  static int unreadCount(CatalogViewModel vm) {
    final items = _buildItems(vm);
    final read = readIds.value;
    return items.where((item) => !read.contains(item.id)).length;
  }

  static void _markRead(String id) {
    if (readIds.value.contains(id)) return;
    readIds.value = {...readIds.value, id};
  }

  @visibleForTesting
  static void resetReadState() {
    readIds.value = <String>{};
  }

  static List<_NotificationItem> _buildItems(CatalogViewModel vm) {
    final account = AuthSession.instance.currentUser?.id ?? 'offline';
    final items = <_NotificationItem>[];
    final today = BorrowingItem.today;

    for (final loan in vm.borrowings) {
      if (loan.returnDate != null) continue;
      final isOverdue = loan.status == BorrowStatus.overdue;
      final group = isOverdue || loan.daysLeft <= 1
          ? _NotificationGroup.today
          : loan.daysLeft <= 7
          ? _NotificationGroup.thisWeek
          : _NotificationGroup.earlier;

      final subtitle = isOverdue
          ? 'Terlambat ${loan.lateDays} hari • ${loan.location}'
          : loan.daysLeft == 0
          ? 'Jatuh tempo hari ini • ${loan.location}'
          : 'Batas kembali ${AppFormatters.formatDate(loan.dueDate)} • Sisa ${loan.daysLeft} hari';

      items.add(
        _NotificationItem(
          id: '$account-due-${loan.id}',
          type: _NotificationType.dueSoon,
          group: group,
          date: loan.dueDate,
          category: 'JATUH TEMPO',
          title: loan.title,
          subtitle: subtitle,
        ),
      );
    }

    for (final reservation in vm.myReservations) {
      final book = vm.findBookById(reservation.book.id) ?? reservation.book;
      final ready =
          book.isAvailable && book.availableCopies >= reservation.position;
      final ageDays = today
          .difference(
            DateTime(
              reservation.createdAt.year,
              reservation.createdAt.month,
              reservation.createdAt.day,
            ),
          )
          .inDays;
      final group = ready || ageDays <= 0
          ? _NotificationGroup.today
          : ageDays <= 7
          ? _NotificationGroup.thisWeek
          : _NotificationGroup.earlier;

      items.add(
        _NotificationItem(
          id: '$account-res-${reservation.id}',
          type: _NotificationType.reservation,
          group: group,
          date: reservation.createdAt,
          category: 'RESERVASI',
          title: book.title,
          subtitle: ready
              ? 'Buku sudah tersedia untuk diambil • Antrean #${reservation.position}'
              : 'Antrean #${reservation.position} • Menunggu buku tersedia',
        ),
      );
    }

    for (final request in MemberLibrary.instance.requests) {
      final reqDate = request.requestedAt ?? DateTime.now();
      final ageDays = today
          .difference(DateTime(reqDate.year, reqDate.month, reqDate.day))
          .inDays;
      final group = ageDays <= 0
          ? _NotificationGroup.today
          : ageDays <= 7
          ? _NotificationGroup.thisWeek
          : _NotificationGroup.earlier;

      items.add(
        _NotificationItem(
          id: '$account-friend-${request.id}',
          type: _NotificationType.friendRequest,
          group: group,
          date: reqDate,
          category: 'PERMINTAAN TEMAN',
          title: '${request.name} ingin berteman',
          subtitle: request.memberCode.isEmpty ? 'Lihat permintaan pertemanan' : '${request.memberCode} • ${request.zone}',
        ),
      );
    }

    return items;
  }

  void _onTapItem(BuildContext context, _NotificationItem item) {
    _markRead(item.id);
    switch (item.type) {
      case _NotificationType.dueSoon:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BorrowingListPage()),
        );
      case _NotificationType.reservation:
        Navigator.pushNamed(context, AppRoutes.bookReservations);
      case _NotificationType.friendRequest:
        Navigator.pushNamed(context, AppRoutes.friends, arguments: 1);
    }
  }

  void _onNavSelected(BuildContext context, int index) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainView(initialIndex: index)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();

    return ValueListenableBuilder<int>(
      valueListenable: MemberLibrary.instance,
      builder: (context, _, _) {
        return ValueListenableBuilder<Set<String>>(
          valueListenable: readIds,
          builder: (context, read, _) {
            final items = _buildItems(vm);
            final unread = items
                .where((item) => !read.contains(item.id))
                .length;

            final todayItems = items
                .where((i) => i.group == _NotificationGroup.today)
                .toList();
            final weekItems = items
                .where((i) => i.group == _NotificationGroup.thisWeek)
                .toList();
            final earlierItems = items
                .where((i) => i.group == _NotificationGroup.earlier)
                .toList();

            return Scaffold(
              backgroundColor: _bg,
              bottomNavigationBar: UserBottomNav(
                selectedIndex: 0,
                onSelected: (index) => _onNavSelected(context, index),
              ),
              body: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: _buildHeader(context, unread),
                    ),
                    Expanded(
                      child: vm.isLoading && items.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(color: _cyan),
                                  SizedBox(height: 12),
                                  Text(
                                    'Memuat notifikasi...',
                                    style: TextStyle(color: _textGrey),
                                  ),
                                ],
                              ),
                            )
                          : items.isEmpty
                          ? _buildEmptyState()
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              children: [
                                if (todayItems.isNotEmpty) ...[
                                  _buildSectionHeader('Hari Ini'),
                                  ...todayItems.map(
                                    (item) => _buildCard(
                                      context,
                                      item,
                                      !read.contains(item.id),
                                    ),
                                  ),
                                ],
                                if (weekItems.isNotEmpty) ...[
                                  _buildSectionHeader('Minggu Ini'),
                                  ...weekItems.map(
                                    (item) => _buildCard(
                                      context,
                                      item,
                                      !read.contains(item.id),
                                    ),
                                  ),
                                ],
                                if (earlierItems.isNotEmpty) ...[
                                  _buildSectionHeader('Sebelumnya'),
                                  ...earlierItems.map(
                                    (item) => _buildCard(
                                      context,
                                      item,
                                      !read.contains(item.id),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                const Center(
                                  child: Text(
                                    'Kamu sudah melihat semua notifikasi',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, int unread) {
    return Row(
      children: [
        Material(
          color: _cardBg,
          shape: const CircleBorder(side: BorderSide(color: _cardBorder)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.maybePop(context),
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.chevron_left_rounded,
                color: _textPrimary,
                size: 24,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Notifikasi',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                unread > 0 ? '$unread belum dibaca' : 'Semua sudah dibaca',
                style: const TextStyle(color: _textGrey, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: _textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    _NotificationItem item,
    bool isUnread,
  ) {
    final month = _months[item.date.month - 1];
    final day = item.date.day.toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: isUnread ? _unreadCardBg : _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isUnread ? _cyan.withValues(alpha: 0.45) : _cardBorder,
            width: isUnread ? 1.2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _onTapItem(context, item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 58,
                  decoration: BoxDecoration(
                    color: _dateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _dateBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        month,
                        style: const TextStyle(
                          color: _cyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        day,
                        style: const TextStyle(
                          color: _cyan,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.category,
                        style: const TextStyle(
                          color: _cyan,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _textGrey,
                          fontSize: 12.5,
                          height: 1.35,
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
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_none_rounded, color: _cyan, size: 46),
            SizedBox(height: 14),
            Text(
              'Belum ada notifikasi',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Pengingat jatuh tempo, reservasi buku, dan permintaan teman akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textGrey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
