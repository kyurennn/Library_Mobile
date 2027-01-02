import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/text_scale.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/notification_model.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/main/widgets/user_bottom_nav.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:library_mobile/features/user/reservation/widgets/reservation_history_sheet.dart';

enum _NotificationGroup { today, thisWeek, earlier }

enum _NotificationType { dueSoon, reservation, room, friendRequest, general }

class _NotificationItem {
  final String id;
  final _NotificationType type;
  final _NotificationGroup group;
  final DateTime date;
  final String category;
  final String title;
  final String subtitle;
  final bool isRead;

  const _NotificationItem({
    required this.id,
    required this.type,
    required this.group,
    required this.date,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.isRead,
  });
}

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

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

  static _NotificationGroup _groupForDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final ageDays = today
        .difference(DateTime(date.year, date.month, date.day))
        .inDays;
    if (ageDays <= 0) return _NotificationGroup.today;
    if (ageDays <= 7) return _NotificationGroup.thisWeek;
    return _NotificationGroup.earlier;
  }

  static _NotificationItem _fromApi(NotificationModel model) {
    final (type, category) = switch (model.type) {
      'LOAN_DUE' || 'DUE_SOON' || 'OVERDUE' => (
        _NotificationType.dueSoon,
        'JATUH TEMPO',
      ),
      // Antrean buku dan ruangan memakai jenis yang sama, dibedakan dari key
      'RESERVATION' when model.key.startsWith('room-') => (
        _NotificationType.room,
        'RUANGAN',
      ),
      'RESERVATION' || 'BOOK_RESERVATION' => (
        _NotificationType.reservation,
        'RESERVASI',
      ),
      'FRIEND_REQUEST' || 'FRIEND' => (
        _NotificationType.friendRequest,
        'PERMINTAAN TEMAN',
      ),
      _ => (_NotificationType.general, 'INBOX'),
    };
    return _NotificationItem(
      id: model.id,
      type: type,
      group: _groupForDate(model.createdAt),
      date: model.createdAt,
      category: category,
      title: model.title,
      subtitle: model.message,
      isRead: model.isRead,
    );
  }

  // Semua pengingat dibuat server. Mode offline hanya menampilkan contoh.
  static List<_NotificationItem> _buildItems(MemberLibrary library) =>
      library.offline
      ? _offlineRequests(library.requests).toList()
      : library.notifications.map(_fromApi).toList();

  static Iterable<_NotificationItem> _offlineRequests(
    List<FriendModel> requests,
  ) sync* {
    for (final request in requests) {
      final reqDate = request.requestedAt ?? DateTime.now();

      yield _NotificationItem(
        id: 'friend-${request.id}',
        type: _NotificationType.friendRequest,
        group: _groupForDate(reqDate),
        date: reqDate,
        category: 'PERMINTAAN TEMAN',
        title: '${request.name} ingin berteman',
        subtitle: request.memberCode.isEmpty
            ? 'Lihat permintaan pertemanan'
            : '${request.memberCode} • ${request.zone}',
        isRead: true,
      );
    }
  }

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final _library = MemberLibrary.instance;

  @override
  void initState() {
    super.initState();
    _library.loadNotifications();
  }

  void _onTapItem(BuildContext context, _NotificationItem item) {
    _library.markNotificationRead(item.id);
    switch (item.type) {
      case _NotificationType.dueSoon:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BorrowingListPage()),
        );
      case _NotificationType.reservation:
        Navigator.pushNamed(context, AppRoutes.bookReservations);
      case _NotificationType.room:
        showReservationHistorySheet(context);
      case _NotificationType.friendRequest:
        Navigator.pushNamed(context, AppRoutes.friends, arguments: 1);
      case _NotificationType.general:
        break;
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
    return ListenableBuilder(
      listenable: _library,
      builder: (context, _) {
        final items = NotificationsView._buildItems(_library);
        final unread = items.where((item) => !item.isRead).length;

        final todayItems = items
            .where((i) => i.group == _NotificationGroup.today)
            .toList();
        final weekItems = items
            .where((i) => i.group == _NotificationGroup.thisWeek)
            .toList();
        final earlierItems = items
            .where((i) => i.group == _NotificationGroup.earlier)
            .toList();

        final error = _library.notificationsError;
        final loading =
            !_library.offline &&
            !_library.notificationsLoaded &&
            error == null;

        return Scaffold(
          backgroundColor: NotificationsView._bg,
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
                  child: items.isEmpty && error != null
                      ? _buildErrorState(error)
                      : items.isEmpty && loading
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                color: NotificationsView._cyan,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Memuat inbox...',
                                style: TextStyle(
                                  color: NotificationsView._textGrey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : items.isEmpty
                      ? _buildEmptyState()
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            if (error != null) _buildErrorNotice(error),
                            if (todayItems.isNotEmpty) ...[
                              _buildSectionHeader('Hari Ini'),
                              ...todayItems.map(
                                (item) => _buildCard(context, item),
                              ),
                            ],
                            if (weekItems.isNotEmpty) ...[
                              _buildSectionHeader('Minggu Ini'),
                              ...weekItems.map(
                                (item) => _buildCard(context, item),
                              ),
                            ],
                            if (earlierItems.isNotEmpty) ...[
                              _buildSectionHeader('Sebelumnya'),
                              ...earlierItems.map(
                                (item) => _buildCard(context, item),
                              ),
                            ],
                            const SizedBox(height: 12),
                            const Center(
                              child: Text(
                                'Kamu sudah melihat semua pesan inbox',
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
  }

  Widget _buildHeader(BuildContext context, int unread) {
    final markAll = unread == 0
        ? null
        : TextButton(
            onPressed: _library.markAllNotificationsRead,
            style: TextButton.styleFrom(
              foregroundColor: NotificationsView._cyan,
            ),
            child: const Text('Tandai semua'),
          );
    // Judul dan tombol tidak muat sebaris kalau teks di HP dibesarkan
    final stacked = textScaleOf(context) > 1.3;

    final title = Row(
      children: [
        Material(
          color: NotificationsView._cardBg,
          shape: const CircleBorder(
            side: BorderSide(color: NotificationsView._cardBorder),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.maybePop(context),
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.chevron_left_rounded,
                color: NotificationsView._textPrimary,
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
                  color: NotificationsView._textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                unread > 0 ? '$unread belum dibaca' : 'Semua sudah dibaca',
                style: const TextStyle(
                  color: NotificationsView._textGrey,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        if (!stacked && markAll != null) markAll,
      ],
    );
    if (!stacked || markAll == null) return title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [title, markAll],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: NotificationsView._textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, _NotificationItem item) {
    final isUnread = !item.isRead;
    final month = NotificationsView._months[item.date.month - 1];
    final day = item.date.day.toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: isUnread
            ? NotificationsView._unreadCardBg
            : NotificationsView._cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isUnread
                ? NotificationsView._cyan.withValues(alpha: 0.45)
                : NotificationsView._cardBorder,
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
                  constraints: const BoxConstraints(minWidth: 54, minHeight: 58),
                  decoration: BoxDecoration(
                    color: NotificationsView._dateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: NotificationsView._dateBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        month,
                        style: const TextStyle(
                          color: NotificationsView._cyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        day,
                        style: const TextStyle(
                          color: NotificationsView._cyan,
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
                          color: NotificationsView._cyan,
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
                          color: NotificationsView._textPrimary,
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
                          color: NotificationsView._textGrey,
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

  // Yang sudah termuat tetap tampil walau sebagian data gagal dimuat
  Widget _buildErrorNotice(String message) {
    return Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: AppColors.warning, fontSize: 13),
          ),
        ),
        TextButton(onPressed: _library.loadNotifications, child: const Text('Coba lagi')),
      ],
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: NotificationsView._cyan,
              size: 44,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              style: const TextStyle(
                color: NotificationsView._textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Periksa koneksi internet dan muat ulang.',
              textAlign: TextAlign.center,
              style: TextStyle(color: NotificationsView._textGrey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _library.loadNotifications,
              style: ElevatedButton.styleFrom(
                backgroundColor: NotificationsView._cyan,
                foregroundColor: Colors.white,
                minimumSize: const Size(160, 44),
              ),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              color: NotificationsView._cyan,
              size: 46,
            ),
            SizedBox(height: 14),
            Text(
              'Belum ada pesan inbox',
              style: TextStyle(
                color: NotificationsView._textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Pengingat jatuh tempo, antrean buku, reservasi ruangan, dan permintaan teman akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: NotificationsView._textGrey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
