import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:library_mobile/app/app.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/repositories/read_reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(AppTheme.lightSystemUi);
  // Pulihkan sesi login yang tersimpan di perangkat sebelum UI dibangun
  await AuthSession.instance.restore();
  await ReadReminders.instance.restore();
  runApp(const App());
}
