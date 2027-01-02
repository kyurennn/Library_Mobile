import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';

// Kerangka halaman daftar petugas: tarik untuk memuat ulang, pesan gagal,
// dan pesan kosong
class StaffListPage extends StatelessWidget {
  const StaffListPage({
    super.key,
    required this.title,
    this.header,
    required this.loading,
    required this.error,
    required this.emptyIcon,
    required this.emptyText,
    required this.onRefresh,
    required this.children,
  });

  final String title;
  final Widget? header;
  final bool loading;
  final String? error;
  final IconData emptyIcon;
  final String emptyText;
  final Future<void> Function() onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: Text(title)),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              children: [
                ?header,
                if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (error != null)
                  _message(
                    Icons.cloud_off_outlined,
                    error!,
                    action: FilledButton(
                      onPressed: onRefresh,
                      child: const Text('Coba Lagi'),
                    ),
                  )
                else if (children.isEmpty)
                  _message(emptyIcon, emptyText)
                else
                  for (final child in children)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: child,
                    ),
                const BottomPadding(minimum: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(IconData icon, String text, {Widget? action}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (action != null) ...[const SizedBox(height: 16), action],
        ],
      ),
    );
  }
}

// Kartu satu baris data: judul, rincian, lalu tombol bila ada
class StaffItemCard extends StatelessWidget {
  const StaffItemCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.details,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final List<(IconData, String)> details;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          for (final (icon, text) in details)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              spacing: 10,
              children: [
                for (final action in actions) Expanded(child: action),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<bool> confirmStaffAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}
