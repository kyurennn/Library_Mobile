import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/dummy/room_dummy.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/services/room_service.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/main/widgets/user_bottom_nav.dart';
import 'package:library_mobile/features/user/reservation/widgets/category_tabs.dart';
import 'package:library_mobile/features/user/reservation/widgets/date_strip.dart';
import 'package:library_mobile/features/user/reservation/widgets/reservation_history_sheet.dart';
import 'package:library_mobile/features/user/reservation/widgets/room_card.dart';
import 'package:library_mobile/features/user/reservation/widgets/session_sheet.dart';

// Halaman Reservasi Ruangan (terhubung ke GET /api/rooms/availability?date=... & POST/GET /api/reservations)
class ReservationView extends StatefulWidget {
  const ReservationView({
    super.key,
    this.roomService,
    this.authSession,
    this.clock = ReservationDates.now,
  });

  final RoomService? roomService;
  final AuthSession? authSession;

  // Jam WIB saat ini, bisa diganti untuk pengujian
  final DateTime Function() clock;

  @override
  State<ReservationView> createState() => _ReservationViewState();
}

class _ReservationViewState extends State<ReservationView> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBorder = AppColors.border;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  late final RoomService _roomService;
  final ScrollController _scrollController = ScrollController();

  late List<DateTime> _days;
  late DateTime _selectedDate;
  String _category = 'Semua';
  List<Room> _rooms = const [];
  bool _loading = true;
  String? _error;

  // Nomor permintaan terakhir, supaya jawaban untuk tanggal lama diabaikan
  int _request = 0;

  AuthSession get _session => widget.authSession ?? AuthSession.instance;
  bool get _isOffline => _session.isOffline;

  @override
  void initState() {
    super.initState();
    _roomService = widget.roomService ?? RoomService();
    _days = ReservationDates.upcoming(from: widget.clock());
    _selectedDate = _days.first;
    _loadRooms();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    if (_isOffline) {
      setState(() {
        _rooms = RoomDummy.rooms;
        _loading = false;
        _error = null;
      });
      return;
    }

    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final fetched = await _roomService.getRooms(date: _selectedDate);
      if (!mounted || request != _request) return;
      setState(() {
        _rooms = fetched;
        _loading = false;
        if (!_categories.contains(_category)) {
          _category = 'Semua';
        }
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Gagal memuat ketersediaan ruangan dari server.';
        _loading = false;
      });
    }
  }

  // Jadwal tanggal sebelumnya langsung dibuang agar tidak terbaca sebagai
  // jadwal tanggal yang baru dipilih
  void _selectDate(DateTime date) {
    if (ReservationDates.isSameDay(date, _selectedDate)) return;
    setState(() {
      _selectedDate = date;
      _rooms = const [];
    });
    _loadRooms();
  }

  Future<void> _refresh() async {
    // Halaman bisa saja dibiarkan terbuka sampai lewat tengah malam
    final days = ReservationDates.upcoming(from: widget.clock());
    setState(() {
      _days = days;
      if (_selectedDate.isBefore(days.first)) {
        _selectedDate = days.first;
        _rooms = const [];
      }
    });

    await _loadRooms();
    if (mounted && _error != null && _rooms.isNotEmpty) _notify(_error!);
  }

  List<String> get _categories {
    final unique = <String>{'Semua'};
    for (final room in _rooms) {
      unique.add(room.category);
    }
    return unique.toList();
  }

  List<Room> get _filteredRooms {
    if (_category == 'Semua') return _rooms;
    return _rooms.where((r) => r.category == _category).toList();
  }

  void _onNavSelected(int index) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainView(initialIndex: index)),
      (route) => false,
    );
  }

  void _notify(String message, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess ? AppColors.success : null,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _openSessionPicker(Room room) async {
    final created = await showSessionSheet(
      context,
      // Dihitung ulang karena sesi bisa mulai selagi halaman ini terbuka
      room: room.onDate(_selectedDate, widget.clock()),
      date: _selectedDate,
      roomService: _roomService,
      authSession: _session,
    );
    if (!mounted || created == null) return;

    _notify(
      _isOffline
          ? 'Simulasi reservasi ${created.roomName} (${created.time}) dicatat.'
          : 'Reservasi ${created.roomName} (${created.time}) berhasil diajukan. Menunggu persetujuan petugas.',
      isSuccess: true,
    );
    if (!_isOffline) {
      _loadRooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final rooms = [
      for (final room in _filteredRooms) room.onDate(_selectedDate, now),
    ];

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        backgroundColor: _bg,
        bottomNavigationBar: UserBottomNav(
          selectedIndex: 0,
          onSelected: _onNavSelected,
        ),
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
            'Reservasi Ruangan',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: _loading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded, color: _textPrimary),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: Scrollbar(
            controller: _scrollController,
            child: ListView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                16,
                20,
                16,
                BottomPadding.of(context, minimum: 24),
              ),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                _buildTitle(),
                const SizedBox(height: 20),
                _buildDateHeader(),
                const SizedBox(height: 8),
                DateStrip(
                  days: _days,
                  selected: _selectedDate,
                  onChanged: _selectDate,
                ),
                const SizedBox(height: 16),
                if (_rooms.isNotEmpty) ...[
                  CategoryTabs(
                    categories: _categories,
                    selected: _category,
                    onChanged: (c) => setState(() => _category = c),
                  ),
                  const SizedBox(height: 18),
                ],
                if (_loading && _rooms.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    ),
                  )
                else if (_error != null && _rooms.isEmpty)
                  _buildErrorState()
                else if (rooms.isEmpty)
                  _buildEmptyState()
                else
                  for (final room in rooms) ...[
                    RoomCard(
                      room: room,
                      onPressed: () => _openSessionPicker(room),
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

  Widget _buildTitle() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: Text(
            'Pilih fasilitas & sesi belajarmu',
            style: TextStyle(color: _textGrey, fontSize: 13.5),
          ),
        ),
        TextButton.icon(
          onPressed: () => showReservationHistorySheet(
            context,
            roomService: _roomService,
            authSession: _session,
            clock: widget.clock,
            onChanged: _isOffline ? null : _loadRooms,
          ),
          icon: const Icon(Icons.history, color: AppColors.primary, size: 17),
          label: const Text(
            'Riwayat',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDateHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Pilih Tanggal',
          style: TextStyle(color: _textGrey, fontSize: 13),
        ),
        Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              color: _textPrimary,
              size: 14,
            ),
            const SizedBox(width: 6),
            Text(
              ReservationDates.monthYear(_selectedDate),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.danger,
            size: 36,
          ),
          const SizedBox(height: 10),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _textGrey, fontSize: 13),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
            style: ElevatedButton.styleFrom(minimumSize: const Size(140, 42)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Text(
          'Belum ada ruangan di kategori ini',
          style: TextStyle(color: _textGrey, fontSize: 14),
        ),
      ),
    );
  }
}
