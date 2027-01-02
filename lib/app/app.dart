import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/constants.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/data/services/presence_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:provider/provider.dart';

// Konfigurasi utama aplikasi: Provider state global, tema, rute, dan alur sesi awal
class App extends StatefulWidget {
  const App({super.key, this.catalogViewModel});

  // Memungkinkan injeksi ViewModel untuk unit/widget testing
  final CatalogViewModel? catalogViewModel;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final CatalogViewModel _vm;
  late final bool _ownsVm;
  late final String _initialRoute;
  final _presence = PresenceService();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.catalogViewModel == null;
    _vm = widget.catalogViewModel ?? CatalogViewModel();

    final session = AuthSession.instance;
    if (!session.isAuthenticated && !session.isOffline) {
      _initialRoute = AppRoutes.login;
    } else if (session.isMember) {
      _initialRoute = AppRoutes.main;
    } else {
      _initialRoute = AppRoutes.pegawai;
    }

    if (_ownsVm && session.isOffline && session.isMember) {
      _vm.enterOfflineMode();
    }
    session.addListener(_onSessionChanged);

    // Status online teman: berjalan selama aplikasi terbuka dan sudah login
    _lifecycle = AppLifecycleListener(
      onPause: _presence.pause,
      onResume: _presence.start,
    );
    _presence.start();

    // Ada sesi tersimpan: muat data dan segarkan profil di latar belakang
    if (_ownsVm && session.isAuthenticated && session.isMember) {
      _vm.ensureLoaded();
    }
    if (session.isAuthenticated) {
      AuthService().getMe().then((_) {}, onError: (_) {});
    }
  }

  void _onSessionChanged() {
    if (AuthSession.instance.isAuthenticated) {
      _presence.start();
    } else {
      _presence.stop();
    }
    // Sesi berakhir (token kedaluwarsa): kembali ke login dengan pemberitahuan
    if (AuthSession.instance.takeExpired()) {
      _vm.reset();
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.login,
        (route) => false,
        arguments: 'Sesi berakhir. Silakan masuk kembali.',
      );
    }
  }

  @override
  void dispose() {
    AuthSession.instance.removeListener(_onSessionChanged);
    _lifecycle.dispose();
    _presence.stop();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<CatalogViewModel>.value(
      value: _vm,
      child: MaterialApp(
        title: AppConstants.appName,
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.lightTheme,
        themeMode: ThemeMode.light,
        initialRoute: _initialRoute,
        // Tanpa ini Flutter menaruh '/' (Beranda) di bawah rute awal, sehingga
        // tombol Back di Login atau halaman petugas membuka Beranda.
        onGenerateInitialRoutes: (_) => [
          AppRoutes.onGenerateRoute(RouteSettings(name: _initialRoute)),
        ],
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
