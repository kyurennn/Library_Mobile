import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/loan_repository.dart';
import 'package:library_mobile/data/services/loan_service.dart';
import 'package:library_mobile/features/pegawai/view_models/pegawai_loans_view_model.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_main_view.dart';

class _FakeLoanService extends LoanService {
  _FakeLoanService({this.loans = const [], this.error});

  final List<LoanModel> loans;
  final Object? error;
  int callCount = 0;

  @override
  Future<List<LoanModel>> getAllLoans({String? status}) async {
    callCount++;
    if (error != null) throw error!;
    return loans;
  }
}

List<LoanModel> _sampleLoans() => const [
      LoanModel(
        id: 3,
        bookId: 12,
        memberId: 103,
        book: LoanBookSummary(
          id: 12,
          title: 'Clean Code',
          author: 'Robert C. Martin',
          shelf: 'Rak C-11',
        ),
        member: LoanMemberSummary(
          id: 103,
          name: 'Dimas Wijaya',
          username: 'dimas',
          memberCode: 'LIB-2026-0171',
        ),
        borrowedAt: '2026-12-21',
        durationDays: 14,
        dueAt: '2027-01-04',
        status: 'ACTIVE',
        lateDays: 0,
        fineAmount: 0,
        fineEstimate: 0,
      ),
      LoanModel(
        id: 1,
        bookId: 10,
        memberId: 101,
        book: LoanBookSummary(
          id: 10,
          title: 'Laskar Pelangi',
          author: 'Andrea Hirata',
          shelf: 'Rak B-09',
        ),
        member: LoanMemberSummary(
          id: 101,
          name: 'Kane Fukukitaru',
          username: 'kane',
          memberCode: 'LIB-2026-0142',
        ),
        borrowedAt: '2026-12-06',
        durationDays: 14,
        dueAt: '2026-12-20',
        status: 'ACTIVE',
        lateDays: 5,
        fineAmount: 0,
        fineEstimate: 5000,
      ),
      LoanModel(
        id: 2,
        bookId: 11,
        memberId: 102,
        book: LoanBookSummary(
          id: 11,
          title: 'Bumi Manusia',
          author: 'Pramoedya Ananta Toer',
          shelf: 'Rak B-03',
        ),
        member: LoanMemberSummary(
          id: 102,
          name: 'Siti Aisyah',
          username: 'siti',
          memberCode: 'LIB-2026-0168',
        ),
        borrowedAt: '2026-12-13',
        durationDays: 14,
        dueAt: '2026-12-27',
        status: 'ACTIVE',
        lateDays: 0,
        fineAmount: 0,
        fineEstimate: 0,
      ),
    ];

void main() {
  final fixedClock = DateTime(2026, 12, 25);

  setUp(() {
    AuthSession.instance.setSession(
      accessToken: 'fake-admin-token',
      user: const UserModel(
        id: 99,
        username: 'Agnes Tachyon',
        name: 'Agnes Tachyon',
        email: 'admin@athenaeum.id',
        role: 'ADMIN',
        staffCode: 'ADM-001',
      ),
    );
  });

  tearDown(() {
    AuthSession.instance.clear();
  });

  test('LoanRepository menyaring pinjaman aktif & mengurutkan jatuh tempo terdekat',
      () async {
    final mixed = [
      ..._sampleLoans(),
      const LoanModel(
        id: 99,
        bookId: 20,
        memberId: 105,
        borrowedAt: '2026-11-01',
        durationDays: 14,
        dueAt: '2026-11-15',
        returnedAt: '2026-11-14',
        status: 'RETURNED',
        lateDays: 0,
        fineAmount: 0,
        fineEstimate: 0,
      ),
    ];

    final repo = LoanRepository(loanService: _FakeLoanService(loans: mixed));
    final result = await repo.getActiveLoans(referenceDate: fixedClock);

    expect(result.length, 3);
    expect(result.map((l) => l.id).toList(), [1, 2, 3]);
  });

  test('LoanRepository menyediakan data contoh saat mode offline', () async {
    AuthSession.instance.startOffline(role: 'ADMIN');
    final repo = LoanRepository(loanService: _FakeLoanService());

    final result = await repo.getActiveLoans(referenceDate: fixedClock);
    expect(repo.isOfflineMode, isTrue);
    expect(result.length, greaterThanOrEqualTo(3));
    expect(result.first.isOverdue, isTrue);
  });

  test('Status jatuh tempo ikut berganti hari walau aplikasi tidak ditutup',
      () async {
    var now = DateTime(2026, 12, 26);
    final vm = PegawaiLoansViewModel(
      repository: LoanRepository(
        loanService: _FakeLoanService(loans: _sampleLoans()),
      ),
      clock: () => now,
    );
    await vm.loadLoans();
    final loan = vm.allActiveLoans.firstWhere((l) => l.id == 2);
    expect(vm.statusLabelOf(loan), '1 hari lagi');

    now = DateTime(2026, 12, 27);
    expect(vm.statusLabelOf(loan), 'Tenggat Hari Ini');
  });

  test('Keluar saat daftar masih dimuat tidak menimbulkan galat', () async {
    final vm = PegawaiLoansViewModel(
      repository: LoanRepository(
        loanService: _FakeLoanService(loans: _sampleLoans()),
      ),
    );
    final loading = vm.loadLoans();
    vm.dispose();
    await expectLater(loading, completes);
  });

  testWidgets('FR-13: menampilkan ringkasan & daftar peminjam aktif hanya baca',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = LoanRepository(
      loanService: _FakeLoanService(loans: _sampleLoans()),
    );
    final vm = PegawaiLoansViewModel(repository: repo, clock: () => fixedClock);

    await tester.pumpWidget(
      MaterialApp(home: PegawaiMainView(viewModel: vm)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agnes Tachyon'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('Pinjaman Buku Perpustakaan'), findsOneWidget);
    expect(find.text('PINJAMAN AKTIF'), findsOneWidget);
    expect(find.text('Laskar Pelangi'), findsOneWidget);
    expect(find.text('Kane Fukukitaru'), findsOneWidget);
    expect(find.text('Terlambat 5 hari'), findsOneWidget);
    expect(find.text('Rp 5.000'), findsWidgets);
    expect(find.text('6 Des 2026'), findsOneWidget);
    expect(find.text('20 Des 2026'), findsOneWidget);

    // Halaman hanya baca: tombol tambah dan pengembalian tidak boleh muncul
    expect(find.text('Tambah Peminjaman'), findsNothing);
    expect(find.text('Dikembalikan'), findsNothing);
  });

  testWidgets('FR-14: cari berdasarkan nama anggota/judul & filter terlambat',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = LoanRepository(
      loanService: _FakeLoanService(loans: _sampleLoans()),
    );
    final vm = PegawaiLoansViewModel(repository: repo, clock: () => fixedClock);

    await tester.pumpWidget(
      MaterialApp(home: PegawaiMainView(viewModel: vm)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Terlambat'));
    await tester.pumpAndSettle();

    expect(find.text('Laskar Pelangi'), findsOneWidget);
    expect(find.text('Bumi Manusia'), findsNothing);
    expect(find.text('Clean Code'), findsNothing);

    await tester.tap(find.text('Reset Filter'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Dimas');
    await tester.pumpAndSettle();

    expect(find.text('Clean Code'), findsOneWidget);
    expect(find.text('Laskar Pelangi'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Bumi');
    await tester.pumpAndSettle();

    expect(find.text('Bumi Manusia'), findsOneWidget);
    expect(find.text('Clean Code'), findsNothing);
  });

  testWidgets('LayoutBuilder adaptif pada layar lebar menampilkan 3 kartu statistik sejajar',
      (tester) async {
    tester.view.physicalSize = const Size(840, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = LoanRepository(
      loanService: _FakeLoanService(loans: _sampleLoans()),
    );
    final vm = PegawaiLoansViewModel(repository: repo, clock: () => fixedClock);

    await tester.pumpWidget(
      MaterialApp(home: PegawaiMainView(viewModel: vm)),
    );
    await tester.pumpAndSettle();

    expect(find.text('PINJAMAN AKTIF'), findsOneWidget);
    expect(find.text('TERLAMBAT KEMBALI'), findsOneWidget);
    expect(find.text('DENDA BERJALAN'), findsOneWidget);
  });

  testWidgets('Ketuk kartu pinjaman membuka lembar detail hanya baca',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = LoanRepository(
      loanService: _FakeLoanService(loans: _sampleLoans()),
    );
    final vm = PegawaiLoansViewModel(repository: repo, clock: () => fixedClock);

    await tester.pumpWidget(
      MaterialApp(home: PegawaiMainView(viewModel: vm)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Laskar Pelangi'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Sirkulasi Pinjaman'), findsOneWidget);
    expect(find.text('14 hari'), findsOneWidget);
    expect(find.text('Tutup'), findsOneWidget);
  });

  testWidgets('Menampilkan status error dan tombol Coba Lagi saat gagal muat',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = _FakeLoanService(
      error: const ApiException('Server sedang tidak dapat diakses.'),
    );
    final repo = LoanRepository(loanService: service);
    final vm = PegawaiLoansViewModel(repository: repo, clock: () => fixedClock);

    await tester.pumpWidget(
      MaterialApp(home: PegawaiMainView(viewModel: vm)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat data peminjaman'), findsOneWidget);
    expect(find.text('Server sedang tidak dapat diakses.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);

    await tester.ensureVisible(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(service.callCount, 2);
  });
}
