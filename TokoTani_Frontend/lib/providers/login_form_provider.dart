import 'package:flutter/foundation.dart';

import 'auth_provider.dart';

/// State lokal formulir login/registrasi.
class LoginFormProvider extends ChangeNotifier {
  LoginFormProvider(this._auth);

  final AuthProvider _auth;

  bool _registerMode = false;
  bool _obscurePassword = true;

  bool get registerMode => _registerMode;
  bool get obscurePassword => _obscurePassword;

  void toggleMode() {
    _auth.clearError();
    _registerMode = !_registerMode;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }
}
