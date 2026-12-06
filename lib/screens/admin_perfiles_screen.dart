// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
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
                  await _db.guardarConfigSmtp(data: {'email_remitente': correoCtrl.text, 'app_password': passCtrl.text, 'usuario': correoCtrl.text, 'password': passCtrl.text,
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
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final emailCtrl = TextEditingController(text: existente?.email ?? '');
    final passActualCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    int rolId = existente?.rolId ?? _roles.last.id!;
    String? fotoPath = existente?.fotoPath;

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
                  Text(
                    existente == null ? 'Nuevo Perfil' : 'Editar Perfil',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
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
                  TextField(
                    controller: nombreCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Nombre y Apellido *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico *',
                      border: OutlineInputBorder(),
                    ),
                  ),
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
                  if (existente != null) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: passActualCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Contraseña actual (obligatoria para cambiar clave)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: existente == null
                          ? 'Contraseña / PIN de ingreso *'
                          : 'Nueva contraseña / PIN (dejar vacío para mantener)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: () async {
                        final nombre = nombreCtrl.text.trim();
                        final email = emailCtrl.text.trim().toLowerCase();
                        final nuevaPass = passCtrl.text;
                        if (nombre.isEmpty ||
                            email.isEmpty ||
                            !email.contains('@') ||
                            (existente == null && nuevaPass.isEmpty)) {
                          messenger.showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Completá nombre, correo válido y contraseña.')),
                          );
                          return;
                        }

                        if (existente != null && nuevaPass.isNotEmpty) {
                          if (passActualCtrl.text != existente.password) {
                            messenger.showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'La contraseña actual ingresada es incorrecta.')),
                            );
                            return;
                          }
                        }

                        final pass = (existente != null && nuevaPass.isEmpty)
                            ? existente.password
                            : nuevaPass;

                        await _db.guardarUsuario(
                          Usuario(
                            id: existente?.id,
                            nombre: nombreCtrl.text.trim(),
                            email: emailCtrl.text.trim(),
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
                      },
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
        builder: (ctx, setModalState) => Padding(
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
                Text(
                  existente == null ? 'Nuevo Rol' : 'Configurar Rol',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nombreCtrl,
                  enabled: !(existente?.esSistema ?? false),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del rol *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  textCapitalization: TextCapitalization.sentences,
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
                  onChanged: (v) => setModalState(() => anular = v ?? false),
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
                  title: const Text('Auditar historial de cajas'),
                  value: cajas,
                  onChanged: (v) => setModalState(() => cajas = v ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Administrar perfiles y roles'),
                  value: perfiles,
                  onChanged: (v) => setModalState(() => perfiles = v ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Acceder a configuración de la app'),
                  subtitle: const Text('Tema, color de énfasis, sonidos y escáner'),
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
                    onPressed: () async {
                      final nombre = nombreCtrl.text.trim();
                      if (nombre.isEmpty) return;

                      await _db.guardarRol(
                        Rol(
                          id: existente?.id,
                          nombre: nombre,
                          descripcion: descCtrl.text.trim(),
                          puedeVender: true,
                          puedeAnularVentas: anular,
                          puedeMovimientosCaja: movs,
                          puedeEditarProductos: prods,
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
                    },
                    child: const Text('GUARDAR ROL',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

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
