import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Alur setelah sesi berhasil dibuat (login atau register otomatis masuk):
// kosongkan data akun sebelumnya, muat data baru, lalu buka halaman sesuai role.
void completeSignIn(BuildContext context, UserModel user) {
  final catalog = context.read<CatalogViewModel>();
  catalog.reset();

  final isMember = user.role == 'MEMBER';
  if (isMember) catalog.ensureLoaded();

  Navigator.of(context).pushNamedAndRemoveUntil(
    isMember ? AppRoutes.main : AppRoutes.pegawai,
    (route) => false,
  );
}
