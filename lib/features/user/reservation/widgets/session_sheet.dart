import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/services/room_service.dart';
import 'package:library_mobile/features/user/reservation/widgets/date_strip.dart';

// Tampilkan sheet pilih sesi & ajukan reservasi ruangan ke API.
// Mengembalikan RoomReservationItem bila pengajuan berhasil, atau null bila dibatalkan.
Future<RoomReservationItem?> showSessionSheet(
  BuildContext context, {
  required Room room,
  required DateTime date,
  RoomService? roomService,
  AuthSession? authSession,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showGeneralDialog<RoomReservationItem?>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Tutup',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 300),
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (ctx, animation, _) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );

      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Latar gelap + blur, tekan untuk menutup
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(ctx).pop(),
                child: AnimatedBuilder(
                  animation: curved,
                  builder: (_, _) => ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 6 * curved.value,
                        sigmaY: 6 * curved.value,
                      ),
                      child: Container(
                        color: Colors.black.withValues(
                          alpha: 0.45 * curved.value,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(curved),
                child: SessionSheet(
                  room: room,
                  date: date,
                  roomService: roomService ?? RoomService(),
                  authSession: authSession ?? AuthSession.instance,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class SessionSheet extends StatefulWidget {
  final Room room;
  final DateTime date;
  final RoomService roomService;
  final AuthSession authSession;

  SessionSheet({
    super.key,
    required this.room,
    required this.date,
    RoomService? roomService,
    AuthSession? authSession,
  })  : roomService = roomService ?? RoomService(),
        authSession = authSession ?? AuthSession.instance;

  @override
  State<SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<SessionSheet> {
  static const Color _sheetBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _primary = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _subGrey = AppColors.textMuted;

  final _formKey = GlobalKey<FormState>();
  final _purposeController = TextEditingController();
  final _noteController = TextEditingController();

  int? _selectedIndex;
  late int _people;
  bool _submitting = false;
  String? _error;

  bool get _isOffline =>
      widget.authSession.isOffline;

  @override
  void initState() {
    super.initState();
    _people = widget.room.minCapacity;
    final pre = widget.room.preselectedIndex;
    if (pre != null &&
        pre >= 0 &&
        pre < widget.room.sessions.length &&
        widget.room.sessions[pre].isAvailable) {
      _selectedIndex = pre;
    } else {
      final firstAvailable =
          widget.room.sessions.indexWhere((session) => session.isAvailable);
      _selectedIndex = firstAvailable >= 0 ? firstAvailable : null;
    }
  }

  @override
  void dispose() {
    _purposeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _isToday =>
      ReservationDates.isSameDay(widget.date, ReservationDates.now());

  void _close([RoomReservationItem? result]) => Navigator.of(context).pop(result);

  // Server baru menolak setelah sesinya disetujui, jadi pengajuan yang sama
  // dan masih menunggu dicek dari sini
  Future<bool> _alreadyRequested(int slotId) async {
    try {
      final reservations = await widget.roomService.getMyReservations();
      final date = RoomService.formatDateOnly(widget.date);
      return reservations.any(
        (r) =>
            r.roomId == widget.room.apiId &&
            r.slotId == slotId &&
            r.date == date &&
            r.status != 'REJECTED',
      );
    } catch (_) {
      // Riwayat gagal dimuat, biarkan server yang memutuskan
      return false;
    }
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_selectedIndex == null) {
      setState(() => _error = 'Pilih salah satu sesi yang tersedia.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final session = widget.room.sessions[_selectedIndex!];
    if (!_isOffline && (widget.room.apiId == null || session.slotId == null)) {
      setState(() => _error = 'Muat ulang ruangan dan pilih sesi dari server.');
      return;
    }
    if (_isOffline) {
      _close(
        RoomReservationItem(
          id: 0,
          roomId: widget.room.apiId ?? 0,
          roomName: widget.room.name,
          slotId: session.slotId ?? 0,
          date: RoomService.formatDateOnly(widget.date),
          time: session.timeRange,
          people: _people,
          purpose: _purposeController.text.trim(),
          note: _noteController.text.trim().isEmpty
              ? null
              : _noteController.text.trim(),
          status: 'PENDING',
        ),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final alreadyRequested = await _alreadyRequested(session.slotId!);
      if (!mounted) return;
      if (alreadyRequested) {
        setState(() {
          _error = 'Sesi ini sudah kamu ajukan. Cek statusnya di Riwayat.';
          _submitting = false;
        });
        return;
      }

      final created = await widget.roomService.createReservation(
        roomId: widget.room.apiId!,
        slotId: session.slotId!,
        date: widget.date,
        people: _people,
        purpose: _purposeController.text,
        note: _noteController.text,
      );
      if (!mounted) return;
      _close(created);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal mengajukan reservasi ruangan. Coba lagi.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.92;

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: _sheetBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: _cardBorder, width: 1)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 16),
                      _buildDateCard(),
                      const SizedBox(height: 16),
                      _buildListHeader(),
                      const SizedBox(height: 10),
                      for (int i = 0; i < widget.room.sessions.length; i++) ...[
                        _buildSessionTile(i, widget.room.sessions[i]),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 8),
                      _buildPeopleStepper(),
                      const SizedBox(height: 12),
                      _buildPurposeFields(),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _buildInfoChips(),
                    ],
                  ),
                ),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.access_time, color: _primary, size: 14),
                  SizedBox(width: 6),
                  Text(
                    'PILIH SESI WAKTU',
                    style: TextStyle(
                      color: _primary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.room.name,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: _textGrey,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      widget.room.location,
                      style: const TextStyle(color: _textGrey, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _submitting ? null : () => _close(),
          icon: const Icon(Icons.close, color: _textGrey, size: 22),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Tutup',
        ),
      ],
    );
  }

  Widget _buildDateCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_today_outlined, color: _primary, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ReservationDates.fullDate(widget.date),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_isToday)
            const Text(
              'Hari Ini',
              style: TextStyle(
                color: _primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildListHeader() {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          const Text(
            'Daftar Sesi Tersedia',
            style: TextStyle(color: _textGrey, fontSize: 12.5),
          ),
          Text(
            'Durasi: ${widget.room.sessionHours} Jam / Sesi',
            style: const TextStyle(color: _textGrey, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionTile(int index, RoomSession session) {
    final isPassed = session.isPassed;
    final isDisabled = !session.isAvailable;
    final isSelected = _selectedIndex == index;

    final Color borderColor = isSelected ? _primary : _cardBorder;
    final Color dotColor = isDisabled
        ? _subGrey
        : (isSelected ? _primary : _green);

    final String statusText = isDisabled
        ? (isPassed ? 'Sudah Lewat' : 'Sudah Direservasi')
        : (isSelected ? 'Terpilih' : 'Tersedia');

    final Widget trailing;
    if (isDisabled) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPassed ? Icons.timer_off_outlined : Icons.lock_outline,
            color: _subGrey,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            isPassed ? 'Lewat' : 'Penuh',
            style: const TextStyle(color: _subGrey, fontSize: 12.5),
          ),
        ],
      );
    } else if (isSelected) {
      trailing = const Icon(Icons.check, color: _primary, size: 20);
    } else {
      trailing = const Text(
        'Pilih',
        style: TextStyle(
          color: _green,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    return Opacity(
      opacity: isDisabled ? 0.6 : 1,
      child: InkWell(
        onTap: isDisabled || _submitting
            ? null
            : () => setState(() {
                  _selectedIndex = index;
                  _error = null;
                }),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.subtle : AppColors.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.timeRange,
                      style: TextStyle(
                        color: isDisabled ? _subGrey : _textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        decoration: isDisabled
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        decorationColor: _subGrey,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.label} · $statusText',
                      style: TextStyle(
                        color: isSelected ? _primary : _textGrey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeopleStepper() {
    final canDec = _people > widget.room.minCapacity && !_submitting;
    final canInc = _people < widget.room.maxCapacity && !_submitting;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.group_outlined, color: _primary, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jumlah Peserta',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Kapasitas ${widget.room.capacityText}',
                  style: const TextStyle(color: _textGrey, fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Kurangi peserta',
            onPressed: canDec ? () => setState(() => _people--) : null,
            icon: const Icon(Icons.remove_circle_outline, size: 22),
            color: _primary,
          ),
          Text(
            '$_people',
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.bold,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          IconButton(
            tooltip: 'Tambah peserta',
            onPressed: canInc ? () => setState(() => _people++) : null,
            icon: const Icon(Icons.add_circle_outline, size: 22),
            color: _primary,
          ),
        ],
      ),
    );
  }

  Widget _buildPurposeFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _purposeController,
          enabled: !_submitting,
          textInputAction: TextInputAction.next,
          style: const TextStyle(color: _textPrimary, fontSize: 13.5),
          decoration: const InputDecoration(
            labelText: 'Keperluan Reservasi',
            hintText: 'Mis. Diskusi kelompok tugas akhir',
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? 'Keperluan reservasi wajib diisi'
              : null,
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _noteController,
          enabled: !_submitting,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          style: const TextStyle(color: _textPrimary, fontSize: 13.5),
          decoration: const InputDecoration(
            labelText: 'Catatan (opsional)',
            hintText: 'Mis. Membutuhkan proyektor atau spidol',
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoChips() {
    Widget chip(IconData icon, String text) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _cardBorder),
          ),
          child: Row(
            children: [
              Icon(icon, color: _textGrey, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _textPrimary, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        chip(
          Icons.group_outlined,
          'Kapasitas: ${widget.room.capacityText}',
        ),
        const SizedBox(width: 10),
        chip(
          Icons.timer_outlined,
          'Maks. Kuota: ${widget.room.maxQuotaHours} Jam',
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        BottomPadding.of(context, minimum: 12),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: OutlinedButton(
              onPressed: _submitting ? null : () => _close(),
              style: OutlinedButton.styleFrom(
                foregroundColor: _textPrimary,
                side: const BorderSide(color: _cardBorder),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Batal', style: TextStyle(fontSize: 14)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: ElevatedButton(
              onPressed:
                  _submitting || _selectedIndex == null ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            'Konfirmasi Sesi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 16),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
