import 'dart:async';

import 'package:library_mobile/core/network/api_exception.dart';
import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/features/user/map/widgets/friend_avatar.dart';

class FriendsView extends StatefulWidget {
  final int initialTab;

  const FriendsView({super.key, this.initialTab = 0});

  @override
  State<FriendsView> createState() => _FriendsViewState();
}

class _FriendsViewState extends State<FriendsView>
    with SingleTickerProviderStateMixin {
  static const Color _bg = AppColors.bg;
  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _cyan = AppColors.primary;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _red = AppColors.danger;

  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  final _library = MemberLibrary.instance;
  Timer? _debounce;
  List<FriendModel> _results = [];
  String? _searchError;
  bool _busy = false;
  bool _searching = false;

  void _search(String value) {
    _debounce?.cancel();
    setState(() {
      _query = value;
      _results = [];
      _searchError = null;
      _searching = !_library.offline && value.trim().length >= 2;
    });
    if (!_searching) return;
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final results = await _library.search(value);
        if (mounted && _query == value) setState(() => _results = results);
      } catch (_) {
        if (mounted && _query == value) {
          setState(() => _searchError = 'Gagal mencari anggota.');
        }
      } finally {
        if (mounted && _query == value) setState(() => _searching = false);
      }
    });
  }

  Future<void> _update(Future<String> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      final result = await action();
      if (!mounted) return;
      if (!_library.offline) _search(_query);
      _showSnack(result);
    } on ApiException catch (error) {
      if (mounted) _showSnack(error.message);
    } catch (_) {
      if (mounted) _showSnack('Perubahan pertemanan gagal disimpan.');
    } finally {
      _busy = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _library.loadFriends();
    final safeIndex = widget.initialTab.clamp(0, 2);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: safeIndex,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> _confirmRemove(FriendModel friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        title: const Text(
          'Hapus teman?',
          style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '${friend.name} akan dihapus dari daftar temanmu.',
          style: const TextStyle(color: _textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal', style: TextStyle(color: _textGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _update(() => _library.remove(friend));
  }

  // shortcut: input kode QR manual, ganti dengan scanner kamera saat package kamera ditambahkan.
  Future<void> _openQrDialog() async {
    var qrValue = '';
    final submitted = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        title: const Text(
          'Tambah lewat QR Kartu',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan kode ID kartu hasil pindai QR anggota.',
              style: TextStyle(color: _textGrey, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              onChanged: (val) => qrValue = val,
              style: const TextStyle(color: _textPrimary),
              decoration: InputDecoration(
                hintText: '#103022400305',
                hintStyle: const TextStyle(color: _textGrey),
                filled: true,
                fillColor: _bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _cyan),
                ),
              ),
              onSubmitted: (val) => Navigator.pop(dialogContext, val),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal', style: TextStyle(color: _textGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, qrValue),
            child: const Text('Tambahkan', style: TextStyle(color: _cyan)),
          ),
        ],
      ),
    );
    if (!mounted || submitted == null) return;
    await _update(() => _library.addByCode(submitted));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MemberLibrary.instance,
      builder: (context, _, _) {
        final friends = MemberLibrary.instance.friends;
        final requests = MemberLibrary.instance.requests;
        final directory = _library.offline
            ? _library.directory
                  .where(
                    (f) =>
                        f.name.toLowerCase().contains(
                          _query.toLowerCase().trim(),
                        ) ||
                        f.memberCode.contains(_query.trim()),
                  )
                  .toList()
            : _results;

        return Scaffold(
          backgroundColor: _bg,
          appBar: AppBar(
            backgroundColor: _bg,
            foregroundColor: _textPrimary,
            elevation: 0,
            title: const Text(
              'Teman',
              style: TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: _cyan,
              labelColor: _cyan,
              unselectedLabelColor: _textGrey,
              dividerColor: _cardBorder,
              labelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              tabs: [
                Tab(text: 'Daftar (${friends.length})'),
                Tab(
                  text: requests.isEmpty
                      ? 'Permintaan'
                      : 'Permintaan (${requests.length})',
                ),
                const Tab(text: 'Tambah'),
              ],
            ),
          ),
          body: SafeArea(
            child: _library.friendsError != null
                ? _buildEmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: _library.friendsError!,
                    subtitle: 'Periksa koneksi internet dan muat ulang.',
                    actionLabel: 'Coba lagi',
                    onAction: _library.loadFriends,
                  )
                : !_library.friendsLoaded
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildFriendList(friends),
                      _buildRequestList(requests),
                      _buildAddFriendTab(directory),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildFriendList(List<FriendModel> friends) {
    if (friends.isEmpty) {
      return _buildEmptyState(
        icon: Icons.people_outline,
        title: 'Belum ada teman',
        subtitle: 'Tambahkan teman untuk melihat zona mereka di perpustakaan.',
        actionLabel: 'Tambah Teman',
        onAction: () => _tabController.animateTo(2),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: friends.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final friend = friends[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _cardBorder),
          ),
          child: Row(
            children: [
              FriendAvatar(
                friend: friend.toMapFriend(),
                size: 46,
                showOnline: friend.isOnline,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      friend.memberCode.isEmpty
                          ? 'Anggota perpustakaan'
                          : friend.memberCode,
                      style: const TextStyle(color: _textGrey, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: _cyan,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            friend.zone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _textGrey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Lihat di peta',
                onPressed: () => Navigator.pushNamed(context, AppRoutes.map),
                icon: const Icon(Icons.map_outlined, color: _cyan, size: 22),
              ),
              IconButton(
                tooltip: 'Hapus teman',
                onPressed: () => _confirmRemove(friend),
                icon: const Icon(
                  Icons.person_remove_outlined,
                  color: _red,
                  size: 22,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRequestList(List<FriendModel> requests) {
    if (requests.isEmpty) {
      return _buildEmptyState(
        icon: Icons.mark_email_read_outlined,
        title: 'Tidak ada permintaan masuk',
        subtitle: 'Permintaan pertemanan baru akan muncul di sini.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final req = requests[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  FriendAvatar(
                    friend: req.toMapFriend(),
                    size: 46,
                    showOnline: req.isOnline,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          req.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          req.memberCode.isEmpty
                              ? 'Ingin berteman denganmu'
                              : '${req.memberCode} · ${req.zone}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _update(() => _library.remove(req));
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textGrey,
                        minimumSize: const Size.fromHeight(44),
                        side: const BorderSide(color: _cardBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        _update(() => _library.accept(req));
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _cyan,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Terima'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAddFriendTab(List<FriendModel> results) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: _search,
                  style: const TextStyle(color: _textPrimary, fontSize: 14),
                  cursorColor: _cyan,
                  decoration: InputDecoration(
                    hintText: 'Cari nama atau ID kartu...',
                    hintStyle: const TextStyle(color: _textGrey, fontSize: 14),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: _textGrey,
                      size: 20,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _searchController.clear();
                              _search('');
                            },
                            icon: const Icon(
                              Icons.close,
                              color: _textGrey,
                              size: 18,
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: _cardBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cyan),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 48,
                height: 48,
                child: OutlinedButton(
                  onPressed: _openQrDialog,
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: _cardBg,
                    side: const BorderSide(color: _cardBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Tooltip(
                    message: 'Tambah via QR',
                    child: Icon(
                      Icons.qr_code_scanner_rounded,
                      color: _cyan,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _searching
              ? const Center(child: CircularProgressIndicator())
              : results.isEmpty
              ? _buildEmptyState(
                  icon: Icons.person_search_outlined,
                  title:
                      _searchError ??
                      (_query.trim().length < 2
                          ? 'Ketik minimal dua karakter'
                          : 'Anggota tidak ditemukan'),
                  subtitle:
                      'Coba cari dengan nama lengkap atau nomor ID kartu.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final member = results[index];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _cardBorder),
                      ),
                      child: Row(
                        children: [
                          FriendAvatar(
                            friend: member.toMapFriend(),
                            size: 44,
                            showOnline: member.isOnline,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  member.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  member.memberCode.isEmpty
                                      ? 'Anggota perpustakaan'
                                      : member.memberCode,
                                  style: const TextStyle(
                                    color: _textGrey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () {
                              _update(() => _library.add(member));
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: _cyan,
                              minimumSize: const Size(44, 44),
                            ),
                            icon: const Icon(Icons.person_add_alt_1, size: 18),
                            label: const Text('Tambah'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _cyan, size: 44),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textGrey, fontSize: 13),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _cyan,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(160, 44),
                ),
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
