// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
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
  final TextEditingController _passActualCtrl = TextEditingController();
  final TextEditingController _passNuevaCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final u = context.read<PosProvider>().usuarioActual;
    _nombreCtrl = TextEditingController(text: u?.nombre ?? '');
    _emailCtrl = TextEditingController(text: u?.email ?? '');
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _emailCtrl.dispose();
    _passActualCtrl.dispose();
    _passNuevaCtrl.dispose();
    super.dispose();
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
    if (u == null) return;

    final nombre = _nombreCtrl.text.trim();
    final email = _emailCtrl.text.trim().toLowerCase();
    if (nombre.isEmpty || email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completá un nombre y correo válido.')),
      );
      return;
    }

    String passwordFinal = u.password;
    if (_passNuevaCtrl.text.isNotEmpty) {
      if (_passActualCtrl.text != u.password) {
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
      u.copyWith(password: passwordFinal),
    );
    if (!mounted) return;

    await pos.recargarUsuarioActual();
    if (!mounted) return;
    _passActualCtrl.clear();
    _passNuevaCtrl.clear();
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
                          'Rol: ${rol?.nombre ?? '-'}',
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
          TextField(
            controller: _nombreCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nombre completo',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo electrónico (usado para recuperar clave)',
              border: OutlineInputBorder(),
            ),
          ),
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
            decoration: const InputDecoration(
              labelText: 'Nueva contraseña / PIN',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _guardarCambios,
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
                      'Historial: ${FiltroTiempoHelper.etiquetaAlcance(rol.diasHistorialMax)}',
                    ),
                    subtitle: Text(
                      'Carga por defecto: ${FiltroTiempoHelper.etiqueta(rol.rangoTiempoDefecto)}',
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
