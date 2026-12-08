import 'package:flutter/foundation.dart';
import '../core/dev_login.dart';
import '../core/password_hasher.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/email_service.dart';
import '../core/form_validation.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';
import '../widgets/avatar_perfil.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _db = DbService.instance;
  final TextEditingController _emailCtrl = TextEditingController(
    text: DevLogin.activo ? DevLogin.email : '',
  );
  final TextEditingController _passCtrl = TextEditingController(
    text: DevLogin.activo ? DevLogin.pass : '',
  );
  final FocusNode _passFocus = FocusNode();

  List<Usuario> _perfilesActivos = [];
  bool _ocultarPass = true;
  bool _validando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarPerfiles();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  FieldValidationState _validarEmail(String raw,
      {String validMessage = 'Correo válido'}) {
    final base = FormRules.validateRequiredText(
      value: raw,
      emptyMessage: 'El correo es obligatorio',
      validMessage: validMessage,
    );
    if (!base.isValid) return base;
    final trimmed = raw.trim();
    if (!trimmed.contains('@') || !trimmed.contains('.')) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ingresá un correo electrónico válido',
      );
    }
    return FieldValidationState(
      status: FieldStatus.validGreen,
      message: validMessage,
    );
  }

  Future<void> _cargarPerfiles() async {
    final lista = await _db.obtenerUsuarios(soloActivos: true);
    if (!mounted) return;
    setState(() {
      _perfilesActivos = lista;
      if (_emailCtrl.text.isEmpty && lista.length == 1) {
        _emailCtrl.text = lista.first.email;
      }
    });
  }

  Future<void> _ingresar() async {
    final emailVal = _validarEmail(_emailCtrl.text);
    final passVal = FormRules.validateRequiredText(
      value: _passCtrl.text,
      emptyMessage: 'Ingresá tu contraseña o PIN',
      validMessage: 'Clave ingresada',
    );
    if (!emailVal.isValid || !passVal.isValid) {
      setState(() => _error = 'Completá un correo válido y tu contraseña.');
      return;
    }

    setState(() {
      _validando = true;
      _error = null;
    });

    final ok = await context
        .read<PosProvider>()
        .iniciarSesion(_emailCtrl.text.trim(), _passCtrl.text);
    if (!mounted) return;

    if (!ok) {
      setState(() {
        _validando = false;
        _error =
            'Correo o contraseña incorrectos, o el perfil está desactivado.';
      });
    }
  }

  Future<void> _abrirRecuperarPassword() async {
    final emailRecCtrl = TextEditingController(text: _emailCtrl.text.trim());
    final codigoCtrl = TextEditingController();
    final nuevaPassCtrl = TextEditingController();
    final confirmarPassCtrl = TextEditingController();

    String? codigoGenerado;
    bool enviandoCorreo = false;
    String? errorModal;
    String? infoModal;
    final messenger = ScaffoldMessenger.of(context);

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final scheme = Theme.of(ctx).colorScheme;
          final emailRecVal = _validarEmail(
            emailRecCtrl.text,
            validMessage: 'Correo listo para enviar código',
          );

          final codigoLimpio = codigoCtrl.text.trim();
          final codigoVal = codigoLimpio.length == 6 &&
                  int.tryParse(codigoLimpio) != null
              ? const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Código de 6 dígitos ingresado',
                )
              : const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Ingresá el código de 6 dígitos',
                );

          final nuevaVal = nuevaPassCtrl.text.length >= 4
              ? const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Contraseña válida (mín. 4 caracteres)',
                )
              : const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Mínimo 4 caracteres',
                );

          final confirmarVal = confirmarPassCtrl.text.isNotEmpty &&
                  confirmarPassCtrl.text == nuevaPassCtrl.text
              ? const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Las contraseñas coinciden',
                )
              : FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: confirmarPassCtrl.text.isEmpty
                      ? 'Confirmá la nueva contraseña'
                      : 'Las contraseñas no coinciden',
                );

          final puedeEnviarCodigo = emailRecVal.isValid && !enviandoCorreo;
          final puedeCambiarPass = codigoGenerado != null &&
              codigoVal.isValid &&
              nuevaVal.isValid &&
              confirmarVal.isValid &&
              !enviandoCorreo;

          Future<void> enviarCodigo() async {
            if (!_validarEmail(emailRecCtrl.text).isValid) {
              setDialogState(() {
                errorModal = 'Ingresá un correo electrónico válido.';
                infoModal = null;
              });
              return;
            }

            final email = emailRecCtrl.text.trim().toLowerCase();
            setDialogState(() {
              enviandoCorreo = true;
              errorModal = null;
              infoModal = null;
            });

            final usuario = await _db.obtenerUsuarioPorEmail(email);
            if (!ctx.mounted) return;
            if (usuario == null) {
              setDialogState(() {
                enviandoCorreo = false;
                errorModal =
                    'No existe un perfil activo registrado con ese correo.';
              });
              return;
            }

            final codigo = EmailService.instance.generarCodigo6Digitos();
            final errEnvio =
                await EmailService.instance.enviarCodigoRecuperacion(
              destinatario: usuario.email,
              nombreUsuario: usuario.nombre,
              codigo: codigo,
            );

            if (!ctx.mounted) return;
            if (errEnvio != null) {
              setDialogState(() {
                enviandoCorreo = false;
                errorModal = errEnvio;
              });
              return;
            }

            setDialogState(() {
              enviandoCorreo = false;
              codigoGenerado = codigo;
              codigoCtrl.clear();
              infoModal =
                  'Enviamos un código de 6 dígitos a ${usuario.email}. Revisá tu bandeja de entrada o spam.';
            });
          }

          return AlertDialog(
            title: const Text('Recuperar Contraseña'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    codigoGenerado == null
                        ? 'Ingresá tu correo registrado y te enviaremos un código de verificación.'
                        : 'Ingresá el código que recibiste por correo y tu nueva contraseña.',
                    style:
                        TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: emailRecCtrl,
                    label: 'Correo electrónico *',
                    validation: emailRecVal,
                    readOnly: codigoGenerado != null || enviandoCorreo,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) => setDialogState(() => errorModal = null),
                  ),
                  if (codigoGenerado != null) ...[
                    const SizedBox(height: 12),
                    ValidatedFieldBox(
                      controller: codigoCtrl,
                      label: 'Código de 6 dígitos *',
                      validation: codigoVal,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() => errorModal = null),
                    ),
                    const SizedBox(height: 10),
                    ValidatedFieldBox(
                      controller: nuevaPassCtrl,
                      label: 'Nueva contraseña / PIN *',
                      validation: nuevaVal,
                      onChanged: (_) => setDialogState(() => errorModal = null),
                    ),
                    const SizedBox(height: 10),
                    ValidatedFieldBox(
                      controller: confirmarPassCtrl,
                      label: 'Confirmar nueva contraseña *',
                      validation: confirmarVal,
                      onChanged: (_) => setDialogState(() => errorModal = null),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: enviandoCorreo ? null : enviarCodigo,
                        child: const Text('Reenviar código'),
                      ),
                    ),
                  ],
                  if (infoModal != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: scheme.primary),
                      ),
                      child: Text(
                        infoModal!,
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (errorModal != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorModal!,
                      style: TextStyle(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: enviandoCorreo ? null : () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              if (codigoGenerado == null)
                FilledButton.icon(
                  onPressed: puedeEnviarCodigo ? enviarCodigo : null,
                  icon: enviandoCorreo
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(enviandoCorreo ? 'Enviando...' : 'Enviar código'),
                )
              else
                FilledButton(
                  onPressed: puedeCambiarPass
                      ? () async {
                          final codigoIngresado = codigoCtrl.text.trim();
                          final nueva = nuevaPassCtrl.text;
                          final confirmar = confirmarPassCtrl.text;

                          if (codigoIngresado != codigoGenerado) {
                            setDialogState(() => errorModal =
                                'El código ingresado no coincide con el enviado al correo.');
                            return;
                          }
                          if (nueva.length < 4) {
                            setDialogState(() => errorModal =
                                'La contraseña debe tener al menos 4 caracteres.');
                            return;
                          }
                          if (nueva != confirmar) {
                            setDialogState(() => errorModal =
                                'Las contraseñas no coinciden.');
                            return;
                          }

                          final email = emailRecCtrl.text.trim().toLowerCase();
                          await _db.actualizarPasswordPorEmail(email, nueva);

                          if (mounted) {
                            setState(() {
                              _emailCtrl.text = email;
                              _passCtrl.clear();
                              _error = null;
                            });
                          }
                          await _cargarPerfiles();
                          if (ctx.mounted) Navigator.pop(ctx);
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Contraseña actualizada. Ya podés ingresar con tu nueva clave.'),
                            ),
                          );
                        }
                      : null,
                  child: const Text('Cambiar contraseña'),
                ),
            ],
          );
        },
      ),
    );

    Future.delayed(const Duration(milliseconds: 350), () {
      emailRecCtrl.dispose();
      codigoCtrl.dispose();
      nuevaPassCtrl.dispose();
      confirmarPassCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mostrarAyudaDefault = kDebugMode &&
        _perfilesActivos.any(
          (u) => u.email == 'admin@kiosco.com' &&
              PasswordHasher.verificar('1234', u.password),
        );

    final emailVal = _validarEmail(_emailCtrl.text);
    final passVal = FormRules.validateRequiredText(
      value: _passCtrl.text,
      emptyMessage: 'Ingresá tu contraseña o PIN',
      validMessage: 'Clave ingresada',
    );
    final puedeIngresar =
        emailVal.isValid && passVal.isValid && !_validando;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Icon(Icons.point_of_sale, size: 68, color: scheme.primary),
              const SizedBox(height: 12),
              const Text(
                'Control POS Mobile',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Iniciá sesión para abrir tu turno de caja',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (_perfilesActivos.isNotEmpty) ...[
                const SizedBox(height: 20),
                SizedBox(
                  height: 70,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _perfilesActivos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final u = _perfilesActivos[i];
                      final seleccionado =
                          _emailCtrl.text.trim().toLowerCase() == u.email;
                      return ChoiceChip(
                        selected: seleccionado,
                        label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AvatarPerfil(
                                fotoPath: u.fotoPath,
                                nombre: u.nombre,
                                radius: 18,
                              ),
                              const SizedBox(width: 8),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.nombre,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    u.rol?.nombre ?? 'Operador',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: scheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        onSelected: (_) {
                          setState(() {
                            _emailCtrl.text = u.email;
                            _passCtrl.clear();
                            _error = null;
                          });
                          _passFocus.requestFocus();
                        },
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 20),
              ValidatedFieldBox(
                controller: _emailCtrl,
                label: 'Correo electrónico *',
                validation: emailVal,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 14),
              ValidatedFieldBox(
                controller: _passCtrl,
                label: 'Contraseña / PIN *',
                validation: passVal,
                onChanged: (_) => setState(() => _error = null),
                suffixIcon: IconButton(
                  icon: Icon(_ocultarPass
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () =>
                      setState(() => _ocultarPass = !_ocultarPass),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _abrirRecuperarPassword,
                  child: const Text('¿Olvidaste tu contraseña?'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 4),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: scheme.error, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: puedeIngresar ? _ingresar : null,
                  icon: const Icon(Icons.login),
                  label: const Text(
                    'INGRESAR AL SISTEMA',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (mostrarAyudaDefault) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text(
                    'Primer ingreso: admin@kiosco.com • Contraseña: 1234\nLuego podés cambiar tus datos desde Mi Perfil.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}