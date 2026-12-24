import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/constants.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:provider/provider.dart';

// Konfigurasi utama aplikasi: Provider state global (PPB Modul 9), tema, dan rute navigasi
class App extends StatelessWidget {
  const App({super.key, this.catalogViewModel});

  // Memungkinkan injeksi ViewModel untuk unit/widget testing
  final CatalogViewModel? catalogViewModel;

  @override
  Widget build(BuildContext context) {
    final child = MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const MainView(),
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );

    if (catalogViewModel != null) {
      return ChangeNotifierProvider<CatalogViewModel>.value(
        value: catalogViewModel!,
        child: child,
      );
    }

    return ChangeNotifierProvider<CatalogViewModel>(
      create: (_) => CatalogViewModel()..ensureLoaded(),
      child: child,
    );
  }
}
