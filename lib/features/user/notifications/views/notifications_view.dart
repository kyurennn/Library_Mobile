import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/text_scale.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/notification_model.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/repositories/read_reminders.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/main/widgets/user_bottom_nav.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:provider/provider.dart';

enum _NotificationGroup { today, thisWeek, earlier }

enum _NotificationType { dueSoon, reservation, friendRequest, general }

class _NotificationItem {
  final String id;
  final _NotificationType type;
  final _NotificationGroup group;
  final DateTime date;
  final String category;
  final String title;
  final String subtitle;
  final bool isRead;
  final bool fromServer;

  const _NotificationItem({
    required this.id,
    required this.type,
    required this.group,
    required this.date,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.isRead,
    this.fromServer = false,
  });
}

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  // Didengarkan juga oleh Beranda, Peta, dan Profil supaya badge lonceng sama.
  static final ValueNotifier<Set<String>> readIds = ReadReminders.instance;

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

  static int unreadCount(CatalogViewModel vm) =>
      _buildItems(vm).where((item) => !item.isRead).length;

  @visibleForTesting
  static void resetReadState() {
    readIds.value = <String>{};
  }

  static _NotificationGroup _groupForDate(DateTime date) {
    final today = BorrowingItem.today;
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
      fromServer: true,
    );
  }

  // Server baru mengirim permintaan teman, jadi pengingat pinjaman dan antrean
  // disusun di sini dari data yang sudah dimuat aplikasi.
  static List<_NotificationItem> _buildItems(CatalogViewModel vm) {
    final library = MemberLibrary.instance;
    final account = AuthSession.instance.currentUser?.id ?? 'offline';
    return [
      ..._loanReminders(vm, account),
      ..._queueReminders(vm, account),
      if (library.offline)
        ..._offlineRequests(library.requests, account)
      else
        ...library.notifications.map(_fromApi),
    ];
  }

  // Buku yang terlambat atau batas kembalinya tinggal beberapa hari
  static Iterable<_NotificationItem> _loanReminders(
    CatalogViewModel vm,
    Object account,
  ) sync* {
    for (final loan in vm.borrowings) {
      if (loan.returnDate != null) continue;
      final isOverdue = loan.status == BorrowStatus.overdue;
      if (!isOverdue && loan.daysLeft > LoanModel.defaultDueSoonDays) continue;

      final dueDate = AppFormatters.formatDate(loan.dueDate);
      final subtitle = isOverdue
          ? 'Terlambat ${loan.lateDays} hari • ${loan.location}'
          : loan.daysLeft < 0
          ? 'Lewat batas kembali • ${loan.location}'
          : loan.daysLeft == 0
          ? 'Jatuh tempo hari ini • ${loan.location}'
          : 'Batas kembali $dueDate • Sisa ${loan.daysLeft} hari';
      // Tanggal dan status ikut di id, jadi setelah diperpanjang atau mulai
      // terlambat pengingatnya muncul lagi sebagai belum dibaca.
      final id =
          '$account-due-${loan.id}-$dueDate-${isOverdue ? 'telat' : 'segera'}';

      yield _NotificationItem(
        id: id,
        type: _NotificationType.dueSoon,
        group: isOverdue || loan.daysLeft <= 1
            ? _NotificationGroup.today
            : _NotificationGroup.thisWeek,
        date: loan.dueDate,
        category: 'JATUH TEMPO',
        title: loan.title,
        subtitle: subtitle,
        isRead: readIds.value.contains(id),
      );
    }
  }

  // Buku antrean yang sudah bisa diambil
  static Iterable<_NotificationItem> _queueReminders(
    CatalogViewModel vm,
    Object account,
  ) sync* {
    for (final reservation in vm.myReservations) {
      final book = vm.findBookById(reservation.book.id) ?? reservation.book;
      if (!reservation.canBorrow(book)) continue;
      final id = '$account-res-${reservation.id}';

      yield _NotificationItem(
        id: id,
        type: _NotificationType.reservation,
        group: _NotificationGroup.today,
        date: reservation.createdAt,
        category: 'RESERVASI',
        title: book.title,
        subtitle:
            'Buku sudah tersedia untuk diambil • Antrean #${reservation.position}',
        isRead: readIds.value.contains(id),
      );
    }
  }

  static Iterable<_NotificationItem> _offlineRequests(
    List<FriendModel> requests,
    Object account,
  ) sync* {
    for (final request in requests) {
      final reqDate = request.requestedAt ?? DateTime.now();
      final id = '$account-friend-${request.id}';

      yield _NotificationItem(
        id: id,
        type: _NotificationType.friendRequest,
        group: _groupForDate(reqDate),
        date: reqDate,
        category: 'PERMINTAAN TEMAN',
        title: '${request.name} ingin berteman',
        subtitle: request.memberCode.isEmpty
            ? 'Lihat permintaan pertemanan'
            : '${request.memberCode} • ${request.zone}',
        isRead: readIds.value.contains(id),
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
    if (item.fromServer) {
      _library.markNotificationRead(item.id);
    } else {
      ReadReminders.instance.add([item.id]);
    }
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
      case _NotificationType.general:
        break;
    }
  }

  void _onMarkAllRead(List<_NotificationItem> items) {
    ReadReminders.instance.add([
      for (final item in items)
        if (!item.fromServer) item.id,
    ]);
    _library.markAllNotificationsRead();
  }

  void _retry() {
    final vm = context.read<CatalogViewModel>();
    if (vm.errorMessage != null) vm.refresh();
    _library.loadNotifications();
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

    return ListenableBuilder(
      listenable: Listenable.merge([_library, NotificationsView.readIds]),
      builder: (context, _) {
        final items = NotificationsView._buildItems(vm);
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

        final error =
            _library.notificationsError ??
            (vm.isUsingFallback ? null : vm.errorMessage);
        final loading =
            (vm.isLoading && !vm.hasLoaded) ||
            (!_library.notificationsLoaded && error == null);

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
                  child: _buildHeader(context, unread, items),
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

  Widget _buildHeader(
    BuildContext context,
    int unread,
    List<_NotificationItem> items,
  ) {
    final markAll = unread == 0
        ? null
        : TextButton(
            onPressed: () => _onMarkAllRead(items),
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
        TextButton(onPressed: _retry, child: const Text('Coba lagi')),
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
              onPressed: _retry,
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
              'Pengingat jatuh tempo, reservasi buku, dan permintaan teman akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: NotificationsView._textGrey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
