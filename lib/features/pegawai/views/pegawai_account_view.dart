import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';

// Halaman akun admin dan petugas. Masih kerangka, belum ada tombol yang
// membukanya.
class PegawaiAccountView extends StatelessWidget {
  const PegawaiAccountView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Akun')),
      body: const Center(child: Text('Halaman akun belum tersedia.')),
    );
  }
}
