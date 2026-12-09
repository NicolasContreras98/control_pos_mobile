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
import '../widgets/paginador_bar.dart';

class AdminPerfilesScreen extends StatefulWidget {
  const AdminPerfilesScreen({super.key});

  @override
  State<AdminPerfilesScreen> createState() => _AdminPerfilesScreenState();
}

class _AdminPerfilesScreenState extends State<AdminPerfilesScreen>
    with SingleTickerProviderStateMixin {
  final _db = DbService.instance;
  late final TabController _tabController;

  static const int _porPagina = 15;
  List<Usuario> _usuarios = [];
  int _paginaPerfiles = 0;
  List<Rol> _roles = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _cargarTodo();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _cargarTodo() async {
    final users = await _db.obtenerUsuarios();
    final roles = await _db.obtenerRoles();
    if (!mounted) return;
    setState(() {
      _usuarios = users;
      _roles = roles;
      _cargando = false;
    });
  }

  String _normalizarNombrePerfil(String raw) {
    final limpio = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.isEmpty) return '';
    return limpio
        .split(' ')
        .map((p) => p.isEmpty
            ? p
            : '')
        .join(' ');
  }

  FieldValidationState _validarNombrePerfil(
    String valor, {
    required bool esNuevo,
    required bool modificado,
  }) {
    final limpio = _normalizarNombrePerfil(valor);
    if (limpio.isEmpty) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'El nombre y apellido es obligatorio',
      );
    }
    if (!esNuevo && !modificado) {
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

  FieldValidationState _validarEmailPerfil(
    String valor, {
    required int? excluirUsuarioId,
    required bool esNuevo,
    required bool modificado,
  }) {
    final trimmed = valor.trim().toLowerCase();
    if (!esNuevo && !modificado) {
      return const FieldValidationState(
        status: FieldStatus.neutral,
        message: 'Sin cambios en el correo actual',
      );
    }
    if (trimmed.isEmpty) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'El correo electrónico es obligatorio',
      );
    }
    if (!trimmed.contains('@') || !trimmed.contains('.')) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ingresá un correo electrónico válido',
      );
    }
    final ocupados = _usuarios
        .where((u) => excluirUsuarioId == null || u.id != excluirUsuarioId)
        .map((u) => u.email.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();
    if (ocupados.contains(trimmed)) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ya existe otro perfil con ese correo',
      );
    }
    return const FieldValidationState(
      status: FieldStatus.validGreen,
      message: 'Correo disponible',
    );
  }

  FieldValidationState _validarPasswordPerfil(
    String passNueva,
    String passActual, {
    required Usuario? existente,
  }) {
    if (existente == null) {
      if (passNueva.isEmpty) {
        return const FieldValidationState(
          status: FieldStatus.invalidRed,
          message: 'La contraseña / PIN es obligatoria',
        );
      }
      if (passNueva.length < 4) {
        return const FieldValidationState(
          status: FieldStatus.invalidRed,
          message: 'Usá al menos 4 caracteres',
        );
      }
      return const FieldValidationState(
        status: FieldStatus.validGreen,
        message: 'Contraseña válida',
      );
    }

    if (passNueva.isEmpty && passActual.isEmpty) {
      return const FieldValidationState(
        status: FieldStatus.neutral,
        message: 'Dejar vacío para mantener la contraseña actual',
      );
    }
    if (passNueva.isEmpty) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ingresá la nueva contraseña para cambiarla',
      );
    }
    if (!PasswordHasher.verificar(passActual, existente.password)) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'La contraseña actual no coincide',
      );
    }
    if (passNueva.length < 4) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'La nueva contraseña debe tener al menos 4 caracteres',
      );
    }
    return const FieldValidationState(
      status: FieldStatus.validGreen,
      message: 'Nueva contraseña lista para guardar',
    );
  }

  FieldValidationState _validarNombreRol(
    String valor, {
    int? excluirRolId,
  }) {
    final ocupados = _roles
        .where((r) => excluirRolId == null || r.id != excluirRolId)
        .map((r) => r.nombre.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();

    return FormRules.validateRequiredText(
      value: valor,
      existingNormalizedValues: ocupados,
      emptyMessage: 'El nombre del rol es obligatorio',
      duplicateMessage: 'Ya existe un rol con ese nombre',
      validMessage: 'Nombre de rol disponible',
    );
  }

  Future<void> _abrirConfigCorreoSmtp() async {
    final actual = await _db.obtenerConfigSmtp();
    if (!mounted) return;

    final correoCtrl =
        TextEditingController(text: actual?['smtp_email']?.toString() ?? '');
    final passCtrl = TextEditingController();
    bool ocultar = true;
    final messenger = ScaffoldMessenger.of(context);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final scheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            title: const Text('Correo de Recuperación'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Configurá la cuenta Gmail desde la cual la app enviará los códigos de 6 dígitos cuando alguien olvide su contraseña.',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: correoCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Gmail remitente',
                      hintText: 'tukiosco@gmail.com',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: ocultar,
                    decoration: InputDecoration(
                      labelText: 'Contraseña de Aplicación (16 letras)',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(ocultar
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () =>
                            setDialogState(() => ocultar = !ocultar),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Se genera en tu Cuenta de Google → Seguridad → Verificación en 2 pasos → Contraseñas de aplicaciones.',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () async {
                  await _db.guardarConfigSmtp(data: {
                    'email_remitente': correoCtrl.text,
                    'app_password': passCtrl.text,
                    'usuario': correoCtrl.text,
                    'password': passCtrl.text,
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  messenger.showSnackBar(
                    const SnackBar(
                        content: Text('Configuración de correo guardada.')),
                  );
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _abrirFormularioPerfil([Usuario? existente]) async {
    if (_roles.isEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    final pos = context.read<PosProvider>();
    if (existente != null && existente.id != pos.usuarioActual?.id) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No podés editar datos de otros perfiles.')),
      );
      return;
    }

    final esNuevo = existente == null;
    final nombreInicialNorm = _normalizarNombrePerfil(existente?.nombre ?? '');
    final emailInicialLower = existente?.email.trim().toLowerCase() ?? '';

    final nombreCtrl = TextEditingController(text: nombreInicialNorm);
    final emailCtrl = TextEditingController(text: emailInicialLower);
    final codigoEmailCtrl = TextEditingController();
    final passActualCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    int rolId = existente?.rolId ?? _roles.last.id!;
    String? fotoPath = existente?.fotoPath;

    String? codigoEnviado;
    String? emailPendienteVerif;
    bool emailVerificado = false;
    bool enviandoCodigo = false;
    String? estadoCodigoMsg;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final modalScheme = Theme.of(ctx).colorScheme;
          final nombreModificado =
              _normalizarNombrePerfil(nombreCtrl.text) != nombreInicialNorm;
          final emailActualLower = emailCtrl.text.trim().toLowerCase();
          final emailModificado =
              esNuevo ? true : emailActualLower != emailInicialLower;

          if (!esNuevo && !emailModificado) {
            codigoEnviado = null;
            emailPendienteVerif = null;
            emailVerificado = false;
            estadoCodigoMsg = null;
          } else if (!esNuevo &&
              emailPendienteVerif != null &&
              emailActualLower != emailPendienteVerif) {
            emailVerificado = false;
            estadoCodigoMsg =
                'Modificaste el correo. Solicitá y verificá un código para este nuevo correo.';
          }

          final nombreVal = _validarNombrePerfil(
            nombreCtrl.text,
            esNuevo: esNuevo,
            modificado: nombreModificado,
          );
          final emailVal = _validarEmailPerfil(
            emailCtrl.text,
            excluirUsuarioId: existente?.id,
            esNuevo: esNuevo,
            modificado: emailModificado,
          );
          final passVal = _validarPasswordPerfil(
            passCtrl.text,
            passActualCtrl.text,
            existente: existente,
          );

          final hayCambios = esNuevo
              ? true
              : (nombreModificado ||
                  emailModificado ||
                  rolId != existente.rolId ||
                  fotoPath != existente.fotoPath ||
                  passCtrl.text.isNotEmpty);

          final nombreOk = _normalizarNombrePerfil(nombreCtrl.text).isNotEmpty;
          final emailOk = esNuevo
              ? emailVal.isValid
              : (!emailModificado || (emailVal.isValid && emailVerificado));

          final puedeGuardar =
              nombreOk && emailOk && passVal.isValid && hayCambios;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: (MediaQuery.viewInsetsOf(ctx).bottom > 0
                      ? MediaQuery.viewInsetsOf(ctx).bottom
                      : MediaQuery.viewPaddingOf(ctx).bottom) +
                  20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Volver'),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          esNuevo ? 'Nuevo Perfil' : 'Editar Perfil',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            final res = await FotoPerfilHelper.seleccionarFoto(
                              ctx,
                              fotoActual: fotoPath,
                            );
                            if (res.cambio) {
                              setModalState(() => fotoPath = res.ruta);
                            }
                          },
                          child: Stack(
                            children: [
                              AvatarPerfil(
                                fotoPath: fotoPath,
                                nombre: nombreCtrl.text,
                                radius: 40,
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: CircleAvatar(
                                  radius: 14,
                                  backgroundColor: modalScheme.primary,
                                  child: Icon(
                                    Icons.camera_alt,
                                    size: 15,
                                    color: modalScheme.onPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final res = await FotoPerfilHelper.seleccionarFoto(
                              ctx,
                              fotoActual: fotoPath,
                            );
                            if (res.cambio) {
                              setModalState(() => fotoPath = res.ruta);
                            }
                          },
                          icon: const Icon(Icons.photo_camera_outlined,
                              size: 18),
                          label: Text(
                            fotoPath == null ? 'Agregar foto' : 'Cambiar foto',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ValidatedFieldBox(
                    controller: nombreCtrl,
                    label: 'Nombre y Apellido *',
                    validation: nombreVal,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: emailCtrl,
                    label: 'Correo electrónico *',
                    validation: emailVal,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  if (!esNuevo && emailModificado && emailVal.isValid) ...[
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Confirmación por código al correo actual',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: modalScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Se enviará un código de 6 dígitos a  para autorizar el cambio.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: modalScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: enviandoCodigo
                                  ? null
                                  : () async {
                                      final codigo =
                                          EmailService.instance.generarCodigo6Digitos();
                                      setModalState(() {
                                        enviandoCodigo = true;
                                        estadoCodigoMsg = null;
                                      });
                                      final err = await EmailService.instance.enviarCodigoRecuperacion(
                                        destinatario: existente.email,
                                        nombreUsuario: existente.nombre,
                                        codigo: codigo,
                                      );
                                      setModalState(() {
                                        enviandoCodigo = false;
                                        codigoEnviado = codigo;
                                        emailPendienteVerif = emailActualLower;
                                        emailVerificado = false;
                                        estadoCodigoMsg = err == null
                                            ? 'Código enviado a . Ingresalo abajo.'
                                            : ' (Código local de prueba: )';
                                      });
                                    },
                              icon: const Icon(Icons.mark_email_read_outlined,
                                  size: 18),
                              label: Text(enviandoCodigo
                                  ? 'Enviando código...'
                                  : (codigoEnviado == null
                                      ? 'Enviar código al correo actual'
                                      : 'Reenviar código')),
                            ),
                            if (codigoEnviado != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: codigoEmailCtrl,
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
                                    onPressed: () {
                                      setModalState(() {
                                        if (codigoEmailCtrl.text.trim() ==
                                            codigoEnviado) {
                                          emailVerificado = true;
                                          estadoCodigoMsg =
                                              'Código verificado correctamente.';
                                        } else {
                                          emailVerificado = false;
                                          estadoCodigoMsg =
                                              'Código incorrecto.';
                                        }
                                      });
                                    },
                                    child: const Text('Verificar'),
                                  ),
                                ],
                              ),
                            ],
                            if (estadoCodigoMsg != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                estadoCodigoMsg!,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: emailVerificado
                                      ? Colors.green.shade700
                                      : modalScheme.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: rolId,
                    decoration: const InputDecoration(
                      labelText: 'Rol asignado',
                      border: OutlineInputBorder(),
                    ),
                    items: _roles
                        .map((r) => DropdownMenuItem(
                              value: r.id,
                              child: Text(r.nombre),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => rolId = v);
                    },
                  ),
                  if (!esNuevo) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: passActualCtrl,
                      obscureText: true,
                      onChanged: (_) => setModalState(() {}),
                      decoration: const InputDecoration(
                        labelText:
                            'Contraseña actual (obligatoria para cambiar clave)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: passCtrl,
                    label: esNuevo
                        ? 'Contraseña / PIN de ingreso *'
                        : 'Nueva contraseña / PIN (dejar vacío para mantener)',
                    validation: passVal,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: puedeGuardar
                          ? () async {
                              final nombre =
                                  _normalizarNombrePerfil(nombreCtrl.text);
                              final email = emailCtrl.text.trim().toLowerCase();
                              final nuevaPass = passCtrl.text;

                              final pass = (!esNuevo && nuevaPass.isEmpty)
                                  ? existente.password
                                  : nuevaPass;

                              await _db.guardarUsuario(
                                Usuario(
                                  id: existente?.id,
                                  nombre: nombre,
                                  email: email,
                                  password: pass,
                                  rolId: rolId,
                                  activo: existente?.activo ?? true,
                                  fotoPath: fotoPath,
                                ),
                              );
                              if (existente?.id != null &&
                                  existente!.id == pos.usuarioActual?.id) {
                                await pos.recargarUsuarioActual();
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            }
                          : null,
                      child: const Text('GUARDAR PERFIL',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future.delayed(const Duration(milliseconds: 350), () {
      nombreCtrl.dispose();
      emailCtrl.dispose();
      codigoEmailCtrl.dispose();
      passActualCtrl.dispose();
      passCtrl.dispose();
    });
    await _cargarTodo();
  }

  Future<void> _confirmarCambioEstado(Usuario u, bool nuevoEstado) async {
    final actual = context.read<PosProvider>().usuarioActual;
    if (u.id == actual?.id && !nuevoEstado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No podés desactivar tu propio perfil activo.')),
      );
      return;
    }

    final accion = nuevoEstado ? 'activar' : 'desactivar';
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${nuevoEstado ? 'Activar' : 'Desactivar'} perfil'),
        content: Text(
          '¿Seguro que querés $accion el perfil de ${u.nombre} (${u.email})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí'),
          ),
        ],
      ),
    );

    if (confirmado != true || u.id == null) return;
    await _db.cambiarEstadoUsuario(u.id!, nuevoEstado);
    await _cargarTodo();
  }

  Future<void> _abrirFormularioRol([Rol? existente]) async {
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final descCtrl = TextEditingController(text: existente?.descripcion ?? '');
    bool anular = existente?.puedeAnularVentas ?? false;
    bool movs = existente?.puedeMovimientosCaja ?? false;
    bool prods = existente?.puedeEditarProductos ?? false;
    bool desactivarProds = existente?.puedeDesactivarProductos ?? false;
    bool cajas = existente?.puedeVerHistorialCajas ?? false;
    bool perfiles = existente?.puedeAdministrarPerfiles ?? false;
    bool configurar = existente?.puedeConfigurar ?? false;
    int diasMax = existente?.diasHistorialMax ?? 0;
    String rangoDefecto = existente?.rangoTiempoDefecto ?? 'TURNO';
    final pos = context.read<PosProvider>();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final nombreVal = _validarNombreRol(
            nombreCtrl.text,
            excluirRolId: existente?.id,
          );
          final hayCambios = existente == null
              ? true
              : (nombreCtrl.text.trim() != existente.nombre.trim() ||
                  descCtrl.text.trim() != existente.descripcion.trim() ||
                  anular != existente.puedeAnularVentas ||
                  movs != existente.puedeMovimientosCaja ||
                  prods != existente.puedeEditarProductos ||
                  desactivarProds != existente.puedeDesactivarProductos ||
                  cajas != existente.puedeVerHistorialCajas ||
                  perfiles != existente.puedeAdministrarPerfiles ||
                  configurar != existente.puedeConfigurar ||
                  diasMax != existente.diasHistorialMax ||
                  rangoDefecto != existente.rangoTiempoDefecto);

          final puedeGuardar = nombreVal.isValid && hayCambios;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: (MediaQuery.viewInsetsOf(ctx).bottom > 0
                      ? MediaQuery.viewInsetsOf(ctx).bottom
                      : MediaQuery.viewPaddingOf(ctx).bottom) +
                  20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Volver'),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          existente == null ? 'Nuevo Rol' : 'Configurar Rol',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: nombreCtrl,
                    label: 'Nombre del rol *',
                    validation: nombreVal,
                    readOnly: existente?.esSistema ?? false,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Descripción breve',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Anular ventas cobradas'),
                    value: anular,
                    onChanged: (v) =>
                        setModalState(() => anular = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ingresos y retiros de efectivo'),
                    value: movs,
                    onChanged: (v) => setModalState(() => movs = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Editar productos y aumentar precios %'),
                    value: prods,
                    onChanged: (v) => setModalState(() => prods = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Desactivar productos (borrado lógico)'),
                    subtitle: const Text(
                      'Permite desactivar y reactivar productos desde el catálogo',
                    ),
                    value: desactivarProds,
                    onChanged: (v) =>
                        setModalState(() => desactivarProds = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auditar historial de cajas'),
                    value: cajas,
                    onChanged: (v) => setModalState(() => cajas = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Administrar perfiles y roles'),
                    value: perfiles,
                    onChanged: (v) =>
                        setModalState(() => perfiles = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Acceder a configuración de la app'),
                    subtitle:
                        const Text('Tema, color de énfasis, sonidos y escáner'),
                    value: configurar,
                    onChanged: (v) =>
                        setModalState(() => configurar = v ?? false),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: const [0, 7, 30, -1].contains(diasMax)
                        ? diasMax
                        : 0,
                    decoration: const InputDecoration(
                      labelText: 'Alcance máximo de historial',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 0, child: Text('Solo turno actual')),
                      DropdownMenuItem(
                          value: 7, child: Text('Hasta últimos 7 días')),
                      DropdownMenuItem(
                          value: 30, child: Text('Hasta últimos 30 días')),
                      DropdownMenuItem(
                          value: -1,
                          child: Text('Sin límite (historial completo)')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setModalState(() {
                        diasMax = v;
                        final tempRol = Rol(
                          nombre: '',
                          diasHistorialMax: diasMax,
                          rangoTiempoDefecto: rangoDefecto,
                        );
                        final validas = FiltroTiempoHelper.opcionesParaRol(
                          tempRol,
                          incluirTurno: true,
                        );
                        if (!validas.contains(rangoDefecto)) {
                          rangoDefecto = validas.first;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: FiltroTiempoHelper.opcionesParaRol(
                      Rol(
                        nombre: '',
                        diasHistorialMax: diasMax,
                        rangoTiempoDefecto: rangoDefecto,
                      ),
                      incluirTurno: true,
                    ).contains(rangoDefecto)
                        ? rangoDefecto
                        : FiltroTiempoHelper.turno,
                    decoration: const InputDecoration(
                      labelText: 'Filtro de tiempo por defecto',
                      border: OutlineInputBorder(),
                    ),
                    items: FiltroTiempoHelper.opcionesParaRol(
                      Rol(
                        nombre: '',
                        diasHistorialMax: diasMax,
                        rangoTiempoDefecto: rangoDefecto,
                      ),
                      incluirTurno: true,
                    )
                        .where((c) => c != FiltroTiempoHelper.personalizado)
                        .map((cod) => DropdownMenuItem(
                              value: cod,
                              child: Text(FiltroTiempoHelper.etiqueta(cod)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => rangoDefecto = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: puedeGuardar
                          ? () async {
                              final nombre = nombreCtrl.text.trim();

                              await _db.guardarRol(
                                Rol(
                                  id: existente?.id,
                                  nombre: nombre,
                                  descripcion: descCtrl.text.trim(),
                                  puedeVender: true,
                                  puedeAnularVentas: anular,
                                  puedeMovimientosCaja: movs,
                                  puedeEditarProductos: prods,
                                  puedeDesactivarProductos: desactivarProds,
                                  puedeVerHistorialCajas: cajas,
                                  puedeAdministrarPerfiles: perfiles,
                                  puedeConfigurar: configurar,
                                  rangoTiempoDefecto: rangoDefecto,
                                  diasHistorialMax: diasMax,
                                  esSistema: existente?.esSistema ?? false,
                                ),
                              );
                              await pos.recargarUsuarioActual();
                              if (ctx.mounted) Navigator.pop(ctx);
                            }
                          : null,
                      child: const Text('GUARDAR ROL',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    nombreCtrl.dispose();
    descCtrl.dispose();
    await _cargarTodo();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Administrar Perfiles'),
        actions: [
          IconButton(
            tooltip: 'Configurar correo de recuperación',
            icon: const Icon(Icons.mark_email_read_outlined),
            onPressed: _abrirConfigCorreoSmtp,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.people_outline), text: 'Perfiles'),
            Tab(icon: Icon(Icons.admin_panel_settings_outlined), text: 'Roles'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) {
            _abrirFormularioPerfil();
          } else {
            _abrirFormularioRol();
          }
        },
        icon: const Icon(Icons.add),
        label: AnimatedBuilder(
          animation: _tabController,
          builder: (_, _) => Text(
            _tabController.index == 0 ? 'Nuevo Perfil' : 'Nuevo Rol',
          ),
        ),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
                        itemCount: _usuarios
                            .skip(_paginaPerfiles * _porPagina)
                            .take(_porPagina)
                            .length,
                        itemBuilder: (_, i) {
                          final u = _usuarios
                              .skip(_paginaPerfiles * _porPagina)
                              .take(_porPagina)
                              .elementAt(i);
                          return Card(
                            child: ListTile(
                              onTap: () => _abrirFormularioPerfil(u),
                              leading: AvatarPerfil(
                                fotoPath: u.fotoPath,
                                nombre: u.nombre,
                                radius: 22,
                                backgroundColor: u.activo
                                    ? scheme.primaryContainer
                                    : scheme.surfaceContainerHighest,
                                foregroundColor: u.activo
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                              title: Text(
                                u.nombre,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: u.activo ? null : scheme.outline,
                                ),
                              ),
                              subtitle: Text(
                                '${u.email}\nRol: ${u.rol?.nombre ?? '-'}',
                              ),
                              isThreeLine: true,
                              trailing: Switch(
                                value: u.activo,
                                onChanged: (v) => _confirmarCambioEstado(u, v),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    PaginadorBar(
                      paginaActual: _paginaPerfiles,
                      totalItems: _usuarios.length,
                      itemsPorPagina: _porPagina,
                      onCambiarPagina: (p) =>
                          setState(() => _paginaPerfiles = p),
                    ),
                  ],
                ),
                ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    10,
                    12,
                    MediaQuery.viewPaddingOf(context).bottom + 80,
                  ),
                  itemCount: _roles.length,
                  itemBuilder: (_, i) {
                    final r = _roles[i];
                    return Card(
                      child: ListTile(
                        onTap: () => _abrirFormularioRol(r),
                        leading: const CircleAvatar(
                          child: Icon(Icons.security),
                        ),
                        title: Text(r.nombre,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(r.descripcion),
                        trailing: const Icon(Icons.edit_outlined),
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }
}