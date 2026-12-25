import 'package:library_mobile/core/network/auth_session.dart';

// Sumber tunggal nomor & nama kartu anggota agar sama di semua halaman
class MemberCard {
  const MemberCard._();

  // Nomor kartu untuk mode offline / data dummy
  static const String offlineNumber = '103022400147';
  static const String offlineName = 'Kane';

  static bool get _isOffline => AuthSession.instance.isOffline;

  // Nomor kartu mentah (tanpa '#'); dipakai sebagai isi QR
  static String get rawNumber {
    if (_isOffline) return offlineNumber;
    final code = AuthSession.instance.currentUser?.memberCode?.trim() ?? '';
    return code.startsWith('#') ? code.substring(1) : code;
  }

  static bool get hasNumber => rawNumber.isNotEmpty;

  // Nomor untuk tampilan, mis. "#103022400147" atau "-"
  static String get displayNumber => hasNumber ? '#$rawNumber' : '-';

  // Teks header: "Library Card : #103022400147"
  static String get headerLabel => 'Library Card : $displayNumber';

  // Nama lengkap anggota
  static String get fullName {
    if (_isOffline) return offlineName;
    final name = AuthSession.instance.currentUser?.name.trim() ?? '';
    return name.isEmpty ? 'Anggota' : name;
  }

  // Nama depan untuk sapaan "Hi, ...!"
  static String get firstName => fullName.split(' ').first;
}
