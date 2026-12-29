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

// Halaman Daftar Ruangan (terhubung ke GET /api/rooms dengan cadangan mode offline)
class RoomsView extends StatefulWidget {
  const RoomsView({
    super.key,
    this.roomService,
    this.authSession,
  });

  final RoomService? roomService;
  final AuthSession? authSession;

  @override
  State<RoomsView> createState() => _RoomsViewState();
}

class _RoomsViewState extends State<RoomsView> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  late final RoomService _roomService;
  final ScrollController _scrollController = ScrollController();

  List<Room> _rooms = const [];
  String _selectedCategory = 'Semua';
  bool _loading = true;
  String? _error;

  AuthSession get _session => widget.authSession ?? AuthSession.instance;
  bool get _isOffline => _session.isOffline;

  @override
  void initState() {
    super.initState();
    _roomService = widget.roomService ?? RoomService();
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

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final fetched = await _roomService.getRooms();
      if (!mounted) return;
      setState(() {
        _rooms = fetched;
        _loading = false;
        if (!_categories.contains(_selectedCategory)) {
          _selectedCategory = 'Semua';
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat daftar ruangan dari server.';
        _loading = false;
      });
    }
  }

  // Daftar lama tetap tampil, jadi kegagalannya diberitahukan lewat pesan
  Future<void> _refresh() async {
    await _loadRooms();
    if (!mounted || _error == null || _rooms.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(_error!)));
  }

  List<String> get _categories {
    final unique = <String>{'Semua'};
    for (final room in _rooms) {
      unique.add(room.category);
    }
    return unique.toList();
  }

  List<Room> get _filteredRooms {
    if (_selectedCategory == 'Semua') return _rooms;
    return _rooms.where((room) => room.category == _selectedCategory).toList();
  }

  void _onNavSelected(int index) {
    if (index == 0 && Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainView(initialIndex: index)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rooms = _filteredRooms;

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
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
            'Daftar Ruangan',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Muat ulang ruangan',
              onPressed: _loading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded, color: _textPrimary),
            ),
          ],
        ),
        bottomNavigationBar: UserBottomNav(
          selectedIndex: 0,
          onSelected: _onNavSelected,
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
                16,
                16,
                BottomPadding.of(context, minimum: 20),
              ),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                if (_rooms.isNotEmpty) ...[
                  CategoryTabs(
                    categories: _categories,
                    selected: _selectedCategory,
                    onChanged: (category) {
                      setState(() => _selectedCategory = category);
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                if (_loading && _rooms.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 64),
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
                  ...rooms.map(
                    (room) => Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: _buildRoomCard(room),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoomCard(Room room) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 145,
            width: double.infinity,
            child: Image.asset(
              room.imageAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: AppColors.subtle,
                child: const Icon(
                  Icons.meeting_room_outlined,
                  color: _textGrey,
                  size: 40,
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
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: _textGrey,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        room.location,
                        style: const TextStyle(color: _textGrey, fontSize: 12),
                      ),
                    ),
                    Text(
                      room.capacityText,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  room.name,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: room.facilities.map((facility) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.subtle,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        facility,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 11.5,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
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
            onPressed: _loadRooms,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(140, 42),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40.0),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.meeting_room_outlined, size: 48, color: _textGrey),
            SizedBox(height: 12),
            Text(
              'Tidak ada ruangan pada kategori ini',
              style: TextStyle(color: _textGrey, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
