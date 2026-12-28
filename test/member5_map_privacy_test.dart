import 'package:library_mobile/core/network/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:library_mobile/features/user/map/views/map_view.dart';
import 'package:library_mobile/features/user/map/widgets/campus_map.dart';

void main() {
  final location = LocationViewModel.instance;

  setUp(() {
    AuthSession.instance.startOffline();
    CampusMap.debugDisableTiles = true;
    LocationViewModel.disableDeviceGps = true;
    location.reset();
    FriendDummy.reset();
  });

  tearDown(() {
    AuthSession.instance.clear();
    CampusMap.debugDisableTiles = false;
    LocationViewModel.disableDeviceGps = false;
  });

  Future<void> openMap(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: MapView(),
      ),
    );
    await tester.pump();
  }

  // Animasi denyut marker tidak berhenti otomatis, jadi gunakan pump bertahap
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('peta live berpusat di Open Library Telkom University dan berbagi lokasi awalnya mati', (
    tester,
  ) async {
    await openMap(tester);

    expect(find.text(MapDummy.libraryName), findsOneWidget);
    expect(find.text(MapDummy.libraryAddress), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);

    final mapWidget = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(
      mapWidget.options.initialCenter.latitude,
      closeTo(MapDummy.libraryCenter.latitude, 0.0001),
    );
    expect(
      mapWidget.options.initialCenter.longitude,
      closeTo(MapDummy.libraryCenter.longitude, 0.0001),
    );

    expect(location.isSharing, isFalse);
    expect(find.text('Lokasi Anda'), findsNothing);
    expect(find.text('GPS Nonaktif'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.text('Batal'));
    await settle(tester);
    expect(location.isSharing, isFalse);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.text('Setuju'));
    await settle(tester);
    expect(location.isSharing, isTrue);
    expect(find.text('Lokasi Anda'), findsOneWidget);
    expect(find.text('GPS Aktif · Area Perpustakaan'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(location.myZone, isNull);
    expect(find.text('Lokasi Anda'), findsNothing);
  });

  testWidgets('pengguna di luar radius 50m tidak ditampilkan di peta', (
    tester,
  ) async {
    await openMap(tester);
    location.startSharing();
    await settle(tester);
    expect(find.text('Lokasi Anda'), findsOneWidget);

    // Pindahkan GPS sekitar ~300m di luar radius Gedung Manterawu
    location.applyCoordinates(-6.97420, 107.63050);
    await settle(tester);

    expect(location.isOutsideRadius, isTrue);
    expect(location.activePoint, isNull);
    expect(find.text('Lokasi Anda'), findsNothing);
    expect(find.text('Di luar radius 50m · Tersembunyi'), findsOneWidget);

    // Masuk kembali ke dalam radius 50m -> marker muncul lagi
    location.applyCoordinates(-6.97146, 107.63200);
    await settle(tester);

    expect(location.isOutsideRadius, isFalse);
    expect(location.activePoint, isNotNull);
    expect(find.text('Lokasi Anda'), findsOneWidget);
  });

  testWidgets('tampil anonim dan check-in zona manual', (tester) async {
    await openMap(tester);
    location.startSharing();
    await settle(tester);

    await tester.tap(find.text('Anonim').first);
    await settle(tester);
    expect(find.text('Anda (Anonim)'), findsOneWidget);

    await tester.tap(find.text('Check-in Zona'));
    await settle(tester);
    await tester.tap(find.text('Ruang Diskusi · Lantai 2'));
    await settle(tester);
    expect(location.myZone!.name, 'Ruang Diskusi · Lantai 2');
  });

  testWidgets('filter teman, pencarian, zoom peta live, navigasi rute, dan tombol tambah', (
    tester,
  ) async {
    await openMap(tester);
    expect(find.text('Anggota di Perpustakaan (6)'), findsOneWidget);

    await tester.tap(find.text('Teman'));
    await settle(tester);
    expect(find.text('Teman di Perpustakaan (3)'), findsOneWidget);

    FriendDummy.removeFriend('f1');
    await settle(tester);
    expect(find.text('Teman di Perpustakaan (2)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sarah');
    await settle(tester);
    expect(find.text('Teman di Perpustakaan (1)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'rak');
    await settle(tester);
    expect(find.byKey(const ValueKey('zone-highlight')), findsOneWidget);

    final mapWidget = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final controller = mapWidget.mapController!;
    final beforeZoom = controller.camera.zoom;

    await tester.tap(find.byTooltip('Perbesar'));
    await settle(tester);
    expect(controller.camera.zoom, greaterThan(beforeZoom));

    await tester.tap(find.byTooltip('Perkecil'));
    await settle(tester);
    expect(controller.camera.zoom, closeTo(beforeZoom, 0.01));

    await tester.tap(find.text('Mulai Navigasi Rute'));
    await settle(tester);
    expect(find.text('Hentikan Navigasi'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await settle(tester);
    expect(find.text('Permintaan (2)'), findsOneWidget);
  });
}
