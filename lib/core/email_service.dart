import 'dart:math';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'db_service.dart';

class EmailService {
  EmailService._();
  static final EmailService instance = EmailService._();

  String generarCodigo6Digitos() {
    final rng = Random.secure();
    return (100000 + rng.nextInt(900000)).toString();
  }

  /// Devuelve null si el correo se envió con éxito, o el mensaje de error.
  Future<String?> enviarCodigoRecuperacion({
    required String destinatario,
    required String nombreUsuario,
    required String codigo,
  }) async {
    final config = await DbService.instance.obtenerConfigSmtp();
    final remitente = config?['email_remitente']?.toString() ?? '';
    final appPass = config?['app_password']?.toString() ?? '';

    if (remitente.isEmpty || appPass.isEmpty) {
      return 'El envío de correos aún no está configurado. Pedile al Administrador que cargue el Gmail remitente y su Contraseña de Aplicación desde Administrar Perfiles.';
    }

    final smtpServer = gmail(remitente, appPass);
    final mensaje = Message()
      ..from = Address(remitente, 'Control POS Mobile')
      ..recipients.add(destinatario.trim())
      ..subject = 'Código de recuperación - Control POS Mobile'
      ..text = '''
Hola $nombreUsuario,

Recibimos una solicitud para restablecer tu contraseña en Control POS Mobile.

Tu código de verificación es: $codigo

Ingresá este código en la aplicación para crear tu nueva contraseña. Si no solicitaste este cambio, ignorá este mensaje.
''';

    try {
      await send(mensaje, smtpServer);
      return null;
    } on MailerException catch (e) {
      return 'No se pudo enviar el correo (${e.message}). Verificá la conexión a internet y la Contraseña de Aplicación.';
    } catch (_) {
      return 'Error de conexión al intentar enviar el correo. Verificá tu acceso a internet.';
    }
  }
}