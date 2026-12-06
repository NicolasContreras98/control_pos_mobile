// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'providers/pos_provider.dart';
import 'screens/admin_perfiles_screen.dart';
import 'screens/caja_screen.dart';
import 'screens/catalogo_screen.dart';
import 'screens/importar_base_datos_screen.dart';
import 'screens/configuracion_screen.dart';
import 'screens/historial_screen.dart';
import 'screens/historial_turnos_screen.dart';
import 'screens/login_screen.dart';
import 'screens/mi_perfil_screen.dart';
import 'screens/pos_screen.dart';
import 'widgets/avatar_perfil.dart';

Future<void> _activarPantallaCompleta() async {
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _activarPantallaCompleta();
  runApp(
    ChangeNotifierProvider(
      create: (_) => PosProvider()..inicializar(),
      child: const ControlPosApp(),
    ),
  );
}

class ControlPosApp extends StatefulWidget {
  const ControlPosApp({super.key});

  @override
  State<ControlPosApp> createState() => _ControlPosAppState();
}

class _ControlPosAppState extends State<ControlPosApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activarPantallaCompleta();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _activarPantallaCompleta();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final apariencia = context.select<PosProvider, ({ThemeMode mode, Color accent})>(
      (p) => (mode: p.themeMode, accent: p.accentColor),
    );

    return MaterialApp(
      title: 'Control POS Mobile',
      debugShowCheckedModeBanner: false,
      themeMode: apariencia.mode,
      theme: AppTheme.buildTheme(
        brightness: Brightness.light,
        accentColor: apariencia.accent,
      ),
      darkTheme: AppTheme.buildTheme(
        brightness: Brightness.dark,
        accentColor: apariencia.accent,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tabIndex = 0;
  bool _wasLogueado = false;
  final _obsAperturaCtrl = TextEditingController();
  final TextEditingController _montoInicialCtrl =
      TextEditingController(text: '0');

  @override
  void dispose() {
    _montoInicialCtrl.dispose();
    _obsAperturaCtrl.dispose();
    super.dispose();
  }

  void _intentarCerrarSesion(BuildContext context, PosProvider pos) {
    Navigator.pop(context);
    final ok = pos.cerrarSesion();
    if (!ok) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Caja abierta'),
          content: const Text(
            'Tenés un turno de caja abierto. Al cerrar la caja y confirmar el arqueo se cerrará tu sesión automáticamente.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Entendido'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 2);
              },
              child: const Text('Ir a Caja'),
            ),
          ],
        ),
      );
    }
  }

  Widget _construirDrawer(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final usuario = pos.usuarioActual;
    final headerBg = Color.lerp(pos.accentColor, Colors.black, 0.28)!;

    return Drawer(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.viewPaddingOf(context).top + 22,
                20,
                18,
              ),
              color: headerBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarPerfil(
                    fotoPath: usuario?.fotoPath,
                    nombre: usuario?.nombre,
                    radius: 28,
                    backgroundColor: Colors.white24,
                    foregroundColor: Colors.white,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    usuario?.nombre ?? 'Control POS Mobile',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    usuario?.rol?.nombre ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          SliverList.list(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                leading: Icon(Icons.account_circle_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text(
                  'Mi Perfil',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.1,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    'Mis datos, contraseña y permisos',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                    ),
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MiPerfilScreen()),
                  );
                },
              ),
              if (pos.puedeAdministrarPerfiles)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: Icon(Icons.manage_accounts_outlined, color: Theme.of(context).colorScheme.primary),
                  title: Text(
                    'Administrar Perfiles',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      'Empleados, correos, claves y roles',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AdminPerfilesScreen()),
                    );
                  },
                ),
              if (pos.puedeVerHistorialCajas)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: Icon(Icons.history_edu, color: Theme.of(context).colorScheme.primary),
                  title: Text(
                    'Historial de Sesiones de Caja',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      'Arqueos, movimientos y ventas por turno',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HistorialTurnosScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: Icon(Icons.storage_rounded, color: Theme.of(context).colorScheme.primary),
                  title: Text(
                    'Importar base de datos',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      'Seleccionar archivo, vista previa y aplicar',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ImportarBaseDatosScreen(),
                      ),
                    );
                  },
                ),
              if (pos.puedeConfigurar)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: Icon(Icons.settings_outlined, color: Theme.of(context).colorScheme.primary),
                  title: Text(
                    'Configuración',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      pos.puedeAdministrarPerfiles
                          ? 'Tema, color de énfasis, batería y escáner'
                          : 'Tema, color de énfasis, sonido y escáner',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ConfiguracionScreen()),
                    );
                  },
                ),
            ],
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewPaddingOf(context).bottom + 8,
                  ),
                  child: ListTile(
                    leading: Icon(Icons.logout, color: Colors.red.shade400),
                    title: Text(
                      'Cerrar Sesión / Cambiar Perfil',
                      style: TextStyle(
                        color: Colors.red.shade400,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () => _intentarCerrarSesion(context, pos),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirPantallaActiva() {
    void abrirMenu() => _scaffoldKey.currentState?.openDrawer();

    return IndexedStack(
      index: _tabIndex,
      children: [
        PosScreen(isActive: _tabIndex == 0, onOpenMenu: abrirMenu),
        CatalogoScreen(isActive: _tabIndex == 1, onOpenMenu: abrirMenu),
        CajaScreen(isActive: _tabIndex == 2, onOpenMenu: abrirMenu),
        HistorialScreen(isActive: _tabIndex == 3, onOpenMenu: abrirMenu),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final estado = context.select<PosProvider,
        ({bool cargando, bool logueado, bool cajaAbierta, String nombre})>(
      (p) => (
        cargando: p.cargando,
        logueado: p.usuarioActual != null,
        cajaAbierta: p.turnoActivo != null,
        nombre: p.usuarioActual?.nombre ?? '',
      ),
    );

    if (estado.cargando) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!estado.logueado) {
      _wasLogueado = false;
      return const LoginScreen();
    }
    if (!_wasLogueado) {
      _wasLogueado = true;
      if (_tabIndex != 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _tabIndex != 0) {
            setState(() => _tabIndex = 0);
          }
        });
      }
    }

    if (!estado.cajaAbierta) {
      return Scaffold(
        appBar: AppBar(title: const Text('Control POS Mobile')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.point_of_sale, size: 72, color: scheme.primary),
              const SizedBox(height: 16),
              const Text(
                'Apertura de Caja',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Operador: ${estado.nombre}',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: scheme.primary, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Ingresá el cambio inicial en efectivo para comenzar a vender.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _montoInicialCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                decoration: const InputDecoration(
                  labelText: 'Cambio inicial en caja (\$)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _obsAperturaCtrl,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Observaciones de apertura (opcional)',
                  hintText: 'Ej: Billetes chicos para cambio, turno mañana...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: () {
                    final limpio =
                        _montoInicialCtrl.text.trim().replaceAll(',', '.');
                    final monto = double.tryParse(limpio) ?? 0;
                    context.read<PosProvider>().abrirTurno(
                          monto,
                          observacionApertura: _obsAperturaCtrl.text,
                        );
                  },
                  icon: const Icon(Icons.lock_open),
                  label: const Text(
                    'ABRIR CAJA Y EMPEZAR',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      drawer: _construirDrawer(context),
      body: SafeArea(
        child: _construirPantallaActiva(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) {
          if (_tabIndex != i) {
            setState(() => _tabIndex = i);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner),
            label: 'Vender',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Productos',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Caja',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Ventas',
          ),
        ],
      ),
    );
  }
}
