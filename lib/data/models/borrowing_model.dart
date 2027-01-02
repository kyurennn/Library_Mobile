import 'package:library_mobile/data/models/loan_rules.dart';
// Model data peminjaman buku & denda keterlambatan
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';

// Status peminjaman buku
enum BorrowStatus { active, overdue, returned }

// Status denda sebuah peminjaman
enum FineStatus {
  none, // tidak ada denda
  running, // buku belum kembali & sudah lewat batas → denda terus bertambah
  unpaid, // buku sudah kembali terlambat, denda belum dibayar
  submitted, // pembayaran diajukan, menunggu konfirmasi petugas
  paid, // denda sudah lunas
}

class BorrowingItem {
  final int id;
  // ID transaksi berbeda dari ID buku yang dikirim katalog.
  final int? bookId;
  final bool hasOtherReservation;
  final String title;
  final String author;
  final String category;
  final String? coverAsset;
  final String location;
  final DateTime borrowDate;
  DateTime dueDate;
  DateTime? returnDate;
  int extendCount;
  final int? serverFine;
  final int? serverLateDays;

  // Data pembayaran denda
  DateTime? finePaidDate;
  final DateTime? fineSubmittedDate;
  String? finePaymentMethod;

  final LoanRules? rules;
  // Kosong selama aturan dari server belum termuat
  static int? get finePerDay => LoanRules.active?.finePerDay;

  BorrowingItem({
    required this.id,
    this.rules,
    this.bookId,
    this.hasOtherReservation = false,
    required this.title,
    required this.author,
    required this.category,
    this.coverAsset,
    required this.location,
    required this.borrowDate,
    required this.dueDate,
    this.returnDate,
    this.extendCount = 0,
    this.serverFine,
    this.serverLateDays,
    this.finePaidDate,
    this.fineSubmittedDate,
    this.finePaymentMethod,
  });

  factory BorrowingItem.fromLoan(LoanModel loan, BookModel? book, {LoanRules? rules}) {
    final summary = loan.book;
    return BorrowingItem(
      id: loan.id,
      rules: rules,
      bookId: loan.bookId,
      extendCount: loan.renewalCount,
      hasOtherReservation: loan.hasOtherReservation,
      title: summary?.title ?? book?.title ?? 'Buku #${loan.bookId}',
      author: summary?.author ?? book?.author ?? '-',
      category: book?.categoryName ?? '-',
      coverAsset: book?.resolvedCover ?? summary?.resolvedCover,
      location: book?.fullLocation ?? summary?.shelf ?? '-',
      borrowDate: DateTime.parse(loan.borrowedAt),
      dueDate: DateTime.parse(loan.dueAt),
      returnDate: loan.returnedAt == null
          ? null
          : DateTime.parse(loan.returnedAt!),
      serverFine: loan.isActive ? loan.fineEstimate : loan.fineAmount,
      serverLateDays: loan.lateDays,
      finePaidDate: loan.finePaidAt,
      fineSubmittedDate: loan.fineSubmittedAt,
      finePaymentMethod:
          (loan.finePaymentMethod ?? loan.fineSubmittedMethod)?.label,
    );
  }

  // Tanggal hari ini tanpa jam, agar hitungan hari akurat
  static DateTime get today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  // ---------- Peminjaman ----------

  BorrowStatus get status {
    if (returnDate != null) return BorrowStatus.returned;
    if (lateDays > 0) return BorrowStatus.overdue;
    return BorrowStatus.active;
  }

  // Sisa hari (negatif jika terlambat)
  int get daysLeft => dueDate.difference(today).inDays;

  int get totalDays => dueDate.difference(borrowDate).inDays;

  // Progres masa pinjam (0.0 - 1.0)
  double get progress {
    if (totalDays <= 0) return 1;
    final used = today.difference(borrowDate).inDays;
    return (used / totalDays).clamp(0.0, 1.0);
  }

  bool get canExtend =>
      status == BorrowStatus.active &&
      rules != null && extendCount < rules!.maxRenewals &&
      !hasOtherReservation;

  DateTime get extendedDueDate => dueDate.add(Duration(days: rules!.renewalDays));

  // ---------- Denda ----------

  // Jumlah hari terlambat: dihitung sampai tanggal kembali,
  // atau sampai hari ini jika buku belum dikembalikan
  int get lateDays {
    if (serverLateDays != null) return serverLateDays!;
    final end = returnDate ?? today;
    final diff = end.difference(dueDate).inDays;
    return diff > 0 ? diff : 0;
  }

  int get fine => serverFine ?? lateDays * (rules?.finePerDay ?? 0);

  FineStatus get fineStatus {
    if (fine == 0) return FineStatus.none;
    if (finePaidDate != null) return FineStatus.paid;
    if (fineSubmittedDate != null) return FineStatus.submitted;
    if (returnDate == null) return FineStatus.running;
    return FineStatus.unpaid;
  }

  // Denda yang belum lunas, termasuk yang masih menunggu konfirmasi petugas
  int get outstandingFine => fineStatus == FineStatus.paid ? 0 : fine;

  // Data awal halaman Detail, yang lalu mengambil data lengkapnya dari server
  BookModel toBookModel() {
    return BookModel(
      id: bookId ?? id,
      title: title,
      author: author,
      categoryId: 0,
      categoryName: category,
      publishYear: 0,
      shelf: location,
      totalCopies: 0,
      activeLoans: 0,
      availableCopies: 0,
      status: 'UNAVAILABLE',
      coverUrl: coverAsset,
    );
  }
}
