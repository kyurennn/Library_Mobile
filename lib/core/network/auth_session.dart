import 'package:library_mobile/data/models/user_model.dart';

// Penyimpanan sesi autentikasi aktif di memori (siap dihubungkan dengan LoginView)
class AuthSession {
  AuthSession._();

  static final AuthSession instance = AuthSession._();

  String? _accessToken;
  UserModel? _currentUser;

  String? get accessToken => _accessToken;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _accessToken != null && _accessToken!.isNotEmpty;

  void setSession({required String accessToken, required UserModel user}) {
    _accessToken = accessToken;
    _currentUser = user;
  }

  void updateUser(UserModel user) {
    _currentUser = user;
  }

  void clear() {
    _accessToken = null;
    _currentUser = null;
  }
}
