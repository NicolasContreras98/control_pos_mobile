import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Hash de contraseñas con PBKDF2-HMAC-SHA256.
/// Formato guardado: `pbkdf2$iteraciones$salt$hash` (salt y hash en base64).
class PasswordHasher {
  PasswordHasher._();

  static const String _prefijo = 'pbkdf2';
  static const int _iteraciones = 10000;
  static const int _largoSalt = 16;
  static const int _largoClave = 32;

  static bool estaHasheada(String valor) => valor.startsWith('$_prefijo\$');

  static bool requiereMigracion(String guardada) => !estaHasheada(guardada);

  static String hash(String password) {
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_largoSalt, (_) => rng.nextInt(256)),
    );
    final clave = _pbkdf2(utf8.encode(password), salt, _iteraciones, _largoClave);
    return '$_prefijo\$$_iteraciones\$${base64Encode(salt)}\$${base64Encode(clave)}';
  }

  static bool verificar(String password, String guardada) {
    if (!estaHasheada(guardada)) {
      return password == guardada; // clave vieja en texto plano
    }
    final partes = guardada.split('\$');
    if (partes.length != 4) return false;
    final iteraciones = int.tryParse(partes[1]);
    if (iteraciones == null) return false;
    final salt = base64Decode(partes[2]);
    final esperada = base64Decode(partes[3]);
    final calculada = _pbkdf2(utf8.encode(password), salt, iteraciones, esperada.length);
    return _igualesConstante(calculada, esperada);
  }

  static Uint8List _pbkdf2(List<int> password, List<int> salt, int iteraciones, int largo) {
    final hmac = Hmac(sha256, password);
    final bloques = (largo / 32).ceil();
    final salida = <int>[];
    for (var i = 1; i <= bloques; i++) {
      final indice = [(i >> 24) & 0xff, (i >> 16) & 0xff, (i >> 8) & 0xff, i & 0xff];
      var u = hmac.convert([...salt, ...indice]).bytes;
      final t = List<int>.from(u);
      for (var j = 1; j < iteraciones; j++) {
        u = hmac.convert(u).bytes;
        for (var k = 0; k < t.length; k++) {
          t[k] ^= u[k];
        }
      }
      salida.addAll(t);
    }
    return Uint8List.fromList(salida.sublist(0, largo));
  }

  static bool _igualesConstante(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}