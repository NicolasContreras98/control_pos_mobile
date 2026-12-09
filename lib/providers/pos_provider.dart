import '../core/dev_login.dart';
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/db_service.dart';
import '../models/modelos.dart';

class PosProvider extends ChangeNotifier {
  final _db = DbService.instance;

  bool cargando = true;
  Usuario? usuarioActual;
  TurnoCaja? turnoActivo;
  List<Producto> accesosRapidos = [];
  final List<ItemCarrito> carrito = [];

  // Preferencias de aplicación y escáner
  ThemeMode themeMode = ThemeMode.system;
  int scannerCooldownMs = 3500;
  bool scannerSonido = true;
  bool scannerVibracion = true;
  bool sonidoCobro = true;
  int scannerAutoSleepSegundos = 60; // 0 = Nunca suspender
  bool scannerDespertarSensor = true;
  int accentColorValue = AppTheme.defaultAccentValue;

  Color get accentColor => Color(accentColorValue);

  Rol? get rolActual => usuarioActual?.rol;

  bool get puedeAnularVentas => rolActual?.puedeAnularVentas ?? false;
  bool get puedeMovimientosCaja => rolActual?.puedeMovimientosCaja ?? false;
  bool get puedeEditarProductos => rolActual?.puedeEditarProductos ?? false;
  bool get puedeDesactivarProductos => rolActual?.puedeDesactivarProductos ?? false;
  bool get puedeVerHistorialCajas =>
      rolActual?.puedeVerHistorialCajas ?? false;
  bool get puedeAdministrarPerfiles =>
      rolActual?.puedeAdministrarPerfiles ?? false;
  bool get puedeConfigurar => rolActual?.puedeConfigurar ?? false;
  String get rangoTiempoDefecto => rolActual?.rangoTiempoDefecto ?? 'TURNO';
  int get diasHistorialMax => rolActual?.diasHistorialMax ?? 0;

  double get totalCarrito =>
      carrito.fold<double>(0, (sum, item) => sum + item.subtotal);

  int get cantidadTotalItems =>
      carrito.fold<int>(0, (sum, item) => sum + item.cantidad);

  Future<void> inicializar() async {
    cargando = true;
    notifyListeners();

    await _cargarPreferencias();

    turnoActivo = await _db.obtenerTurnoAbierto();
    accesosRapidos = await _db.obtenerAccesosRapidos();

    if (turnoActivo?.usuarioId != null) {
      final op = await _db.obtenerUsuarioPorId(turnoActivo!.usuarioId!);
      if (op != null && op.activo) {
        usuarioActual = op;
      }
    }

    // Solo en desarrollo: entra sola con las credenciales de dev.json.
    if (DevLogin.activo && usuarioActual == null) {
      await iniciarSesion(DevLogin.email, DevLogin.pass);
    }

    cargando = false;
    notifyListeners();
  }

  Future<void> _cargarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    final modoStr = prefs.getString('theme_mode') ?? 'system';
    themeMode = switch (modoStr) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
    scannerCooldownMs = prefs.getInt('scanner_cooldown_ms') ?? 3500;
    scannerSonido = prefs.getBool('scanner_sonido') ?? true;
    scannerVibracion = prefs.getBool('scanner_vibracion') ?? true;
    sonidoCobro = prefs.getBool('sonido_cobro') ?? true;
    scannerAutoSleepSegundos = prefs.getInt('scanner_auto_sleep_seg') ?? 60;
    scannerDespertarSensor = prefs.getBool('scanner_despertar_sensor') ?? true;
    accentColorValue = prefs.getInt('accent_color_value') ?? AppTheme.defaultAccentValue;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final str = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await prefs.setString('theme_mode', str);
  }

  Future<void> setAccentColor(Color color) async {
    accentColorValue = color.toARGB32();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('accent_color_value', accentColorValue);
  }

  Future<void> setScannerCooldownMs(int ms) async {
    scannerCooldownMs = ms.clamp(1500, 8000);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('scanner_cooldown_ms', scannerCooldownMs);
  }

  Future<void> setScannerSonido(bool activo) async {
    scannerSonido = activo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('scanner_sonido', activo);
  }

  Future<void> setScannerVibracion(bool activo) async {
    scannerVibracion = activo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('scanner_vibracion', activo);
  }

  Future<void> setSonidoCobro(bool activo) async {
    sonidoCobro = activo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sonido_cobro', activo);
  }

  Future<void> setScannerAutoSleepSegundos(int segundos) async {
    scannerAutoSleepSegundos = segundos.clamp(0, 3600);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('scanner_auto_sleep_seg', scannerAutoSleepSegundos);
  }

  Future<void> setScannerDespertarSensor(bool activo) async {
    scannerDespertarSensor = activo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('scanner_despertar_sensor', activo);
  }

  Future<bool> iniciarSesion(String email, String password) async {
    final user = await _db.autenticarUsuario(email, password);
    if (user == null) return false;
    usuarioActual = user;
    turnoActivo = await _db.obtenerTurnoAbierto();
    accesosRapidos = await _db.obtenerAccesosRapidos();
    notifyListeners();
    return true;
  }

  Future<void> recargarUsuarioActual() async {
    if (usuarioActual?.id == null) return;
    final actualizado = await _db.obtenerUsuarioPorId(usuarioActual!.id!);
    if (actualizado != null) {
      usuarioActual = actualizado;
      notifyListeners();
    }
  }

  /// Cierra el turno de caja y cierra la sesión del operador automáticamente
  Future<void> cerrarTurnoYCerrarSesion(
    double efectivoRealContado, {
    String? observacionCierre,
  }) async {
    if (turnoActivo?.id == null) return;
    await _db.cerrarTurno(
      turnoActivo!.id!,
      efectivoRealContado,
      observacionCierre: observacionCierre,
    );
    turnoActivo = null;
    usuarioActual = null;
    carrito.clear();
    notifyListeners();
  }

  /// Devuelve false si hay una caja abierta (obligatorio cerrarla antes)
  bool cerrarSesion() {
    if (turnoActivo != null) return false;
    usuarioActual = null;
    carrito.clear();
    notifyListeners();
    return true;
  }

  Future<void> abrirTurno(
    double montoInicial, {
    String? observacionApertura,
  }) async {
    turnoActivo = await _db.abrirTurno(
      montoInicial,
      usuarioId: usuarioActual?.id,
      usuarioNombre: usuarioActual?.nombre,
      observacionApertura: observacionApertura,
    );
    notifyListeners();
  }

  Future<void> recargarTurno() async {
    turnoActivo = await _db.obtenerTurnoAbierto();
    notifyListeners();
  }

  Future<void> refrescarAccesosRapidos() async {
    accesosRapidos = await _db.obtenerAccesosRapidos();
    notifyListeners();
  }

  Future<Producto?> buscarPorCodigo(String codigo) =>
      _db.buscarPorCodigo(codigo);

  Future<List<Producto>> buscarPorTexto(String texto) =>
      _db.buscarProductos(query: texto);

  void agregarProducto(Producto producto) {
    if (!producto.activo) return;
    final index = carrito.indexWhere((i) =>
        (producto.id != null && i.producto.id == producto.id) ||
        i.producto.nombre == producto.nombre);

    if (index >= 0) {
      carrito[index].cantidad += 1;
    } else {
      carrito.add(ItemCarrito(producto: producto, cantidad: 1));
    }
    notifyListeners();
  }

  void cambiarCantidad(int index, int delta) {
    if (index < 0 || index >= carrito.length) return;
    final nueva = carrito[index].cantidad + delta;
    if (nueva <= 0) {
      carrito.removeAt(index);
    } else {
      carrito[index].cantidad = nueva;
    }
    notifyListeners();
  }

  void eliminarItem(int index) {
    if (index < 0 || index >= carrito.length) return;
    carrito.removeAt(index);
    notifyListeners();
  }

  void vaciarCarrito() {
    carrito.clear();
    notifyListeners();
  }

  Future<void> crearProductoRapido(Producto nuevo) async {
    final guardado = await _db.guardarProducto(nuevo);
    await refrescarAccesosRapidos();
    agregarProducto(guardado);
  }

  Future<void> finalizarVenta({
    required String metodoPago,
    required double montoEfectivo,
    required double montoTransferencia,
  }) async {
    if (turnoActivo?.id == null || carrito.isEmpty) return;

    await _db.registrarVenta(
      turnoId: turnoActivo!.id!,
      items: List.from(carrito),
      metodoPago: metodoPago,
      montoEfectivo: montoEfectivo,
      montoTransferencia: montoTransferencia,
    );

    carrito.clear();
    await recargarTurno();
  }
}
