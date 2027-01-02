import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/core/widgets/member_avatar.dart';
import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/main/widgets/user_bottom_nav.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:library_mobile/features/user/map/widgets/campus_map.dart';
import 'package:library_mobile/features/user/map/widgets/friend_avatar.dart';

// Halaman peta live interaktif Open Library Telkom University
class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;

  final LocationViewModel _location = LocationViewModel.instance;
  final TextEditingController _search = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final MapController _mapController = MapController();

  int _floorIndex = 0;
  String _query = '';
  LiveMapStyle _mapStyle = LiveMapStyle.standard;
  bool _navigating = false;

  // Kosong selama zona dari server belum termuat
  MapFloor? get _floor {
    final floors = _location.floors;
    return floors.isEmpty
        ? null
        : floors[_floorIndex.clamp(0, floors.length - 1)];
  }

  @override
  void initState() {
    super.initState();
    _location.syncAccount();
    _location.startLive();
  }

  @override
  void dispose() {
    _location.stopLive();
    _search.dispose();
    _scrollController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // Zona pertama yang cocok dengan kata pencarian
  MapZone? get _searchedZone {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final zone in _location.zones) {
      if (zone.name.toLowerCase().contains(q)) return zone;
    }
    return null;
  }

  MapZone? get _targetZone {
    final floor = _floor;
    return _searchedZone ??
        (floor == null ? null : _location.zoneByName(floor.zoneName));
  }

  List<LatLng> get _activeRoutePoints {
    if (!_navigating) return const [];
    // Tanpa posisi sendiri, rute dimulai dari titik pusat gedung
    final start = _location.activePoint ?? _location.library?.center;
    final end = _targetZone?.point;
    if (start == null || end == null || start == end) return const [];
    return [start, end];
  }

  void _moveCamera(LatLng target, {double? zoom}) {
    try {
      _mapController.move(target, zoom ?? _mapController.camera.zoom);
    } catch (_) {
      // Abaikan bila kamera peta belum selesai terpasang
    }
  }

  void _focusLibrary() {
    final library = _location.library;
    if (library == null) return;
    _moveCamera(library.center, zoom: CampusMap.defaultZoom);
  }

  void _toggleMapStyle() {
    setState(() {
      _mapStyle = _mapStyle == LiveMapStyle.standard
          ? LiveMapStyle.dark
          : LiveMapStyle.standard;
    });
    _notify(
      _mapStyle == LiveMapStyle.standard
          ? 'Tampilan peta: Standar (Terang)'
          : 'Tampilan peta: Mode Gelap',
    );
  }

  void _onSearch(String value) {
    final q = value.trim().toLowerCase();
    final floor = q.isEmpty
        ? -1
        : _location.floors.indexWhere(
            (f) => f.zoneName.toLowerCase().contains(q),
          );
    setState(() {
      _query = value;
      if (floor >= 0) _floorIndex = floor;
    });

    final matched = _searchedZone;
    if (matched != null) {
      _moveCamera(matched.point, zoom: 18.2);
    } else if (q.isEmpty) {
      _focusLibrary();
    }
  }

  // Dialog persetujuan privasi wajib muncul sebelum berbagi lokasi aktif
  Future<bool> _enableSharing() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Radiusnya harus disebut di persetujuan, jadi tunggu datanya dulu
    final library = _location.library;
    if (library == null) {
      _notify('Data perpustakaan belum termuat. Coba lagi sebentar.');
      return false;
    }
    final agreed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        scrollable: true,
        title: const Text(
          'Bagikan lokasimu?',
          style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Anggota lain hanya dapat melihat posisimu saat berada di area '
          '${library.name} (radius ${library.radiusLabel}). '
          'Jika kamu berada di '
          'luar radius, posisimu otomatis disembunyikan. Posisimu terus '
          'dikirim selama aplikasi terbuka, termasuk saat membuka halaman '
          'lain. Kamu juga bisa memilih tampil anonim untuk selain teman dan '
          'mematikannya kapan saja.',
          style: const TextStyle(color: _textGrey, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal', style: TextStyle(color: _textGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Setuju', style: TextStyle(color: _cyan)),
          ),
        ],
      ),
    );
    if (!mounted || agreed != true) return false;
    _location.startSharing();
    final point = _location.activePoint;
    if (point != null) _moveCamera(point, zoom: 18.0);
    return true;
  }

  Future<void> _toggleSharing(bool value) async {
    if (value) {
      await _enableSharing();
      return;
    }
    final removed = _location.stopSharing();
    setState(() => _navigating = false);
    _notify('Berbagi lokasi dimatikan.');
    if (await removed || !mounted || _location.isSharing) return;
    _notify('Posisimu belum terhapus di server. Akan hilang sendiri dalam 5 menit.');
  }

  Future<void> _openCheckIn() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_location.isSharing && !await _enableSharing()) return;
    if (!mounted) return;

    final zone = await showModalBottomSheet<MapZone>(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          top: 8,
          bottom: BottomPadding.of(sheetContext, minimum: 12),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Check-in Zona Manual',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              for (final zone in _location.zones)
                ListTile(
                  leading: const Icon(Icons.place_outlined, color: _cyan),
                  title: Text(
                    zone.name,
                    style: const TextStyle(color: _textPrimary, fontSize: 14),
                  ),
                  trailing: zone.name == _location.myZone?.name
                      ? const Icon(Icons.check, color: _green)
                      : null,
                  onTap: () => Navigator.pop(sheetContext, zone),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || zone == null) return;
    final error = _location.checkIn(zone);
    if (error != null) {
      _notify(error);
      return;
    }
    _moveCamera(zone.point, zoom: 18.2);
    _notify('Check-in di ${zone.name}');
  }

  void _showMyLocation() {
    final point = _location.activePoint;
    if (point == null) {
      _focusLibrary();
      _notify(switch (_location.gpsState) {
        GpsTrackingState.outsideRadius =>
          'Kamu berada di luar radius ${_location.library?.radiusLabel ?? ''}, '
              'sehingga tidak ditampilkan di peta.',
        GpsTrackingState.unavailable =>
          'GPS tidak tersedia. Nyalakan lokasi di HP dan izinkan aplikasi ini.',
        GpsTrackingState.off =>
          'Berbagi lokasi masih mati.',
        _ => 'Posisimu masih dicari, tunggu sebentar.',
      });
      return;
    }
    _moveCamera(point, zoom: 18.6);
    _notify('Kamu berada di ${_location.myZone?.name ?? _location.library?.name ?? 'perpustakaan'}');
  }

  void _toggleNavigation() {
    final target = _targetZone;
    if (target == null) {
      _notify('Daftar zona belum termuat.');
      return;
    }
    setState(() => _navigating = !_navigating);
    if (_navigating) {
      _moveCamera(target.point, zoom: 18.0);
      _notify('Menampilkan rute ke ${target.name}');
    } else {
      _notify('Navigasi rute dihentikan.');
    }
  }

  void _focusPerson(MapPerson person) {
    final zone = _location.zoneByName(person.zone);
    if (zone == null) return;
    _moveCamera(zone.point, zoom: 18.4);
    _notify('${person.name} · ${person.zone}');
  }

  void _onNavSelected(int index) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainView(initialIndex: index)),
      (route) => false,
    );
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        backgroundColor: _bg,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildNavigateBar(),
            UserBottomNav(selectedIndex: 0, onSelected: _onNavSelected),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + 12,
                16,
                12,
              ),
              child: _buildHeader(),
            ),
            const Divider(color: _cardBorder, height: 1),
            Expanded(
              child: ListenableBuilder(
                listenable: _location,
                builder: (context, _) {
                  final people = _location.visiblePeople(_query);

                  return Scrollbar(
                    controller: _scrollController,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTitleRow(),
                          const SizedBox(height: 10),
                          _buildSearchBar(),
                          const SizedBox(height: 14),
                          _buildPrivacyCard(),
                          if (_location.errorMessage != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _location.errorMessage!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _buildFloorTabs(),
                          const SizedBox(height: 12),
                          _buildFilterRow(),
                          const SizedBox(height: 12),
                          if (_location.library case final library?)
                            CampusMap(
                              library: library,
                              people: people,
                              userPoint: _location.activePoint,
                              userZone: _location.myZone,
                              userLabel: _location.isAnonymous
                                  ? 'Anda (Anonim)'
                                  : 'Lokasi Anda',
                              gpsStatusLabel: _location.statusChipLabel,
                              highlightZone: _searchedZone,
                              routePoints: _activeRoutePoints,
                              mapStyle: _mapStyle,
                              controller: _mapController,
                              onFocusLibrary: _focusLibrary,
                            )
                          else
                            _buildMapPlaceholder(),
                          const SizedBox(height: 16),
                          if (_floor != null) _buildZoneCard(_floor!),
                          const SizedBox(height: 22),
                          _buildPeopleSection(people),
                          const BottomPadding(minimum: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Pengganti peta selama titik gedung dari server belum ada
  Widget _buildMapPlaceholder() {
    final failed = _location.errorMessage != null;
    return Container(
      height: 360,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (failed)
            const Icon(Icons.map_outlined, color: _textGrey, size: 36)
          else
            const CircularProgressIndicator(color: _cyan),
          const SizedBox(height: 12),
          Text(
            failed
                ? 'Peta belum bisa dimuat. Dicoba lagi otomatis.'
                : 'Memuat peta...',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _textGrey, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyCard() {
    final sharing = _location.isSharing;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Berbagi Lokasi',
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      !sharing
                          ? 'Mati. Posisimu tidak terlihat.'
                          : _location.isOutsideRadius
                              ? 'Di luar radius ${_location.library?.radiusLabel ?? ''}. Posisimu disembunyikan dari peta.'
                              : _location.myZone != null
                                  ? 'Aktif di ${_location.myZone!.name}'
                                  : _location.gpsState ==
                                          GpsTrackingState.unavailable
                                      ? 'GPS tidak tersedia. Posisimu tidak dibagikan.'
                                      : 'Mencari posisimu...',
                      style: const TextStyle(color: _textGrey, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Switch(
                value: sharing,
                activeTrackColor: _cyan,
                onChanged: _toggleSharing,
              ),
            ],
          ),
          if (sharing) ...[
            const SizedBox(height: 8),
            const Text(
              'Tampil sebagai',
              style: TextStyle(color: _textGrey, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildChoice(
                  'Nama',
                  !_location.isAnonymous,
                  () => _location.setAnonymous(false),
                ),
                _buildChoice(
                  'Anonim',
                  _location.isAnonymous,
                  () => _location.setAnonymous(true),
                ),
                TextButton.icon(
                  onPressed: _openCheckIn,
                  icon: const Icon(Icons.pin_drop_outlined, size: 18),
                  label: const Text('Check-in Zona'),
                  style: TextButton.styleFrom(foregroundColor: _cyan),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Tampilkan:',
          style: TextStyle(color: _textGrey, fontSize: 12.5),
        ),
        _buildChoice(
          'Semua',
          _location.filter == VisibilityFilter.all,
          () => _location.setFilter(VisibilityFilter.all),
        ),
        _buildChoice(
          'Teman',
          _location.filter == VisibilityFilter.friends,
          () => _location.setFilter(VisibilityFilter.friends),
        ),
      ],
    );
  }

  Widget _buildChoice(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.subtle : AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _cyan : _cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? _cyan : _textGrey,
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _cyan.withValues(alpha: 0.5), width: 1.8),
          ),
          child: const MemberAvatar(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hi, ${MemberCard.firstName}!',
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
                MemberCard.headerLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _textGrey, fontSize: 12),
              ),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: MemberLibrary.instance,
          builder: (context, _) {
            final hasUnread =
                MemberLibrary.instance.unreadNotificationCount > 0;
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

  Widget _buildTitleRow() {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back, color: _textPrimary, size: 22),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: () {
            if (Navigator.canPop(context)) Navigator.pop(context);
          },
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _location.library?.name ?? 'Peta Perpustakaan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                _location.library?.address ?? 'Alamat belum termuat',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _textGrey, fontSize: 11.5),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Ganti gaya peta',
          icon: Icon(
            _mapStyle == LiveMapStyle.standard
                ? Icons.layers_outlined
                : Icons.layers_rounded,
            color: _mapStyle == LiveMapStyle.dark ? _cyan : _textPrimary,
            size: 22,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: _toggleMapStyle,
        ),
        IconButton(
          tooltip: 'Lokasi saya',
          icon: const Icon(
            Icons.my_location_outlined,
            color: _textPrimary,
            size: 22,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: _showMyLocation,
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, color: AppColors.textMuted, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: _onSearch,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              style: const TextStyle(color: _textPrimary, fontSize: 14),
              cursorColor: _cyan,
              decoration: const InputDecoration(
                hintText: 'Cari zona, rak buku, atau teman...',
                hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _search.clear();
                _onSearch('');
              },
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close, color: AppColors.textMuted, size: 20),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFloorTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (int i = 0; i < _location.floors.length; i++) ...[
            _buildFloorChip(i),
            if (i != _location.floors.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildFloorChip(int index) {
    final selected = index == _floorIndex;

    return InkWell(
      onTap: () {
        setState(() => _floorIndex = index);
        final zone = _location.zoneByName(_location.floors[index].zoneName);
        if (zone != null) _moveCamera(zone.point, zoom: 18.0);
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _cyan : _cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _cyan : _cardBorder,
          ),
        ),
        child: Text(
          _location.floors[index].tabLabel,
          style: TextStyle(
            color: selected ? Colors.white : _textGrey,
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildZoneCard(MapFloor floor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ZONA TERPILIH',
                  style: TextStyle(
                    color: _cyan,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  floor.zoneName,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.volume_off_outlined,
                        color: _textGrey,
                        size: 15,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        floor.ambience,
                        style: const TextStyle(
                          color: _textGrey,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.subtle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  floor.floorLabel,
                  style: const TextStyle(
                    color: _cyan,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                floor.availability,
                style: const TextStyle(
                  color: _green,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPeopleSection(List<MapPerson> people) {
    final friendsOnly = _location.filter == VisibilityFilter.friends;
    final title = friendsOnly ? 'Teman' : 'Anggota';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.people_outline, color: _textPrimary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$title di Perpustakaan (${people.length})',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(
                context,
              ).pushNamed(AppRoutes.friends, arguments: 2),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Tambah'),
              style: TextButton.styleFrom(foregroundColor: _cyan),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (people.isEmpty)
          Text(
            _query.isEmpty
                ? 'Belum ada yang berbagi lokasi.'
                : 'Tidak ada yang cocok dengan "$_query".',
            style: const TextStyle(color: _textGrey, fontSize: 12.5),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 18,
              children: [for (final person in people) _buildPersonItem(person)],
            ),
          ),
      ],
    );
  }

  Widget _buildPersonItem(MapPerson person) {
    return Tooltip(
      message: '${person.name} · ${person.zone}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _focusPerson(person),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              FriendAvatar(
                friend: person.toMapFriend(),
                size: 56,
                showOnline: true,
              ),
              const SizedBox(height: 8),
              Text(
                person.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                person.shortZone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textGrey, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavigateBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: _cardBg,
        border: Border(top: BorderSide(color: _cardBorder, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _toggleNavigation,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: _navigating ? AppColors.danger : _cyan,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(
                _navigating
                    ? Icons.close_rounded
                    : Icons.directions_walk_rounded,
                size: 20,
              ),
              label: Text(
                _navigating ? 'Hentikan Navigasi' : 'Mulai Navigasi Rute',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 48,
            height: 48,
            child: OutlinedButton(
              onPressed: _openCheckIn,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                side: const BorderSide(color: _cardBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Icon(
                Icons.pin_drop_outlined,
                color: _cyan,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
