import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:provider/provider.dart';

import 'fixtures.dart';

// Server tiruan: pembayaran baru lunas setelah [confirmed] diisi petugas
class _Repository extends BookRepository {
  FinePaymentMethod? submitted;
  bool confirmed = false;

  LoanModel get loan => LoanModel.fromJson({
        'id': 1,
        'bookId': 1,
        'memberId': 4,
        'borrowedAt': '2026-01-01',
        'durationDays': 7,
        'dueAt': '2026-01-08',
        'returnedAt': '2026-01-10',
        'status': 'RETURNED',
        'lateDays': 2,
        'fineAmount': 2000,
        'fineEstimate': 2000,
        'fineSubmittedAt': submitted == null ? null : '2026-01-11T03:00:00.000Z',
        'fineSubmittedMethod': submitted?.code,
        'finePaidAt': confirmed ? '2026-01-12T03:00:00.000Z' : null,
        'finePaymentMethod': confirmed ? submitted?.code : null,
      });

  @override
  Future<LoanModel> payFine(int id, FinePaymentMethod method) async {
    submitted = method;
    return loan;
  }

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async =>
      LibrarySnapshot(
        books: const [],
        categories: const [],
        myLoans: [loan],
        rules: testRules,
      );
}

void main() {
  testWidgets('denda menunggu konfirmasi petugas sebelum tercatat lunas', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _Repository();
    final vm = CatalogViewModel(repository: repo);
    addTearDown(vm.dispose);
    await vm.refresh();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: const MaterialApp(home: FinePage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bayar Sekarang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan pembayaran Rp 2.000'));
    await tester.pumpAndSettle();

    expect(vm.borrowings.single.fineStatus, FineStatus.submitted);
    expect(vm.outstandingFine, 2000);
    expect(find.text('Menunggu Konfirmasi'), findsWidgets);
    expect(find.text('Pembayaranmu sedang dicek petugas.'), findsOneWidget);
    expect(find.textContaining('Tunggu konfirmasi petugas'), findsOneWidget);
    // Tidak bisa diajukan dua kali
    expect(find.text('Bayar Sekarang'), findsNothing);

    repo.confirmed = true;
    await vm.refresh();
    await tester.pumpAndSettle();
    expect(vm.borrowings.single.fineStatus, FineStatus.paid);
    expect(vm.outstandingFine, 0);
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('via QRIS'), findsOneWidget);
  });
}
