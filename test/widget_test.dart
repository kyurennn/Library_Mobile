import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/app.dart';
import 'package:library_mobile/core/network/auth_session.dart';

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
}
