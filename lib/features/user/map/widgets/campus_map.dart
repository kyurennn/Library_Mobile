import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/features/user/map/widgets/friend_avatar.dart';

enum LiveMapStyle { standard, dark }

// Peta live interaktif berbasis OpenStreetMap berpusat di Open Library Telkom University
class CampusMap extends StatefulWidget {
  final MapPlace library;
  final List<MapPerson> people;
  final LatLng? userPoint;
  final MapZone? userZone;
  final String userLabel;
  final String gpsStatusLabel;
  final MapZone? highlightZone;
  final List<LatLng> routePoints;
  final LiveMapStyle mapStyle;
  final MapController controller;
  final VoidCallback? onFocusLibrary;

  const CampusMap({
    super.key,
    required this.library,
    required this.people,
    required this.userPoint,
    required this.userZone,
    required this.userLabel,
    required this.gpsStatusLabel,
    required this.controller,
    this.highlightZone,
    this.routePoints = const [],
    this.mapStyle = LiveMapStyle.standard,
    this.onFocusLibrary,
  });

  // Nonaktifkan pemuatan tile jaringan saat widget test agar tidak gagal karena blokir HTTP test
  @visibleForTesting
  static bool debugDisableTiles = false;

  static const double defaultZoom = 18.2;
  static const double minZoom = 15.0;
  static const double maxZoom = 19.5;

  @override
  State<CampusMap> createState() => _CampusMapState();
}

class _CampusMapState extends State<CampusMap>
    with SingleTickerProviderStateMixin {
  static const Color _cyan = AppColors.primary;
  static const Color _accent = AppColors.accent;
  static const Color _green = AppColors.success;
  static const Color _chipBg = Color(0xF5FFFFFF);
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _border = AppColors.border;
  static const double _height = 360;

  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  // Titik gedung dari server bisa datang setelah peta terbuka
  @override
  void didUpdateWidget(CampusMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final center = widget.library.center;
    if (oldWidget.library.center == center) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.controller.move(center, widget.controller.camera.zoom);
      }
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _zoomBy(double delta) {
    final camera = widget.controller.camera;
    final nextZoom = (camera.zoom + delta).clamp(
      CampusMap.minZoom,
      CampusMap.maxZoom,
    );
    widget.controller.move(camera.center, nextZoom);
  }

  String get _tileUrl {
    switch (widget.mapStyle) {
      case LiveMapStyle.standard:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case LiveMapStyle.dark:
        return 'https://a.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.mapStyle == LiveMapStyle.dark;
    final userPoint = widget.userPoint;
    final highlight = widget.highlightZone;

    return Container(
      height: _height,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : AppColors.subtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: widget.controller,
              options: MapOptions(
                initialCenter: widget.library.center,
                initialZoom: CampusMap.defaultZoom,
                minZoom: CampusMap.minZoom,
                maxZoom: CampusMap.maxZoom,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                if (!CampusMap.debugDisableTiles)
                  TileLayer(
                    urlTemplate: _tileUrl,
                    userAgentPackageName: 'com.tubes.library_mobile',
                    maxNativeZoom: 19,
                  ),
                // Area radius geofence Open Library Telkom University
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: widget.library.center,
                      radius: widget.library.radiusMeters,
                      useRadiusInMeter: true,
                      color: _accent.withValues(alpha: isDark ? 0.14 : 0.12),
                      borderColor: _accent.withValues(alpha: 0.75),
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                if (widget.routePoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: widget.routePoints,
                        color: const Color(0xFF0284C7),
                        strokeWidth: 4.5,
                        borderColor: Colors.white,
                        borderStrokeWidth: 1.5,
                      ),
                    ],
                  ),
                // Ukuran marker tetap, jadi pembesaran teksnya dibatasi
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: MarkerLayer(
                    markers: [
                      _buildLibraryMarker(),
                      if (highlight != null) _buildHighlightMarker(highlight),
                      ..._buildPersonMarkers(),
                      if (userPoint != null) _buildUserMarker(userPoint),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Label lokasi perpustakaan di pojok kiri atas
          Positioned(
            top: 12,
            left: 12,
            right: 60,
            child: Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onFocusLibrary,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _chipBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _border),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadow,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_library_rounded,
                        color: _cyan,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${widget.library.shortAddress} · '
                          'Radius ${widget.library.radiusLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Tombol fokus ke gedung perpustakaan
          Positioned(
            top: 12,
            right: 12,
            child: Tooltip(
              message: 'Fokus ke Perpustakaan',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onFocusLibrary,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _chipBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: _border),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadow,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.explore_outlined,
                    color: _cyan,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
          // Kontrol perbesar / perkecil
          Positioned(bottom: 12, right: 12, child: _buildZoomControl()),
          // Status GPS & radius perpustakaan
          Positioned(bottom: 12, left: 12, right: 64, child: _buildStatusChip()),
        ],
      ),
    );
  }

  Marker _buildLibraryMarker() {
    return Marker(
      point: widget.library.center,
      width: 148,
      height: 54,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _cyan,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: AppColors.textPrimary.withValues(alpha: 0.22),
                  blurRadius: 6,
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.apartment_rounded, color: Colors.white, size: 12),
                SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Oplib Tel-U',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: _cyan,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ],
      ),
    );
  }

  Marker _buildHighlightMarker(MapZone zone) {
    return Marker(
      point: zone.point,
      width: 72,
      height: 72,
      child: Container(
        key: const ValueKey('zone-highlight'),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _cyan.withValues(alpha: 0.18),
          border: Border.all(color: _cyan, width: 2.2),
        ),
      ),
    );
  }

  List<Marker> _buildPersonMarkers() {
    // Geser sedikit koordinat jika beberapa anggota berada di zona yang sama
    final used = <String, int>{
      if (widget.userZone != null) widget.userZone!.name: 1,
    };
    final markers = <Marker>[];

    for (final person in widget.people) {
      final dummyZone = MapDummy.zoneByName(person.zone);
      final latitude = person.latitude ?? dummyZone?.latitude;
      final longitude = person.longitude ?? dummyZone?.longitude;
      if (latitude == null || longitude == null) continue;
      if (!widget.library.contains(LatLng(latitude, longitude))) continue;
      final index =
          used.update(person.zone, (v) => v + 1, ifAbsent: () => 1) - 1;
      final lngOffset = index * 0.00010 * (index.isEven ? 1 : -1);
      final latOffset = (index ~/ 2) * 0.00007;
      final point = LatLng(latitude + latOffset, longitude + lngOffset);

      markers.add(
        Marker(
          point: point,
          width: 96,
          height: 68,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: FriendAvatar(
                  friend: MapFriend(
                    name: person.name,
                    location: person.zone,
                    avatarAsset: person.avatarAsset,
                  ),
                  size: 38,
                  showOnline: true,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: _chipBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: person.isFriend
                        ? _cyan.withValues(alpha: 0.65)
                        : _border,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.shadow,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  person.shortName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return markers;
  }

  Marker _buildUserMarker(LatLng point) {
    return Marker(
      point: point,
      width: 120,
      height: 76,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF0284C7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: _cyan.withValues(alpha: 0.45),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Text(
              widget.userLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: 38,
            height: 38,
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                final t = _pulse.value;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 14 + 24 * t,
                      height: 14 + 24 * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _cyan.withValues(alpha: (1 - t) * 0.42),
                      ),
                    ),
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF0284C7),
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomControl() {
    return Container(
      width: 36,
      decoration: BoxDecoration(
        color: _chipBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _zoomButton(Icons.add, 'Perbesar', () => _zoomBy(0.8)),
          const Divider(color: _border, height: 1, thickness: 1),
          _zoomButton(Icons.remove, 'Perkecil', () => _zoomBy(-0.8)),
        ],
      ),
    );
  }

  Widget _zoomButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 34,
          child: Icon(icon, color: _textPrimary, size: 18),
        ),
      ),
    );
  }

  Widget _buildStatusChip() {
    final active = widget.userPoint != null;
    final dotColor = active ? _green : AppColors.textMuted;

    return Align(
      alignment: Alignment.bottomLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _chipBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _border),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                widget.gpsStatusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
