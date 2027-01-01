// Dijalankan oleh Library-Web/backend/test/run-member3-mobile.cjs dengan data uji terisolasi.
import 'dart:convert';
import 'dart:io';

import 'package:library_mobile/features/user/friends/views/friends_view.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:library_mobile/features/user/map/views/map_view.dart';
import 'package:library_mobile/features/user/map/widgets/campus_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/features/user/profile/views/profile_page.dart';
import 'package:library_mobile/features/user/saved/views/saved_view.dart';
import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:library_mobile/features/user/book_reservation/views/book_reservations_view.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:library_mobile/features/user/profile/views/reading_history_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalNetwork extends HttpOverrides {}

void main() {
  testWidgets('Flutter, NestJS dan PostgreSQL menjalankan alur anggota', (
    tester,
  ) async {
    final url = Uri.parse(ApiEndpoints.baseUrl);
    expect(url.host, '127.0.0.1');
    final env = Platform.environment;
    final tag = env['M3_TEST_TAG']!;
    final session = AuthSession.instance;
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = IOClient(_LocalNetwork().createHttpClient(null));
    addTearDown(client.close);
    final api = http.runWithClient(() => ApiClient.instance, () => client);
    final repo = BookRepository(
      bookService: BookService(client: api),
      loanService: LoanService(client: api),
    );
    final vm = CatalogViewModel(repository: repo);
    addTearDown(vm.dispose);
    addTearDown(session.clear);
    await tester.runAsync(() async {
      await AuthService(client: api).login(
        username: env['M3_TEST_USER']!,
        password: env['M3_TEST_PASS']!,
        role: 'MEMBER',
      );
      await vm.refresh();
    });
    expect(vm.hasLoaded, isTrue, reason: vm.errorMessage);
    expect(vm.isUsingFallback, isFalse);
    expect(vm.activeLoanCount, 1);
    expect(vm.finishedTitleCount, 1);
    expect(vm.outstandingFine, 2000);

    Future<void> settle() async {
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        if (!vm.isSubmitting &&
            !vm.isLoading &&
            i > 5 &&
            !tester.binding.hasScheduledFrame) {
          return;
        }
      }
      fail('Layar masih menunggu respons server.');
    }

    Future<void> page(Widget view) async {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(home: view),
        ),
      );
      await settle();
      expect(
        tester.takeException(),
        isNull,
        reason: view.runtimeType.toString(),
      );
    }

    Future<void> tap(String label) async {
      final finder = find.text(label).last;
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await settle();
    }

    // Anggota kedua memakai token sendiri tanpa mengubah sesi Flutter.
    late Map<String, String> otherHeaders;
    late int reservationId;
    await tester.runAsync(() async {
      final login = await api.post(
        ApiEndpoints.login,
        requireAuth: false,
        body: {
          'username': 'other$tag',
          'password': env['M3_TEST_PASS'],
          'role': 'MEMBER',
        },
      ) as Map<String, dynamic>;
      otherHeaders = {
        'Authorization': 'Bearer ${login['accessToken']}',
        'Content-Type': 'application/json',
      };
      final reservation = await client.post(
        Uri.parse(ApiEndpoints.bookReservations),
        headers: otherHeaders,
        body: jsonEncode({'bookId': vm.nextDue!.bookId}),
      );
      expect(reservation.statusCode, 201);
      reservationId = jsonDecode(reservation.body)['id'] as int;
      final friend = await client.post(
        Uri.parse(ApiEndpoints.friendRequests),
        headers: otherHeaders,
        body: jsonEncode({'memberId': session.currentUser!.id}),
      );
      expect(friend.statusCode, 201);
    });
    await page(const BorrowingListPage());
    expect(vm.nextDue!.hasOtherReservation, isTrue);
    expect(find.text('Perpanjang'), findsNothing);
    expect(
      find.text('Tidak bisa diperpanjang karena ada reservasi anggota lain.'),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      final cancelled = await client.delete(
        Uri.parse(ApiEndpoints.cancelBookReservation(reservationId)),
        headers: otherHeaders,
      );
      expect(cancelled.statusCode, 204);
    });
    await tester.tap(find.byTooltip('Segarkan peminjaman'));
    await settle();
    expect(vm.nextDue!.hasOtherReservation, isFalse);
    await tap('Perpanjang');
    expect(find.textContaining('Batas kembali baru'), findsOneWidget);
    await tap('Perpanjang');
    expect(vm.nextDue?.extendCount, 1);
    final waiting = vm.books.singleWhere((b) => b.title == '000 Antrean $tag');
    await page(DetailView(bookModel: waiting));
    await tester.tap(find.byTooltip('Simpan buku'));
    await settle();
    await tester.runAsync(MemberLibrary.instance.loadSaved);
    expect(MemberLibrary.instance.saved.single.id, waiting.id);
    await tap('Reservasi');
    await tester.runAsync(vm.refresh);
    expect(vm.myReservations.single.position, 1);
    await page(const BookReservationsView());
    expect(find.text('Nomor antrean 1 · Menunggu buku'), findsOneWidget);
    await tap('Batalkan Reservasi');
    await tap('Ya, batalkan');
    expect(vm.myReservations, isEmpty);

    await page(const FinePage());
    await tap('Bayar Sekarang');
    await tap('QRIS');
    await tap('Ajukan pembayaran Rp 2.000');
    // Denda baru lunas setelah petugas mengonfirmasi
    expect(vm.outstandingFine, 2000);
    await tester.runAsync(vm.refresh);
    await settle();
    expect(find.text('Menunggu Konfirmasi'), findsWidgets);
    expect(find.textContaining('via QRIS'), findsWidgets);
    await page(const ReadingHistoryView());
    expect(find.text('000 Riwayat $tag'), findsOneWidget);
    expect(find.text('000 Perpanjang $tag'), findsNothing);
    expect(vm.finishedTitleCount, 1);
    expect(vm.nextDue?.extendCount, 1);
    expect(vm.errorMessage, isNull);
    await page(const ProfilePage());
    expect(find.text('1 judul selesai'), findsOneWidget);
    expect(find.text('1 buku tersimpan'), findsOneWidget);
    // Info lokasi tersedia setelah modul library milik tim digabung.
    if (MemberLibrary.instance.info != null) {
      expect(find.text('Open Library Telkom University'), findsOneWidget);
    }
    expect(find.text('1 permintaan pertemanan menunggu'), findsOneWidget);
    await page(const FriendsView(initialTab: 1));
    expect(find.text('other$tag'), findsOneWidget);
    expect(find.text('Dina Kartika'), findsNothing);
    await tap('Terima');
    expect(MemberLibrary.instance.friends.single.name, 'other$tag');

    CampusMap.debugDisableTiles = true;
    LocationViewModel.disableDeviceGps = true;
    addTearDown(() {
      CampusMap.debugDisableTiles = false;
      LocationViewModel.disableDeviceGps = false;
      LocationViewModel.instance.reset();
    });
    // Hentikan denyut penanda yang berulang agar pengujian bisa menunggu frame terakhir.
    await page(const TickerMode(enabled: false, child: MapView()));
    expect(find.text('Open Library Telkom University'), findsOneWidget);
    expect(find.textContaining('Tersisa 12 Meja'), findsNothing);
    final location = LocationViewModel.instance;
    location.startSharing();
    expect(location.activePoint, isNull);
    expect(location.visiblePeople(), isEmpty);
    location.stopSharing();
    await page(const SavedView());
    expect(find.text('000 Antrean $tag'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus dari tersimpan'));
    await settle();
    await tester.runAsync(MemberLibrary.instance.loadSaved);
    expect(MemberLibrary.instance.saved, isEmpty);
    await tester.pumpWidget(const SizedBox());
    client.close();
    await tester.pump(const Duration(seconds: 16));
  });
}
