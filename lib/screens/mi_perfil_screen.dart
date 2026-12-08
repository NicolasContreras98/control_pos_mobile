import '../core/password_hasher.dart';
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/email_service.dart';
import '../core/form_validation.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';
import '../widgets/avatar_perfil.dart';

class MiPerfilScreen extends StatefulWidget {
  const MiPerfilScreen({super.key});

  @override
  State<MiPerfilScreen> createState() => _MiPerfilScreenState();
}

class _MiPerfilScreenState extends State<MiPerfilScreen> {
  final _db = DbService.instance;
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _emailCtrl;
  final TextEditingController _codigoEmailCtrl = TextEditingController();
  final TextEditingController _passActualCtrl = TextEditingController();
  final TextEditingController _passNuevaCtrl = TextEditingController();

  Set<String> _emailsOcupados = {};
  String _nombreInicial = '';
  String _emailInicial = '';
  String? _codigoEnviado;
  String? _emailPendienteVerificacion;
  bool _emailVerificado = false;
  bool _enviandoCodigo = false;
  String? _estadoCodigoMsg;

  @override
  void initState() {
    super.initState();
    final u = context.read<PosProvider>().usuarioActual;
    _nombreInicial = u?.nombre.trim() ?? '';
    _emailInicial = u?.email.trim().toLowerCase() ?? '';
    _nombreCtrl = TextEditingController(text: _nombreInicial)
      ..addListener(_onFormChanged);
    _emailCtrl = TextEditingController(text: _emailInicial)
      ..addListener(_onEmailChanged);
    _codigoEmailCtrl.addListener(_onFormChanged);
    _passActualCtrl.addListener(_onFormChanged);
    _passNuevaCtrl.addListener(_onFormChanged);
    _cargarOcupados(u?.id);
  }

  void _onFormChanged() {
    if (mounted) setState(() {});
  }

  void _onEmailChanged() {
    final actualLower = _emailCtrl.text.trim().toLowerCase();
    if (!_emailCambio(actualLower)) {
      _codigoEnviado = null;
      _emailPendienteVerificacion = null;
      _emailVerificado = false;
      _estadoCodigoMsg = null;
      _codigoEmailCtrl.clear();
    } else if (_emailPendienteVerificacion != null &&
        actualLower != _emailPendienteVerificacion) {
      _emailVerificado = false;
      _estadoCodigoMsg =
          'Modificaste el correo. Solicitá y verificá un código para este nuevo correo.';
    }
    if (mounted) setState(() {});
  }

  String _normalizarNombre(String raw) {
    final limpio = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.isEmpty) return '';
    return limpio
        .split(' ')
        .map((p) => p.isEmpty
            ? p
            : '')
        .join(' ');
  }

  bool _nombreCambio() {
    return _normalizarNombre(_nombreCtrl.text) !=
        _normalizarNombre(_nombreInicial);
  }

  bool _emailCambio([String? emailLower]) {
    final e = emailLower ?? _emailCtrl.text.trim().toLowerCase();
    return e != _emailInicial;
  }

  Future<void> _cargarOcupados(int? usuarioActualId) async {
    try {
      final usuarios = await _db.obtenerUsuarios();
      if (!mounted) return;
      final emails = <String>{};
      for (final item in usuarios) {
        if (usuarioActualId != null && item.id == usuarioActualId) continue;
        final e = item.email.trim().toLowerCase();
        if (e.isNotEmpty) emails.add(e);
      }
      setState(() {
        _emailsOcupados = emails;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _nombreCtrl.removeListener(_onFormChanged);
    _emailCtrl.removeListener(_onEmailChanged);
    _codigoEmailCtrl.removeListener(_onFormChanged);
    _passActualCtrl.removeListener(_onFormChanged);
    _passNuevaCtrl.removeListener(_onFormChanged);
    _nombreCtrl.dispose();
    _emailCtrl.dispose();
    _codigoEmailCtrl.dispose();
    _passActualCtrl.dispose();
    _passNuevaCtrl.dispose();
    super.dispose();
  }

  FieldValidationState _validarNombre() {
    final limpio = _normalizarNombre(_nombreCtrl.text);
    if (limpio.isEmpty) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'El nombre es obligatorio',
      );
    }
    if (!_nombreCambio()) {
      return const FieldValidationState(
        status: FieldStatus.neutral,
        message: 'Se permiten nombres iguales; se guardará normalizado',
      );
    }
    return const FieldValidationState(
      status: FieldStatus.neutral,
      message: 'Nombre normalizado listo para guardar',
    );
  }

  FieldValidationState _validarEmail() {
    final trimmed = _emailCtrl.text.trim().toLowerCase();
    if (!_emailCambio(trimmed)) {
      return const FieldValidationState(
        status: FieldStatus.neutral,
        message: 'Sin cambios en el correo actual',
      );
    }
    if (trimmed.isEmpty) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'El correo es obligatorio',
      );
    }
    if (!trimmed.contains('@') || !trimmed.contains('.')) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ingresá un correo electrónico válido',
      );
    }
    if (_emailsOcupados.contains(trimmed)) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ese correo ya está en uso por otro perfil',
      );
    }
    return const FieldValidationState(
      status: FieldStatus.validGreen,
      message: 'Correo disponible',
    );
  }

  Future<void> _enviarCodigoCambioEmail(Usuario u) async {
    final emailVal = _validarEmail();
    if (!emailVal.isValid || _enviandoCodigo) return;

    final nuevoEmail = _emailCtrl.text.trim().toLowerCase();
    final codigo = EmailService.instance.generarCodigo6Digitos();
    setState(() {
      _enviandoCodigo = true;
      _estadoCodigoMsg = null;
    });

    final err = await EmailService.instance.enviarCodigoRecuperacion(
      destinatario: u.email,
      nombreUsuario: u.nombre,
      codigo: codigo,
    );

    if (!mounted) return;
    setState(() {
      _enviandoCodigo = false;
      _codigoEnviado = codigo;
      _emailPendienteVerificacion = nuevoEmail;
      _emailVerificado = false;
      _estadoCodigoMsg = err == null
          ? 'Enviamos un código de 6 dígitos a . Ingresalo abajo para confirmar el cambio a .'
          : ' (Modo local: código generado para prueba: )';
    });
  }

  void _confirmarCodigoEmail() {
    final ingresado = _codigoEmailCtrl.text.trim();
    if (_codigoEnviado != null && ingresado == _codigoEnviado) {
      setState(() {
        _emailVerificado = true;
        _estadoCodigoMsg = 'Código verificado. Ya podés guardar el nuevo correo.';
      });
    } else {
      setState(() {
        _emailVerificado = false;
        _estadoCodigoMsg = 'El código ingresado no coincide.';
      });
    }
  }

  bool _cambioPasswordValido(Usuario u) {
    final actual = _passActualCtrl.text;
    final nueva = _passNuevaCtrl.text;
    if (actual.isEmpty && nueva.isEmpty) return true;
    if (nueva.isEmpty) return false;
    return PasswordHasher.verificar(actual, u.password) && nueva.length >= 4;
  }

  bool _tieneCambios(Usuario u) {
    return _nombreCambio() ||
        _emailCambio() ||
        _passNuevaCtrl.text.isNotEmpty;
  }

  bool _puedeGuardar(Usuario u) {
    final nombreOk = _normalizarNombre(_nombreCtrl.text).isNotEmpty;
    final emailCambio = _emailCambio();
    final emailOk = !emailCambio || (_validarEmail().isValid && _emailVerificado);
    return nombreOk &&
        emailOk &&
        _cambioPasswordValido(u) &&
        _tieneCambios(u);
  }

  Future<void> _cambiarFoto() async {
    final pos = context.read<PosProvider>();
    final u = pos.usuarioActual;
    if (u == null) return;

    final res = await FotoPerfilHelper.seleccionarFoto(
      context,
      fotoActual: u.fotoPath,
    );
    if (!res.cambio || !mounted) return;

    final actualizado = u.copyWith(
      fotoPath: res.ruta,
      limpiarFoto: res.ruta == null,
    );
    await _db.guardarUsuario(actualizado);
    await pos.recargarUsuarioActual();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.ruta == null
              ? 'Foto de perfil eliminada.'
              : 'Foto de perfil actualizada.',
        ),
      ),
    );
  }

  Future<void> _guardarCambios() async {
    final pos = context.read<PosProvider>();
    final u = pos.usuarioActual;
    if (u == null || !_puedeGuardar(u)) return;

    final nombre = _normalizarNombre(_nombreCtrl.text);
    final email = _emailCtrl.text.trim().toLowerCase();

    String passwordFinal = u.password;
    if (_passNuevaCtrl.text.isNotEmpty) {
      if (!PasswordHasher.verificar(_passActualCtrl.text, u.password)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('La contraseña actual ingresada es incorrecta.')),
        );
        return;
      }
      if (_passNuevaCtrl.text.length < 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('La nueva contraseña debe tener al menos 4 caracteres.')),
        );
        return;
      }
      passwordFinal = _passNuevaCtrl.text;
    }

    await _db.guardarUsuario(
      u.copyWith(
        nombre: nombre,
        email: email,
        password: passwordFinal,
      ),
    );
    if (!mounted) return;

    await pos.recargarUsuarioActual();
    await _cargarOcupados(u.id);
    if (!mounted) return;

    _nombreInicial = nombre;
    _emailInicial = email;
    _nombreCtrl.text = nombre;
    _codigoEnviado = null;
    _emailPendienteVerificacion = null;
    _emailVerificado = false;
    _estadoCodigoMsg = null;
    _codigoEmailCtrl.clear();
    _passActualCtrl.clear();
    _passNuevaCtrl.clear();
    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Datos de perfil actualizados.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = context.watch<PosProvider>().usuarioActual;
    if (u == null) return const SizedBox.shrink();
    final rol = u.rol;
    final scheme = Theme.of(context).colorScheme;
    final nombreValid = _validarNombre();
    final emailValid = _validarEmail();
    final emailCambio = _emailCambio();
    final habilitado = _puedeGuardar(u);

    return Scaffold(
      appBar: AppBar(title: const Text('Mi Perfil')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewPaddingOf(context).bottom + 24,
        ),
        children: [
          Card(
            color: scheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _cambiarFoto,
                    child: Stack(
                      children: [
                        AvatarPerfil(
                          fotoPath: u.fotoPath,
                          nombre: u.nombre,
                          radius: 34,
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: scheme.surface,
                            child: Icon(
                              Icons.camera_alt,
                              size: 15,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u.nombre,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          u.email,
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Rol: ',
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: _cambiarFoto,
                          child: Text(
                            'Tocá la foto para cambiarla',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: scheme.onPrimaryContainer,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Datos personales',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ValidatedFieldBox(
            controller: _nombreCtrl,
            label: 'Nombre completo',
            validation: nombreValid,
          ),
          const SizedBox(height: 12),
          ValidatedFieldBox(
            controller: _emailCtrl,
            label: 'Correo electrónico (usado para recuperar clave)',
            validation: emailValid,
            keyboardType: TextInputType.emailAddress,
          ),
          if (emailCambio && emailValid.isValid) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Verificación de seguridad para cambiar correo',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Por seguridad, enviaremos un código de 6 dígitos a tu correo actual ().',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _enviandoCodigo
                          ? null
                          : () => _enviarCodigoCambioEmail(u),
                      icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                      label: Text(_enviandoCodigo
                          ? 'Enviando código...'
                          : (_codigoEnviado == null
                              ? 'Enviar código al correo actual'
                              : 'Reenviar código al correo actual')),
                    ),
                    if (_codigoEnviado != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _codigoEmailCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              decoration: const InputDecoration(
                                labelText: 'Código de 6 dígitos',
                                counterText: '',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            onPressed: _confirmarCodigoEmail,
                            child: const Text('Verificar'),
                          ),
                        ],
                      ),
                    ],
                    if (_estadoCodigoMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _estadoCodigoMsg!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _emailVerificado
                              ? Colors.green.shade700
                              : scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          const Text('Cambiar contraseña (opcional)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _passActualCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Contraseña actual',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passNuevaCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Nueva contraseña / PIN',
              helperText: _passNuevaCtrl.text.isEmpty
                  ? null
                  : (_passNuevaCtrl.text.length >= 4
                      ? 'Longitud válida'
                      : 'Mínimo 4 caracteres'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: habilitado ? _guardarCambios : null,
              icon: const Icon(Icons.save),
              label: const Text('GUARDAR MIS DATOS',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          if (rol != null) ...[
            const SizedBox(height: 24),
            const Text('Permisos de tu rol',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _itemPermiso(
                      context, 'Registrar ventas en POS', rol.puedeVender),
                  _itemPermiso(
                      context, 'Anular ventas cobradas', rol.puedeAnularVentas),
                  _itemPermiso(context, 'Ingresos y retiros de caja',
                      rol.puedeMovimientosCaja),
                  _itemPermiso(context, 'Editar productos y aumentar precios',
                      rol.puedeEditarProductos),
                  _itemPermiso(context, 'Auditar historial de cajas',
                      rol.puedeVerHistorialCajas),
                  _itemPermiso(context, 'Administrar perfiles y roles',
                      rol.puedeAdministrarPerfiles),
                  _itemPermiso(context, 'Configurar apariencia y escáner',
                      rol.puedeConfigurar),
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.date_range, color: scheme.primary),
                    title: Text(
                      'Historial: ',
                    ),
                    subtitle: Text(
                      'Carga por defecto: ',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _itemPermiso(BuildContext context, String titulo, bool habilitado) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      leading: Icon(
        habilitado ? Icons.check_circle : Icons.cancel,
        color: habilitado ? scheme.primary : scheme.outline,
      ),
      title: Text(titulo),
    );
  }
}