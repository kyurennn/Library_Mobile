import 'package:flutter/material.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/services/staff_service.dart';
import 'package:library_mobile/features/pegawai/widgets/staff_list_page.dart';

// Pembayaran denda yang diajukan anggota dan menunggu dipastikan petugas
class PegawaiFinesView extends StatefulWidget {
  const PegawaiFinesView({super.key, this.service});

  final StaffService? service;

  @override
  State<PegawaiFinesView> createState() => _PegawaiFinesViewState();
}

class _PegawaiFinesViewState extends State<PegawaiFinesView> {
  late final _service = widget.service ?? StaffService();
  List<LoanModel> _loans = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<LoanModel> loans = const [];
    String? error;
    try {
      loans = await _service.getSubmittedFines();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Daftar pembayaran denda gagal dimuat.';
    }
    if (!mounted) return;
    setState(() {
      _loans = loans;
      _error = error;
      _loading = false;
    });
  }

  Future<void> _confirm(LoanModel loan) async {
    final amount = AppFormatters.formatCurrency(loan.fineAmount);
    final ok = await confirmStaffAction(
      context,
      title: 'Konfirmasi pembayaran?',
      message:
          'Pastikan $amount dari ${_nameOf(loan)} lewat ${_methodOf(loan)} '
          'sudah diterima. Setelah dikonfirmasi, denda ini tercatat lunas.',
      action: 'Konfirmasi',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    String message;
    try {
      await _service.confirmFine(loan.id);
      message = 'Denda ${_nameOf(loan)} sudah lunas.';
    } on ApiException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Konfirmasi gagal dikirim. Coba lagi.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
    await _load();
  }

  String _nameOf(LoanModel loan) => (loan.member?.name).orPlaceholder('Anggota');
  String _methodOf(LoanModel loan) => loan.fineSubmittedMethod?.label ?? '-';

  @override
  Widget build(BuildContext context) {
    return StaffListPage(
      title: 'Konfirmasi Denda',
      loading: _loading,
      error: _error,
      emptyIcon: Icons.verified_outlined,
      emptyText: 'Tidak ada pembayaran denda yang menunggu.',
      onRefresh: _load,
      children: [
        for (final loan in _loans)
          StaffItemCard(
            title: _nameOf(loan),
            subtitle: (loan.member?.memberCode ?? loan.member?.username)
                .orPlaceholder(),
            details: [
              (Icons.menu_book_outlined, (loan.book?.title).orPlaceholder()),
              (
                Icons.payments_outlined,
                '${AppFormatters.formatCurrency(loan.fineAmount)} · '
                    'terlambat ${loan.lateDays} hari',
              ),
              (
                Icons.schedule,
                'Diajukan ${AppFormatters.formatDate(loan.fineSubmittedAt!)} '
                    'lewat ${_methodOf(loan)}',
              ),
            ],
            actions: [
              FilledButton(
                onPressed: _busy ? null : () => _confirm(loan),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                child: const Text('Konfirmasi Lunas'),
              ),
            ],
          ),
      ],
    );
  }
}
