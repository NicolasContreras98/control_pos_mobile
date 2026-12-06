import 'package:flutter/services.dart';

class FeedbackService {
  static const MethodChannel _channel = MethodChannel('control_pos/feedback');

  static Future<String> notificarEscaneo({
    required bool sonido,
    required bool vibracion,
  }) async {
    final estados = <String>[];

    if (sonido) {
      try {
        final res = await _channel.invokeMethod<String>('beep');
        estados.add('Sonido: ${res ?? "OK"}');
      } on MissingPluginException {
        estados.add('Sonido: falta recompilar APK');
        try {
          await SystemSound.play(SystemSoundType.click);
        } catch (_) {}
      } catch (e) {
        estados.add('Sonido: $e');
      }
    }

    if (vibracion) {
      try {
        final res = await _channel.invokeMethod<String>('vibrate');
        estados.add('Vibración: ${res ?? "OK"}');
      } on MissingPluginException {
        estados.add('Vibración: falta recompilar APK');
        try {
          await HapticFeedback.heavyImpact();
        } catch (_) {}
      } catch (e) {
        estados.add('Vibración: $e');
      }
    }

    return estados.isEmpty
        ? 'Desactivado en configuración'
        : estados.join(' | ');
  }

  static Future<String> notificarCobro({required bool sonido}) async {
    if (!sonido) return 'Desactivado en configuración';
    try {
      final res = await _channel.invokeMethod<String>('cobro');
      return 'Sonido: ${res ?? "OK"}';
    } on MissingPluginException {
      try {
        final res = await _channel.invokeMethod<String>('beep');
        return 'Sonido (fallback): ${res ?? "OK"}';
      } catch (_) {
        try {
          await SystemSound.play(SystemSoundType.click);
        } catch (_) {}
        return 'Sonido: falta recompilar APK';
      }
    } catch (e) {
      return 'Sonido: $e';
    }
  }
}