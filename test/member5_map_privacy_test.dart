import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:library_mobile/features/user/map/views/map_view.dart';

void main() {
  final location = LocationViewModel.instance;

  setUp(() {
    location.reset();
    FriendDummy.reset();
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

  // Animasi denyut peta tidak pernah selesai, jadi tidak memakai pumpAndSettle
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('berbagi lokasi awalnya mati dan perlu persetujuan', (
    tester,
  ) async {
    await openMap(tester);
    expect(location.isSharing, isFalse);
    expect(find.text('Lokasi Anda'), findsNothing);
    expect(find.text('BLE Beacon Nonaktif'), findsOneWidget);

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
    expect(find.text('BLE Beacon Aktif'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(location.myZone, isNull);
    expect(find.text('Lokasi Anda'), findsNothing);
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

  testWidgets('filter teman, pencarian, zoom, dan tombol tambah', (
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

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;
    await tester.tap(find.byTooltip('Perbesar'));
    await settle(tester);
    expect(controller.value.getMaxScaleOnAxis(), greaterThan(1));
    await tester.tap(find.byTooltip('Perkecil'));
    await settle(tester);
    expect(controller.value.getMaxScaleOnAxis(), closeTo(1, 0.001));

    await tester.tap(find.text('Tambah'));
    await settle(tester);
    expect(find.text('Permintaan (2)'), findsOneWidget);
  });
}
