import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Placeholder halaman petugas (belum tersedia) dengan tombol keluar
class PegawaiMainView extends StatelessWidget {
  const PegawaiMainView({super.key});

  void _logout(BuildContext context) {
    AuthService().logout();
    context.read<CatalogViewModel>().reset();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthSession.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFF0B132B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.badge_outlined,
                  size: 64,
                  color: Color(0xFF00A8E8),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tampilan petugas sedang disiapkan',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  user == null
                      ? 'Fitur untuk petugas belum tersedia di aplikasi ini.'
                      : '${user.name} (${user.role})\nFitur untuk petugas belum tersedia di aplikasi ini.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF8E9BAE),
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout, color: Colors.redAccent),
                  label: const Text(
                    'Keluar',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
