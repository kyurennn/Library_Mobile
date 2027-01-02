import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/services/staff_service.dart';
import 'package:library_mobile/features/pegawai/widgets/staff_list_page.dart';

// Daftar reservasi ruangan. Petugas bisa menyetujui atau menolak, sedangkan
// admin hanya melihat karena server membatasinya untuk petugas.
class PegawaiReservationsView extends StatefulWidget {
  const PegawaiReservationsView({super.key, this.service});

  final StaffService? service;

  @override
  State<PegawaiReservationsView> createState() =>
      _PegawaiReservationsViewState();
}

class _PegawaiReservationsViewState extends State<PegawaiReservationsView> {
  static const _filters = {
    'PENDING': 'Menunggu',
    'APPROVED': 'Disetujui',
    'REJECTED': 'Ditolak',
  };

  late final _service = widget.service ?? StaffService();
  final _canReview = AuthSession.instance.currentUser?.role == 'STAFF';
  String _status = 'PENDING';
  List<RoomReservationItem> _items = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    List<RoomReservationItem> items = const [];
    String? error;
    try {
      items = await _service.getReservations(_status);
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Daftar reservasi gagal dimuat.';
    }
    // Filter bisa sudah diganti sebelum server menjawab
    if (!mounted || request != _request) return;
    setState(() {
      _items = items;
      _error = error;
      _loading = false;
    });
  }

  void _setStatus(String status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _items = const [];
      _loading = true;
    });
    _load();
  }

  Future<void> _review(RoomReservationItem item, {required bool approve}) async {
    final ok = await confirmStaffAction(
      context,
      title: approve ? 'Setujui reservasi?' : 'Tolak reservasi?',
      message:
          '${item.roomName} untuk ${item.requesterName}, '
          '${_dateOf(item)} pukul ${item.time}. Keputusan ini tidak bisa diubah.',
      action: approve ? 'Setujui' : 'Tolak',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    String message;
    try {
      await _service.reviewReservation(item.id, approve: approve);
      message = approve ? 'Reservasi disetujui.' : 'Reservasi ditolak.';
    } on ApiException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Reservasi gagal diproses. Coba lagi.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
    await _load();
  }

  String _dateOf(RoomReservationItem item) {
    final date = DateTime.tryParse(item.date);
    return date == null ? item.date : AppFormatters.formatDate(date);
  }

  @override
  Widget build(BuildContext context) {
    return StaffListPage(
      title: 'Reservasi Ruangan',
      loading: _loading,
      error: _error,
      emptyIcon: Icons.event_available_outlined,
      emptyText: switch (_status) {
        'APPROVED' => 'Belum ada reservasi yang disetujui.',
        'REJECTED' => 'Belum ada reservasi yang ditolak.',
        _ => 'Tidak ada reservasi yang menunggu.',
      },
      onRefresh: _load,
      header: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final MapEntry(:key, :value) in _filters.entries)
                  ChoiceChip(
                    label: Text(value),
                    selected: key == _status,
                    onSelected: (_) => _setStatus(key),
                  ),
              ],
            ),
            if (!_canReview)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Persetujuan dilakukan oleh petugas. Admin hanya bisa melihat.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                ),
              ),
          ],
        ),
      ),
      children: [for (final item in _items) _card(item)],
    );
  }

  Widget _card(RoomReservationItem item) {
    final note = item.note?.trim() ?? '';
    return StaffItemCard(
      title: item.roomName,
      subtitle: [
        item.requesterName,
        if (item.requesterCode.isNotEmpty) item.requesterCode,
      ].join(' · '),
      details: [
        (Icons.calendar_today_outlined, '${_dateOf(item)} · ${item.time}'),
        (Icons.people_outline, '${item.people} orang'),
        (Icons.subject, item.purpose),
        if (note.isNotEmpty) (Icons.sticky_note_2_outlined, note),
      ],
      actions: [
        if (_canReview && item.status == 'PENDING') ...[
          OutlinedButton(
            onPressed: _busy ? null : () => _review(item, approve: false),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              minimumSize: const Size(0, 44),
            ),
            child: const Text('Tolak'),
          ),
          FilledButton(
            onPressed: _busy ? null : () => _review(item, approve: true),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            child: const Text('Setujui'),
          ),
        ],
      ],
    );
  }
}
