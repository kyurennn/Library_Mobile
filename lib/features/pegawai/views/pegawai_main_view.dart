import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/core/utils/text_scale.dart';
import 'package:library_mobile/core/widgets/book_cover.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/features/pegawai/view_models/pegawai_loans_view_model.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_fines_view.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_reservations_view.dart';
import 'package:provider/provider.dart';

// Batas lebar layar untuk pindah dari scroll horizontal ke 3 kolom
const double _wideBreakpoint = 680.0;
const double _maxContentWidth = 960.0;

// Palet warna terang Soft Daylight Academic untuk pantau sirkulasi
class _AthenaeumPalette {
  _AthenaeumPalette._();

  static const Color bg = AppColors.bg;
  static const Color topBar = AppColors.card;
  static const Color card = AppColors.card;
  static const Color inner = AppColors.subtleAlt;
  static const Color border = AppColors.border;
  static const Color inputBorder = AppColors.borderStrong;
  static const Color textPrimary = AppColors.textPrimary;
  static const Color textSecondary = AppColors.textSecondary;
  static const Color textMuted = AppColors.textMuted;
  static const Color textSoft = Color(0xFF334155);
  static const Color cyan = AppColors.primary;
  static const Color cyanBright = AppColors.accent;
  static const Color red = AppColors.danger;
  static const Color redGlow = AppColors.danger;
  static const Color amber = AppColors.warning;
  static const Color blue = AppColors.accent;
  static const Color blueBadge = AppColors.accentDark;
  static const Color blueGlow = AppColors.accent;
  static const Color avatarBg = AppColors.subtle;
  static const Color avatarBorder = AppColors.border;
}

// Halaman pantau peminjaman aktif untuk admin dan petugas (hanya baca)
class PegawaiMainView extends StatefulWidget {
  const PegawaiMainView({
    super.key,
    this.viewModel,
    this.authSession,
  });

  final PegawaiLoansViewModel? viewModel;
  final AuthSession? authSession;

  @override
  State<PegawaiMainView> createState() => _PegawaiMainViewState();
}

class _PegawaiMainViewState extends State<PegawaiMainView> {
  late final PegawaiLoansViewModel _viewModel;
  late final bool _ownsViewModel;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  AuthSession get _session => widget.authSession ?? AuthSession.instance;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? PegawaiLoansViewModel(session: _session);
    _viewModel.ensureLoaded();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  // Angka di kartu bisa berubah setelah petugas memproses sesuatu
  Future<void> _open(Widget page) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) await _viewModel.loadSummary();
  }

  void _openLoanDetailSheet(LoanModel loan, PegawaiLoansViewModel vm) {
    FocusManager.instance.primaryFocus?.unfocus();
    final kind = vm.kindOf(loan);
    final statusLabel = vm.statusLabelOf(loan);
    final fine = loan.effectiveFine(now: vm.today);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _AthenaeumPalette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: _AthenaeumPalette.inputBorder),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            BottomPadding.of(sheetContext, minimum: 20),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _AthenaeumPalette.inputBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Detail Sirkulasi Pinjaman',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _AthenaeumPalette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(kind: kind, label: statusLabel),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _AthenaeumPalette.inner,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _AthenaeumPalette.border),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SizedBox(
                          width: 44,
                          height: 60,
                          child: BookCover(loan.book?.resolvedCover),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (loan.book?.title).orPlaceholder(),
                              style: const TextStyle(
                                color: _AthenaeumPalette.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${(loan.book?.author).orPlaceholder()} · ${(loan.book?.shelf).orPlaceholder()}',
                              style: const TextStyle(
                                color: _AthenaeumPalette.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _DetailRow(
                  label: 'Peminjam',
                  value: (loan.member?.name).orPlaceholder(),
                ),
                _DetailRow(
                  label: 'ID Anggota',
                  value: (loan.member?.memberCode ?? loan.member?.username)
                      .orPlaceholder(),
                ),
                _DetailRow(
                  label: 'Tanggal Pinjam',
                  value: _formatLoanDate(loan.borrowedDate, loan.borrowedAt),
                ),
                _DetailRow(
                  label: 'Jatuh Tempo',
                  value: _formatLoanDate(loan.dueDate, loan.dueAt),
                  valueColor: kind == LoanMonitorKind.overdue
                      ? _AthenaeumPalette.red
                      : kind == LoanMonitorKind.dueSoon
                          ? _AthenaeumPalette.amber
                          : _AthenaeumPalette.textPrimary,
                ),
                _DetailRow(
                  label: 'Durasi Pinjam',
                  value: '${loan.durationDays} hari',
                ),
                _DetailRow(
                  label: 'Estimasi Denda',
                  value: fine > 0
                      ? AppFormatters.formatCurrency(fine)
                      : 'Tidak ada denda',
                  valueColor: fine > 0
                      ? _AthenaeumPalette.red
                      : _AthenaeumPalette.textSecondary,
                  isLast: true,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _AthenaeumPalette.textPrimary,
                      side: const BorderSide(
                        color: _AthenaeumPalette.inputBorder,
                      ),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PegawaiLoansViewModel>.value(
      value: _viewModel,
      child: PrimaryScrollController(
        controller: _scrollController,
        child: Scaffold(
          backgroundColor: _AthenaeumPalette.bg,
          body: Consumer<PegawaiLoansViewModel>(
            builder: (context, vm, _) {
              final visible = vm.filteredLoans;
              return Column(
                children: [
                  _buildTopBar(context, vm),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= _wideBreakpoint;
                        final horizontalInset =
                            constraints.maxWidth > _maxContentWidth
                                ? (constraints.maxWidth - _maxContentWidth) / 2
                                : 0.0;

                        return RefreshIndicator(
                          color: _AthenaeumPalette.cyan,
                          backgroundColor: _AthenaeumPalette.card,
                          onRefresh: vm.loadLoans,
                          child: Scrollbar(
                            controller: _scrollController,
                            child: CustomScrollView(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              slivers: [
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalInset + 16,
                                      18,
                                      horizontalInset + 16,
                                      18,
                                    ),
                                    child: _buildPageHeading(vm),
                                  ),
                                ),
                                SliverToBoxAdapter(
                                  child: _buildStatsSection(
                                    vm,
                                    isWide: isWide,
                                    horizontalInset: horizontalInset,
                                  ),
                                ),
                                if (!vm.isOfflinePreview)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        horizontalInset + 16,
                                        16,
                                        horizontalInset + 16,
                                        0,
                                      ),
                                      child: _buildTasks(vm),
                                    ),
                                  ),
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalInset + 16,
                                      20,
                                      horizontalInset + 16,
                                      12,
                                    ),
                                    child: _buildFilterPanel(vm, visible.length),
                                  ),
                                ),
                                ..._buildLoansSlivers(
                                  vm,
                                  visible,
                                  horizontalInset: horizontalInset,
                                ),
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalInset + 16,
                                      14,
                                      horizontalInset + 16,
                                      0,
                                    ),
                                    child: _buildPanelFooter(vm),
                                  ),
                                ),
                                const SliverToBoxAdapter(
                                  child: BottomPadding(minimum: 24),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, PegawaiLoansViewModel vm) {
    final user = _session.currentUser;
    final displayName = (user?.name).orPlaceholder('Admin');
    final isAdmin = (user?.role ?? 'ADMIN') == 'ADMIN';
    final roleLabel = isAdmin ? 'Administrator' : 'Petugas Sirkulasi';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        12,
      ),
      decoration: const BoxDecoration(
        color: _AthenaeumPalette.topBar,
        border: Border(
          bottom: BorderSide(color: _AthenaeumPalette.border),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primary, AppColors.accent],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initialsOf(displayName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _AthenaeumPalette.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            roleLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _AthenaeumPalette.cyan,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _AthenaeumPalette.card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _AthenaeumPalette.inputBorder,
                            ),
                          ),
                          child: const Text(
                            'Pantau',
                            style: TextStyle(
                              color: _AthenaeumPalette.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _TopIconAction(
                tooltip: 'Segarkan data',
                icon: Icons.refresh_rounded,
                color: _AthenaeumPalette.textSoft,
                borderColor: _AthenaeumPalette.inputBorder,
                onTap: vm.isLoading ? null : vm.loadLoans,
              ),
              const SizedBox(width: 8),
              _TopIconAction(
                tooltip: 'Akun',
                icon: Icons.person_outline_rounded,
                color: _AthenaeumPalette.cyan,
                borderColor: _AthenaeumPalette.inputBorder,
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.pegawaiAccount),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPageHeading(PegawaiLoansViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pinjaman Buku Perpustakaan',
          style: TextStyle(
            color: _AthenaeumPalette.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pantau sirkulasi peminjaman aktif, jatuh tempo, dan denda keterlambatan secara real-time.',
          style: TextStyle(
            color: _AthenaeumPalette.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        if (vm.isOfflinePreview) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _AthenaeumPalette.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _AthenaeumPalette.amber.withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 15,
                  color: _AthenaeumPalette.amber,
                ),
                SizedBox(width: 6),
                Text(
                  'Mode Simulasi Offline · Data contoh',
                  style: TextStyle(
                    color: _AthenaeumPalette.amber,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatsSection(
    PegawaiLoansViewModel vm, {
    required bool isWide,
    required double horizontalInset,
  }) {
    final cards = [
      _StatCard(
        label: 'PINJAMAN AKTIF',
        badge: 'Sirkulasi',
        value: AppFormatters.formatNumber(vm.totalActiveCount),
        unit: 'Eksemplar',
        note: 'Dipinjam oleh anggota terdaftar',
        valueColor: _AthenaeumPalette.cyan,
        badgeColor: _AthenaeumPalette.cyanBright,
        glowColor: _AthenaeumPalette.cyanBright,
      ),
      _StatCard(
        label: 'TERLAMBAT KEMBALI',
        badge: 'Perlu Tindakan',
        value: AppFormatters.formatNumber(vm.overdueCount),
        unit: 'Eksemplar',
        note: 'Melewati tenggat pengembalian',
        valueColor: _AthenaeumPalette.red,
        badgeColor: _AthenaeumPalette.red,
        glowColor: _AthenaeumPalette.redGlow,
      ),
      _StatCard(
        label: 'DENDA BERJALAN',
        badge: '${AppFormatters.formatCurrency(LoanModel.defaultFinePerDay)}/hari',
        value: AppFormatters.formatCurrency(vm.totalRunningFines),
        note: 'Akumulasi denda otomatis sistem',
        valueColor: _AthenaeumPalette.blue,
        badgeColor: _AthenaeumPalette.blueBadge,
        glowColor: _AthenaeumPalette.blueGlow,
      ),
    ];

    if (isWide) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalInset + 16),
        child: Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 12),
            Expanded(child: cards[1]),
            const SizedBox(width: 12),
            Expanded(child: cards[2]),
          ],
        ),
      );
    }

    // Padding ditaruh di dalam list supaya kartu bisa digeser penuh sampai tepi layar
    return SizedBox(
      height: 72 + 60 * textScaleOf(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, index) => SizedBox(
          width: 236,
          child: cards[index],
        ),
      ),
    );
  }

  // Pekerjaan yang menunggu petugas, beserta jumlahnya dari server
  Widget _buildTasks(PegawaiLoansViewModel vm) {
    final summary = vm.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TaskTile(
          icon: Icons.meeting_room_outlined,
          title: 'Reservasi Ruangan',
          count: summary?.pendingReservations,
          onTap: () => _open(const PegawaiReservationsView()),
        ),
        const SizedBox(height: 8),
        _TaskTile(
          icon: Icons.payments_outlined,
          title: 'Konfirmasi Denda',
          count: vm.submittedFineCount,
          onTap: () => _open(const PegawaiFinesView()),
        ),
        if (summary != null) ...[
          const SizedBox(height: 10),
          Text(
            '${AppFormatters.formatNumber(summary.activeMembers)} anggota aktif · '
            '${AppFormatters.formatNumber(summary.totalBooks)} judul di katalog',
            style: const TextStyle(
              color: _AthenaeumPalette.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterPanel(PegawaiLoansViewModel vm, int visibleCount) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: _AthenaeumPalette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _AthenaeumPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daftar Sirkulasi Pinjaman Aktif',
                  style: TextStyle(
                    color: _AthenaeumPalette.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Denda keterlambatan ${AppFormatters.formatCurrency(LoanModel.defaultFinePerDay)}/hari per buku dihitung otomatis.',
                  style: const TextStyle(
                    color: _AthenaeumPalette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              onChanged: vm.setQuery,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              style: const TextStyle(
                color: _AthenaeumPalette.textPrimary,
                fontSize: 13.5,
              ),
              decoration: InputDecoration(
                hintText: 'Cari nama anggota, judul buku, atau ID...',
                hintStyle: const TextStyle(
                  color: _AthenaeumPalette.textMuted,
                  fontSize: 13.5,
                ),
                filled: true,
                fillColor: _AthenaeumPalette.inner,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: _AthenaeumPalette.cyan,
                  size: 20,
                ),
                suffixIcon: vm.query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: _AthenaeumPalette.textSecondary,
                          size: 18,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          vm.setQuery('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: _AthenaeumPalette.inputBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: _AthenaeumPalette.inputBorder,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: _AthenaeumPalette.cyanBright,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 20 + 18 * textScaleOf(context),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChipItem(
                  label: 'Semua',
                  count: vm.countForFilter(LoanMonitorFilter.all),
                  selected: vm.filter == LoanMonitorFilter.all,
                  onTap: () => vm.setFilter(LoanMonitorFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Terlambat',
                  count: vm.countForFilter(LoanMonitorFilter.overdue),
                  selected: vm.filter == LoanMonitorFilter.overdue,
                  accentColor: _AthenaeumPalette.red,
                  onTap: () => vm.setFilter(LoanMonitorFilter.overdue),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Jatuh Tempo Dekat',
                  count: vm.countForFilter(LoanMonitorFilter.dueSoon),
                  selected: vm.filter == LoanMonitorFilter.dueSoon,
                  accentColor: _AthenaeumPalette.amber,
                  onTap: () => vm.setFilter(LoanMonitorFilter.dueSoon),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Dipinjam Normal',
                  count: vm.countForFilter(LoanMonitorFilter.normal),
                  selected: vm.filter == LoanMonitorFilter.normal,
                  onTap: () => vm.setFilter(LoanMonitorFilter.normal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Menampilkan ${AppFormatters.formatNumber(visibleCount)} dari ${AppFormatters.formatNumber(vm.totalActiveCount)} sirkulasi',
                    style: const TextStyle(
                      color: _AthenaeumPalette.textMuted,
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (vm.hasActiveFilter)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _searchController.clear();
                      vm.resetFilters();
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                      child: Text(
                        'Reset Filter',
                        style: TextStyle(
                          color: _AthenaeumPalette.cyan,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLoansSlivers(
    PegawaiLoansViewModel vm,
    List<LoanModel> visible, {
    required double horizontalInset,
  }) {
    final sidePadding = EdgeInsets.symmetric(horizontal: horizontalInset + 16);

    if (vm.isLoading && !vm.hasLoaded) {
      return [
        SliverPadding(
          padding: sidePadding,
          sliver: const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 44),
              child: Center(
                child: Column(
                  children: [
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: _AthenaeumPalette.cyan,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Memuat data peminjaman...',
                      style: TextStyle(
                        color: _AthenaeumPalette.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ];
    }

    if (vm.errorMessage != null && !vm.hasLoaded) {
      return [
        SliverPadding(
          padding: sidePadding,
          sliver: SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _AthenaeumPalette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _AthenaeumPalette.redGlow.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: _AthenaeumPalette.red,
                    size: 32,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Gagal memuat data peminjaman',
                    style: TextStyle(
                      color: _AthenaeumPalette.red,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    vm.errorMessage.orPlaceholder('Terjadi kesalahan.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _AthenaeumPalette.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: vm.loadLoans,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Coba Lagi'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(140, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    if (visible.isEmpty) {
      return [
        SliverPadding(
          padding: sidePadding,
          sliver: SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              decoration: BoxDecoration(
                color: _AthenaeumPalette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _AthenaeumPalette.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.menu_book_outlined,
                    color: _AthenaeumPalette.textMuted,
                    size: 34,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    vm.hasActiveFilter
                        ? 'Tidak ada pinjaman yang cocok dengan filter.'
                        : 'Belum ada peminjaman aktif saat ini.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _AthenaeumPalette.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                  if (vm.hasActiveFilter) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        _searchController.clear();
                        vm.resetFilters();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _AthenaeumPalette.cyan,
                        side: const BorderSide(
                          color: _AthenaeumPalette.inputBorder,
                        ),
                        minimumSize: const Size(130, 38),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Tampilkan Semua'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ];
    }

    return [
      if (vm.errorMessage != null)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalInset + 16,
            0,
            horizontalInset + 16,
            10,
          ),
          sliver: SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _AthenaeumPalette.redGlow.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _AthenaeumPalette.redGlow.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                vm.errorMessage!,
                style: const TextStyle(
                  color: _AthenaeumPalette.red,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        ),
      SliverPadding(
        padding: sidePadding,
        sliver: SliverList.separated(
          itemCount: visible.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final loan = visible[index];
            return _LoanMonitorCard(
              loan: loan,
              kind: vm.kindOf(loan),
              statusLabel: vm.statusLabelOf(loan),
              fine: loan.effectiveFine(now: vm.today),
              onTap: () => _openLoanDetailSheet(loan, vm),
            );
          },
        ),
      ),
    ];
  }

  Widget _buildPanelFooter(PegawaiLoansViewModel vm) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: _AthenaeumPalette.border),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Text(
            'Diperbarui · ${AppFormatters.formatDate(vm.today)}',
            style: const TextStyle(
              color: _AthenaeumPalette.textMuted,
              fontSize: 12,
            ),
          ),
          const Text(
            'Mode Hanya Baca',
            style: TextStyle(
              color: _AthenaeumPalette.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.icon,
    required this.title,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return Material(
      color: _AthenaeumPalette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _AthenaeumPalette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        dense: true,
        leading: Icon(icon, color: _AthenaeumPalette.cyan),
        title: Text(
          title,
          style: const TextStyle(
            color: _AthenaeumPalette.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: count == null
            ? null
            : Text(
                count == 0 ? 'Tidak ada yang menunggu' : '$count menunggu',
                style: TextStyle(
                  color: count == 0
                      ? _AthenaeumPalette.textMuted
                      : _AthenaeumPalette.amber,
                  fontSize: 12.5,
                ),
              ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: _AthenaeumPalette.textMuted,
        ),
      ),
    );
  }
}

class _TopIconAction extends StatelessWidget {
  const _TopIconAction({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.borderColor,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: _AthenaeumPalette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 19, color: color),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.badge,
    required this.value,
    this.unit,
    required this.note,
    required this.valueColor,
    required this.badgeColor,
    required this.glowColor,
  });

  final String label;
  final String badge;
  final String value;
  final String? unit;
  final String note;
  final Color valueColor;
  final Color badgeColor;
  final Color glowColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: _AthenaeumPalette.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _AthenaeumPalette.border),
        ),
        child: Stack(
          children: [
            // Efek cahaya halus di sudut kanan bawah kartu
            Positioned(
              right: -28,
              bottom: -36,
              child: IgnorePointer(
                child: Container(
                  width: 116,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        glowColor.withValues(alpha: 0.12),
                        glowColor.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AthenaeumPalette.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: glowColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: valueColor,
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (unit != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          unit!,
                          style: const TextStyle(
                            color: _AthenaeumPalette.textSoft,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _AthenaeumPalette.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.count,
    required this.selected,
    this.accentColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final Color? accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = accentColor ?? _AthenaeumPalette.cyanBright;

    return Material(
      color: selected
          ? activeColor.withValues(alpha: 0.12)
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected ? activeColor : _AthenaeumPalette.inputBorder,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? activeColor : _AthenaeumPalette.textSoft,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? activeColor.withValues(alpha: 0.18)
                      : _AthenaeumPalette.border,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  AppFormatters.formatNumber(count),
                  style: TextStyle(
                    color: selected ? activeColor : _AthenaeumPalette.textSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoanMonitorCard extends StatelessWidget {
  const _LoanMonitorCard({
    required this.loan,
    required this.kind,
    required this.statusLabel,
    required this.fine,
    required this.onTap,
  });

  final LoanModel loan;
  final LoanMonitorKind kind;
  final String statusLabel;
  final int fine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusPill = _StatusPill(kind: kind, label: statusLabel);
    // Pada huruf besar status dipindah ke bawah judul supaya judulnya terbaca
    final largeText = textScaleOf(context) > 1.3;
    final memberName = (loan.member?.name).orPlaceholder();
    final memberMeta =
        (loan.member?.memberCode ?? loan.member?.username).orPlaceholder();
    final bookTitle = (loan.book?.title).orPlaceholder();
    final bookMeta =
        '${(loan.book?.author).orPlaceholder()} · ${(loan.book?.shelf).orPlaceholder()}';

    return Material(
      color: _AthenaeumPalette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: kind == LoanMonitorKind.overdue
              ? _AthenaeumPalette.redGlow.withValues(alpha: 0.35)
              : _AthenaeumPalette.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 38,
                      height: 52,
                      child: BookCover(loan.book?.resolvedCover),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bookTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AthenaeumPalette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          bookMeta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AthenaeumPalette.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        if (largeText) ...[
                          const SizedBox(height: 8),
                          statusPill,
                        ],
                      ],
                    ),
                  ),
                  if (!largeText) ...[const SizedBox(width: 8), statusPill],
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: _AthenaeumPalette.border,
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _AthenaeumPalette.avatarBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: _AthenaeumPalette.avatarBorder),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _initialsOf(memberName),
                      style: const TextStyle(
                        color: _AthenaeumPalette.cyan,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          memberName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AthenaeumPalette.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          memberMeta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AthenaeumPalette.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: _AthenaeumPalette.inner,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _AthenaeumPalette.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _DateMetaColumn(
                        label: 'TGL PINJAM',
                        value: _formatLoanDate(
                          loan.borrowedDate,
                          loan.borrowedAt,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _DateMetaColumn(
                        label: 'JATUH TEMPO',
                        value: _formatLoanDate(loan.dueDate, loan.dueAt),
                        valueColor: kind == LoanMonitorKind.overdue
                            ? _AthenaeumPalette.red
                            : kind == LoanMonitorKind.dueSoon
                                ? _AthenaeumPalette.amber
                                : _AthenaeumPalette.textSoft,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'DENDA',
                          style: TextStyle(
                            color: _AthenaeumPalette.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          fine > 0 ? AppFormatters.formatCurrency(fine) : '—',
                          style: TextStyle(
                            color: fine > 0
                                ? _AthenaeumPalette.red
                                : _AthenaeumPalette.textMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateMetaColumn extends StatelessWidget {
  const _DateMetaColumn({
    required this.label,
    required this.value,
    this.valueColor = _AthenaeumPalette.textSoft,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _AthenaeumPalette.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: valueColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.kind, required this.label});

  final LoanMonitorKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final Color bg;
    final Color border;

    switch (kind) {
      case LoanMonitorKind.overdue:
        color = _AthenaeumPalette.red;
        bg = _AthenaeumPalette.redGlow.withValues(alpha: 0.1);
        border = _AthenaeumPalette.redGlow.withValues(alpha: 0.35);
      case LoanMonitorKind.dueSoon:
        color = _AthenaeumPalette.amber;
        bg = _AthenaeumPalette.amber.withValues(alpha: 0.1);
        border = _AthenaeumPalette.amber.withValues(alpha: 0.35);
      case LoanMonitorKind.normal:
        color = _AthenaeumPalette.cyan;
        bg = _AthenaeumPalette.cyan.withValues(alpha: 0.1);
        border = _AthenaeumPalette.cyan.withValues(alpha: 0.35);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor = _AthenaeumPalette.textPrimary,
    this.isLast = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: _AthenaeumPalette.border),
              ),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _AthenaeumPalette.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatLoanDate(DateTime? parsed, String rawFallback) {
  if (parsed != null) return AppFormatters.formatDate(parsed);
  return rawFallback.orPlaceholder();
}

String _initialsOf(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}
