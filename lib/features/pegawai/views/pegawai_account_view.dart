import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/constants.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/string_extensions.dart';
import 'package:library_mobile/core/widgets/bottom_padding.dart';
import 'package:library_mobile/core/widgets/member_avatar.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/features/pegawai/widgets/staff_list_page.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Halaman akun admin dan petugas: profil dan tombol keluar
class PegawaiAccountView extends StatelessWidget {
  const PegawaiAccountView({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await confirmStaffAction(
      context,
      title: 'Keluar dari akun?',
      message: 'Anda perlu masuk lagi untuk memakai akun ini.',
      action: 'Keluar',
    );
    if (!ok || !context.mounted) return;
    AuthService().logout();
    context.read<CatalogViewModel>().reset();
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Akun')),
      body: ListenableBuilder(
        listenable: AuthSession.instance,
        builder: (context, _) {
          final user = AuthSession.instance.currentUser;
          final shift = switch (user?.shift) {
            'PAGI' => 'Pagi',
            'SIANG' => 'Siang',
            _ => null,
          };
          final rows = [
            ('Username', user?.username),
            ('Email', user?.email),
            ('ID Pegawai', user?.staffCode),
            if (shift != null)
              ('Jadwal', [shift, ?user?.shiftTime].join(' · ')),
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            children: [
              const Center(
                child: SizedBox.square(dimension: 84, child: MemberAvatar()),
              ),
              const SizedBox(height: 12),
              Text(
                (user?.name).orPlaceholder(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                user?.role == 'ADMIN' ? 'Administrator' : 'Petugas Sirkulasi',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    for (final (index, (label, value)) in rows.indexed) ...[
                      if (index > 0)
                        const Divider(height: 1, color: AppColors.border),
                      _row(label, value.orPlaceholder()),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: TextButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout, color: AppColors.danger),
                  label: const Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '${AppConstants.appName} v${AppConstants.appVersion}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 10),
              ),
              const BottomPadding(minimum: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
