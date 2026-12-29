import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/app.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_main_view.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';

void main() {
  tearDown(() {
    AuthSession.instance.clear();
  });

  testWidgets('App dimulai dari halaman Login saat belum ada sesi',
      (WidgetTester tester) async {
    AuthSession.instance.clear();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(find.text('Anggota'), findsOneWidget);
    expect(find.text('Petugas'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
  });

  testWidgets('App menampilkan Beranda dan Tersimpan pada mode offline anggota',
      (WidgetTester tester) async {
    AuthSession.instance.startOffline();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Tersimpan'), findsWidgets);
  });

  testWidgets('Tombol Back di halaman Login tidak membuka Beranda tanpa login',
      (WidgetTester tester) async {
    AuthSession.instance.clear();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
    expect(find.byType(MainView, skipOffstage: false), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(find.byType(MainView), findsNothing);
  });

  testWidgets('Tombol Back di halaman petugas tidak membuka Beranda anggota',
      (WidgetTester tester) async {
    AuthSession.instance.startOffline(role: 'STAFF');
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(PegawaiMainView), findsOneWidget);
    expect(find.byType(MainView), findsNothing);
  });
}
