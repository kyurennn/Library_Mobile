import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/loan_rules.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/loan_service.dart';
import 'package:library_mobile/data/services/staff_service.dart';
import 'package:library_mobile/features/auth/login_view.dart';
import 'package:library_mobile/features/pegawai/view_models/pegawai_loans_view_model.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_fines_view.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_main_view.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_reservations_view.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final requests = <String>[];
  final reservations = <int, String>{};
  bool finePaid = false;
  bool rejectReview = false;
  late StaffService service;

  http.Response json(Object body, [int status = 200]) => http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  Map<String, Object?> loan(int id, {String? submittedAt, String? paidAt}) => {
        'id': id,
        'bookId': id,
        'memberId': 4,
        'book': {'id': id, 'title': 'Buku $id', 'author': 'A', 'shelf': 'B-1'},
        'member': {'id': 4, 'name': 'Raka', 'username': 'raka', 'memberCode': 'LIB-4'},
        'borrowedAt': '2026-12-01',
        'durationDays': 14,
        'dueAt': '2026-12-15',
        'returnedAt': '2026-12-17',
        'status': 'RETURNED',
        'lateDays': 2,
        'fineAmount': 2000,
        'fineEstimate': 2000,
        'fineSubmittedAt': submittedAt,
        'fineSubmittedMethod': submittedAt == null ? null : 'VA',
        'finePaidAt': paidAt,
      };

  Future<http.Response> server(http.Request request) async {
    final path = request.url.path.split('/api').last;
    requests.add('${request.method} $path');
    final review = RegExp(r'^/reservations/(\d+)/(approve|reject)$').firstMatch(path);
    if (review != null) {
      if (rejectReview) return json({'message': 'Reservasi sudah diproses.'}, 409);
      reservations[int.parse(review[1]!)] =
          review[2] == 'approve' ? 'APPROVED' : 'REJECTED';
      return json({});
    }
    switch (path) {
      case '/dashboard':
        return json({
          'stats': {
            'pendingReservations':
                reservations.values.where((s) => s == 'PENDING').length,
            'activeMembers': 12,
            'totalBooks': 13,
          },
        });
      case '/loans/rules':
        return json({
          'finePerDay': 1500,
          'maxActiveLoans': 3,
          'durations': [7, 14],
          'defaultDuration': 7,
          'maxRenewals': 1,
          'renewalDays': 7,
          'dueSoonDays': 3,
        });
      case '/reservations':
        return json([
          for (final MapEntry(:key, :value) in reservations.entries)
            if (value == request.url.queryParameters['status'])
              {
                'id': key,
                'name': 'Siti',
                'memberId': 'LIB-9',
                'room': 'Ruang $key',
                'date': '2027-01-05',
                'time': '08:00–10:00',
                'people': 3,
                'purpose': 'Diskusi tugas',
                'status': value,
              },
        ]);
      case '/loans/2/confirm-fine':
        finePaid = true;
        return json({});
      case '/loans':
        return json([
          loan(1),
          loan(3, submittedAt: '2026-12-20T03:00:00.000Z'),
          loan(
            2,
            submittedAt: '2026-12-18T03:00:00.000Z',
            paidAt: finePaid ? '2026-12-21T03:00:00.000Z' : null,
          ),
        ]);
    }
    return json({'message': 'Tidak ditemukan'}, 404);
  }

  void signIn(String role) => AuthSession.instance.setSession(
        accessToken: 'token',
        user: UserModel(
          id: 2,
          username: 'sari',
          name: 'Sari Dewi',
          email: 'sari@t.id',
          role: role,
          staffCode: 'STF-02',
          shift: 'PAGI',
          shiftTime: '08:00 - 13:00',
        ),
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    service = StaffService(client: ApiClient(client: MockClient(server)));
    requests.clear();
    reservations
      ..clear()
      ..addAll({1: 'PENDING', 2: 'PENDING', 3: 'APPROVED'});
    finePaid = false;
    rejectReview = false;
    signIn('STAFF');
  });

  tearDown(() {
    AuthSession.instance.clear();
    LoanRules.active = null;
  });

  testWidgets('petugas menyetujui dan menolak reservasi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: PegawaiReservationsView(service: service)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ruang 1'), findsOneWidget);
    expect(find.text('Ruang 3'), findsNothing);
    expect(find.text('Siti · LIB-9'), findsNWidgets(2));
    expect(find.text('5 Jan 2027 · 08:00–10:00'), findsNWidgets(2));

    await tester.tap(find.text('Setujui').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Batal'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.startsWith('PATCH')), isFalse);

    await tester.tap(find.text('Setujui').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Setujui'));
    await tester.pumpAndSettle();
    expect(requests, contains('PATCH /reservations/1/approve'));
    expect(find.text('Ruang 1'), findsNothing);

    await tester.tap(find.text('Tolak').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Tolak'));
    await tester.pumpAndSettle();
    expect(requests, contains('PATCH /reservations/2/reject'));
    expect(find.text('Tidak ada reservasi yang menunggu.'), findsOneWidget);

    await tester.tap(find.text('Disetujui'));
    await tester.pumpAndSettle();
    expect(find.text('Ruang 3'), findsOneWidget);
    expect(find.text('Setujui'), findsNothing);
  });

  testWidgets('alasan penolakan dari server ditampilkan', (tester) async {
    rejectReview = true;
    await tester.pumpWidget(
      MaterialApp(home: PegawaiReservationsView(service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Setujui').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Setujui'));
    await tester.pumpAndSettle();
    expect(find.text('Reservasi sudah diproses.'), findsOneWidget);
  });

  testWidgets('admin hanya melihat reservasi', (tester) async {
    signIn('ADMIN');
    await tester.pumpWidget(
      MaterialApp(home: PegawaiReservationsView(service: service)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ruang 1'), findsOneWidget);
    expect(find.text('Setujui'), findsNothing);
    expect(find.textContaining('Admin hanya bisa melihat'), findsOneWidget);
  });

  testWidgets('denda yang diajukan dikonfirmasi, yang terlama di atas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: PegawaiFinesView(service: service)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Buku 1'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Buku 2')).dy,
      lessThan(tester.getTopLeft(find.text('Buku 3')).dy),
    );

    await tester.tap(find.text('Konfirmasi Lunas').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Rp 2.000 dari Raka'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Konfirmasi'));
    await tester.pumpAndSettle();
    expect(requests, contains('PATCH /loans/2/confirm-fine'));
    expect(find.text('Buku 2'), findsNothing);
    expect(find.text('Buku 3'), findsOneWidget);
  });

  testWidgets('halaman utama menampilkan yang menunggu, akun bisa keluar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final catalog = CatalogViewModel();
    addTearDown(catalog.dispose);
    final vm = PegawaiLoansViewModel(
      loanService: _NoLoans(),
      staffService: service,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: catalog,
        child: MaterialApp(
          home: PegawaiMainView(viewModel: vm),
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 menunggu'), findsNWidgets(2));
    expect(find.text('12 anggota aktif · 13 judul di katalog'), findsOneWidget);
    expect(find.textContaining('Rp 1.500/hari per buku'), findsOneWidget);

    await tester.tap(find.byTooltip('Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Sari Dewi'), findsOneWidget);
    expect(find.text('STF-02'), findsOneWidget);
    expect(find.text('Pagi · 08:00 - 13:00'), findsOneWidget);

    await tester.tap(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(AuthSession.instance.isAuthenticated, isFalse);
    expect(find.byType(LoginView), findsOneWidget);
  });
}

class _NoLoans extends LoanService {
  @override
  Future<List<LoanModel>> getAllLoans({String? status}) async => const [];
}
