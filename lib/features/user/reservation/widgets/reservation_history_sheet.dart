import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/services/room_service.dart';
import 'package:library_mobile/features/user/reservation/widgets/date_strip.dart';

// Sheet riwayat reservasi ruangan milik anggota (GET & DELETE /api/reservations)
Future<void> showReservationHistorySheet(
  BuildContext context, {
  RoomService? roomService,
  AuthSession? authSession,
  DateTime Function() clock = ReservationDates.now,
  VoidCallback? onChanged,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ReservationHistorySheet(
      roomService: roomService ?? RoomService(),
      authSession: authSession ?? AuthSession.instance,
      clock: clock,
      onChanged: onChanged,
    ),
  );
}

class _ReservationHistorySheet extends StatefulWidget {
  const _ReservationHistorySheet({
    required this.roomService,
    required this.authSession,
    required this.clock,
    this.onChanged,
  });

  final RoomService roomService;
  final AuthSession authSession;
  final DateTime Function() clock;
  final VoidCallback? onChanged;

  @override
  State<_ReservationHistorySheet> createState() =>
      _ReservationHistorySheetState();
}

class _ReservationHistorySheetState extends State<_ReservationHistorySheet> {
  List<RoomReservationItem> _items = const [];
  bool _loading = true;
  String? _error;
  int? _cancellingId;
  String? _notice;
  bool _noticeIsError = false;

  bool get _isOffline => widget.authSession.isOffline;

  bool get _canCancelRole => !_isOffline && widget.authSession.isMember;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool keepNotice = false}) async {
    if (_isOffline) {
      setState(() {
        _loading = false;
        _items = const [];
        _error = null;
        if (!keepNotice) _notice = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      if (!keepNotice) _notice = null;
    });

    try {
      final list = await widget.roomService.getMyReservations();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat riwayat reservasi ruangan.';
        _loading = false;
      });
    }
  }

  Future<void> _confirmCancel(RoomReservationItem item, String dateText) async {
    if (_cancellingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        scrollable: true,
        title: const Text(
          'Batalkan reservasi?',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Reservasi ${item.roomName} pada $dateText (${item.time}) akan dibatalkan.',
          style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Kembali',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Ya, batalkan',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() {
      _cancellingId = item.id;
      _notice = null;
    });

    try {
      await widget.roomService.cancelReservation(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items.where((entry) => entry.id != item.id).toList();
        _cancellingId = null;
        _notice = 'Reservasi ${item.roomName} berhasil dibatalkan.';
        _noticeIsError = false;
      });
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _cancellingId = null;
        _notice = e.message;
        _noticeIsError = true;
      });
      if (e.statusCode == 404 || e.statusCode == 409) {
        await _load(keepNotice: true);
        widget.onChanged?.call();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cancellingId = null;
        _notice = 'Gagal membatalkan reservasi ruangan.';
        _noticeIsError = true;
      });
    }
  }

  (Color, Color) _statusColors(String status) => switch (status) {
        'APPROVED' => (AppColors.success, AppColors.successBg),
        'REJECTED' => (AppColors.danger, AppColors.dangerBg),
        _ => (AppColors.warning, AppColors.warningBg),
      };

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          BottomPadding.of(context, minimum: 20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Riwayat Reservasi Ruangan',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Segarkan riwayat',
                  onPressed: _loading || _cancellingId != null ? null : _load,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
              ],
            ),
            if (_notice != null) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _noticeIsError
                      ? AppColors.dangerBg
                      : AppColors.successBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (_noticeIsError
                            ? AppColors.danger
                            : AppColors.success)
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _notice!,
                  style: TextStyle(
                    color: _noticeIsError
                        ? AppColors.danger
                        : AppColors.success,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.dangerBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              )
            else if (_items.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.event_note_outlined,
                      color: AppColors.primary,
                      size: 40,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isOffline
                          ? 'Riwayat butuh koneksi online'
                          : 'Belum ada reservasi ruangan',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isOffline
                          ? 'Masuk dengan akun anggota untuk melihat status pengajuan ruanganmu.'
                          : 'Pilih ruangan dan sesi waktu untuk mengajukan reservasi pertamamu.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final item = _items[index];
                    final (fg, bg) = _statusColors(item.status);
                    final parsedDate = DateTime.tryParse(item.date);
                    final dateText = parsedDate != null
                        ? AppFormatters.formatDate(parsedDate)
                        : item.date;
                    final canCancel =
                        _canCancelRole && item.canCancelAt(now);
                    final isCancelling = _cancellingId == item.id;

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.roomName,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  item.statusLabel,
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$dateText · ${item.time} · ${item.people} orang',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Keperluan: ${item.purpose}',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12.5,
                            ),
                          ),
                          if (item.note != null && item.note!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Catatan: ${item.note}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (canCancel) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: _cancellingId != null
                                    ? null
                                    : () => _confirmCancel(item, dateText),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  side: BorderSide(
                                    color: AppColors.danger
                                        .withValues(alpha: 0.45),
                                  ),
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                icon: isCancelling
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.danger,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.cancel_outlined,
                                        size: 16,
                                      ),
                                label: Text(
                                  isCancelling
                                      ? 'Membatalkan...'
                                      : 'Batalkan Reservasi',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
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
}
