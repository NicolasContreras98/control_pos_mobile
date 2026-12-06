// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/email_service.dart';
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
  final TextEditingController _emailCtrl = TextEditingController(text: 'admin@kiosco.com');
  final TextEditingController _passCtrl = TextEditingController(text: '1234');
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
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Completá tu correo y contraseña.');
      return;
    }

    setState(() {
      _validando = true;
      _error = null;
    });

    final ok = await context.read<PosProvider>().iniciarSesion(email, pass);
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

          Future<void> enviarCodigo() async {
            final email = emailRecCtrl.text.trim().toLowerCase();
            if (email.isEmpty || !email.contains('@')) {
              setDialogState(() {
                errorModal = 'Ingresá un correo electrónico válido.';
                infoModal = null;
              });
              return;
            }

            setDialogState(() {
              enviandoCorreo = true;
              errorModal = null;
              infoModal = null;
            });

            final usuario = await _db.obtenerUsuarioPorEmail(email);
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
                  TextField(
                    controller: emailRecCtrl,
                    enabled: codigoGenerado == null && !enviandoCorreo,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (codigoGenerado != null) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: codigoCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'Código de 6 dígitos',
                        prefixIcon: Icon(Icons.pin_outlined),
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: nuevaPassCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Nueva contraseña / PIN',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirmarPassCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirmar nueva contraseña',
                        prefixIcon: Icon(Icons.lock_reset),
                        border: OutlineInputBorder(),
                      ),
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
                  onPressed: enviandoCorreo ? null : enviarCodigo,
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
                  onPressed: () async {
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
                      setDialogState(
                          () => errorModal = 'Las contraseñas no coinciden.');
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
                  },
                  child: const Text('Cambiar contraseña'),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mostrarAyudaDefault = _perfilesActivos.any(
      (u) => u.email == 'admin@kiosco.com' && u.password == '1234',
    );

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
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passCtrl,
                focusNode: _passFocus,
                obscureText: _ocultarPass,
                onSubmitted: (_) => _ingresar(),
                decoration: InputDecoration(
                  labelText: 'Contraseña / PIN',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_ocultarPass
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _ocultarPass = !_ocultarPass),
                  ),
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
                  onPressed: _validando ? null : _ingresar,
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
