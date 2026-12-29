import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pengingat yang sudah dibuka. Disimpan di HP supaya tidak kembali jadi
// "belum dibaca" setelah aplikasi ditutup.
class ReadReminders extends ValueNotifier<Set<String>> {
  ReadReminders._() : super(const {});

  static final instance = ReadReminders._();

  static const String _key = 'read_reminders';
  static const int _limit = 200;

  // Dipanggil sekali di main() sebelum runApp
  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      value = {...?prefs.getStringList(_key)};
    } catch (_) {
      // Penyimpanan tidak tersedia: semua pengingat dianggap belum dibaca
    }
  }

  void add(Iterable<String> ids) {
    if (value.containsAll(ids)) return;
    final all = {...value, ...ids};
    // Pengingat lama tidak akan muncul lagi, cukup simpan yang terbaru
    value = {...all.skip(all.length > _limit ? all.length - _limit : 0)};
    unawaited(_save());
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, value.toList());
    } catch (_) {
      // Gagal menyimpan tidak mengganggu halaman notifikasi
    }
  }
}
