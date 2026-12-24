// Jalankan dari folder Flutter dengan "dart tool/run_member3.dart".
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const server = 'http://127.0.0.1:3103';

Future<bool> ready() async {
  try {
    final response = await http
        .get(Uri.parse('$server/api/health'))
        .timeout(const Duration(seconds: 3));
    return jsonDecode(response.body)['database'] == 'up';
  } catch (_) {
    return false;
  }
}

Future<void> main() async {
  final root = File.fromUri(Platform.script).parent.parent;
  final web = Directory(
    Platform.environment['LIBRARY_WEB_ROOT'] ??
        '${root.parent.parent.path}/Library-Web',
  );
  final backend = '${web.path}/sul/backend';
  final cluster = '${web.path}/.local/pgdata';
  final pg =
      Platform.environment['PG_CTL'] ?? r'D:\PostgreSQL\16\bin\pg_ctl.exe';

  if (!await ready()) {
    final env = File('$backend/.env').readAsLinesSync();
    if (!env.any(
          (line) =>
              line.startsWith('DATABASE_URL=') &&
              line.endsWith('@127.0.0.1:55432/athenaeum'),
        ) ||
        Platform.environment.containsKey('DATABASE_URL')) {
      throw StateError('Periksa konfigurasi database lokal di backend/.env.');
    }
    if (Directory(cluster).existsSync() &&
        (await Process.run(pg, ['-D', cluster, 'status'])).exitCode != 0) {
      final start = await Process.run(pg, [
        '-D',
        cluster,
        '-l',
        '${web.path}/.local/postgres.log',
        '-w',
        'start',
      ]);
      if (start.exitCode != 0) throw StateError(start.stderr.toString());
    }
    final build = await Process.start(
      'npm',
      ['run', 'build'],
      workingDirectory: backend,
      runInShell: true,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await build.exitCode != 0) throw StateError('Build backend gagal.');
    await Process.start(
      'node',
      ['dist/main.js'],
      workingDirectory: backend,
      mode: ProcessStartMode.detached,
    );
    for (var i = 0; i < 20 && !await ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }
  final paths = jsonDecode(
    (await http.get(Uri.parse('$server/docs-json'))).body,
  )['paths'];
  if (paths['/api/book-reservations/mine'] == null ||
      paths['/api/loans/{id}/extend'] == null) {
    throw StateError('Backend belum memiliki API Member 3.');
  }
  final flutter = await Process.start(
    'flutter',
    ['run', '-d', 'chrome', '--dart-define=API_BASE_URL=$server/api'],
    workingDirectory: root.path,
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  exitCode = await flutter.exitCode;
}
