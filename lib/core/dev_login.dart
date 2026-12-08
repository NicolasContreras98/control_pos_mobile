import 'package:flutter/foundation.dart';

/// Login automático SOLO para desarrollo.
/// Las credenciales vienen de dev.json (--dart-define-from-file), no del código.
/// En release kDebugMode es false y esto nunca se activa.
class DevLogin {
  DevLogin._();

  static const String _email = String.fromEnvironment('DEV_EMAIL');
  static const String _pass = String.fromEnvironment('DEV_PASS');

  static bool get activo => kDebugMode && _email.isNotEmpty && _pass.isNotEmpty;
  static String get email => _email;
  static String get pass => _pass;
}