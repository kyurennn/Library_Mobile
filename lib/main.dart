import 'package:flutter/material.dart';
import 'package:library_mobile/app/app.dart';
import 'package:library_mobile/core/network/auth_session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Pulihkan sesi login yang tersimpan di perangkat sebelum UI dibangun
  await AuthSession.instance.restore();
  runApp(const App());
}
