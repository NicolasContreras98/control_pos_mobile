class RangoFechas {
  final DateTime desde;
  final DateTime hasta;
  const RangoFechas(this.desde, this.hasta);
}

class FiltroTiempoHelper {
  static const String turno = 'TURNO';
  static const String hoy = 'HOY';
  static const String ayer = 'AYER';
  static const String sieteDias = '7_DIAS';
  static const String treintaDias = '30_DIAS';
  static const String esteMes = 'ESTE_MES';
  static const String personalizado = 'PERSONALIZADO';
  static const String todo = 'TODO';

  static String etiqueta(String codigo) {
    return switch (codigo) {
      turno => 'Turno actual',
      hoy => 'Hoy',
      ayer => 'Ayer',
      sieteDias => 'Últimos 7 días',
      treintaDias => 'Últimos 30 días',
      esteMes => 'Este mes',
      personalizado => 'Personalizado',
      todo => 'Todo',
      _ => 'Hoy',
    };
  }

  static String etiquetaAlcance(int diasMax) {
    if (diasMax == 0) return 'Solo turno actual';
    if (diasMax < 0) return 'Sin límite (historial completo)';
    return 'Hasta $diasMax días';
  }

  static List<String> opcionesParaRol(
    Rol? rol, {
    bool incluirTurno = true,
  }) {
    final maxDias = rol?.diasHistorialMax ?? 0;
    if (maxDias == 0) {
      return [incluirTurno ? turno : hoy];
    }

    final lista = <String>[
      if (incluirTurno) turno,
      hoy,
      ayer,
      if (maxDias < 0 || maxDias >= 7) sieteDias,
      if (maxDias < 0 || maxDias >= 30) treintaDias,
      if (maxDias < 0) esteMes,
      if (maxDias < 0) personalizado,
    ];
    return lista;
  }

  static String rangoInicialParaRol(
    Rol? rol, {
    bool incluirTurno = true,
  }) {
    final permitidas = opcionesParaRol(rol, incluirTurno: incluirTurno);
    final def = rol?.rangoTiempoDefecto ?? (incluirTurno ? turno : hoy);
    if (permitidas.contains(def)) return def;
    if (!incluirTurno && def == turno && permitidas.contains(hoy)) return hoy;
    return permitidas.first;
  }

  static RangoFechas? calcularFechas(
    String codigo, {
    DateTime? customDesde,
    DateTime? customHasta,
    int diasMax = -1,
  }) {
    final ahora = DateTime.now();
    final hoyInicio = DateTime(ahora.year, ahora.month, ahora.day);
    final hoyFin = DateTime(ahora.year, ahora.month, ahora.day, 23, 59, 59, 999);

    RangoFechas? rango = switch (codigo) {
      hoy => RangoFechas(hoyInicio, hoyFin),
      ayer => RangoFechas(
          hoyInicio.subtract(const Duration(days: 1)),
          hoyInicio.subtract(const Duration(milliseconds: 1)),
        ),
      sieteDias => RangoFechas(
          hoyInicio.subtract(const Duration(days: 6)),
          hoyFin,
        ),
      treintaDias => RangoFechas(
          hoyInicio.subtract(const Duration(days: 29)),
          hoyFin,
        ),
      esteMes => RangoFechas(
          DateTime(ahora.year, ahora.month, 1),
          hoyFin,
        ),
      personalizado when customDesde != null && customHasta != null => RangoFechas(
          DateTime(customDesde.year, customDesde.month, customDesde.day),
          DateTime(
              customHasta.year, customHasta.month, customHasta.day, 23, 59, 59, 999),
        ),
      todo => null,
      _ => RangoFechas(hoyInicio, hoyFin),
    };

    if (diasMax > 0) {
      final limite = hoyInicio.subtract(Duration(days: diasMax - 1));
      if (rango == null) {
        return RangoFechas(limite, hoyFin);
      }
      if (rango.desde.isBefore(limite)) {
        return RangoFechas(limite, rango.hasta);
      }
    }
    return rango;
  }
}

class Producto {
  final int? id;
  final String? codigoBarras;
  final String nombre;
  final String categoria;
  final double precioCosto;
  final double precioVenta;
  final int stockActual;
  final int stockMinimo;
  final bool esAccesoRapido;
  final bool activo;

  Producto({
    this.id,
    this.codigoBarras,
    required this.nombre,
    this.categoria = 'General',
    this.precioCosto = 0,
    required this.precioVenta,
    this.stockActual = 0,
    this.stockMinimo = 3,
    this.esAccesoRapido = false,
    this.activo = true,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'codigo_barras': (codigoBarras != null && codigoBarras!.trim().isEmpty)
          ? null
          : codigoBarras?.trim(),
      'nombre': nombre.trim(),
      'categoria': categoria.trim(),
      'precio_costo': precioCosto,
      'precio_venta': precioVenta,
      'stock_actual': stockActual,
      'stock_minimo': stockMinimo,
      'es_acceso_rapido': esAccesoRapido ? 1 : 0,
      'activo': activo ? 1 : 0,
    };
  }

  /// Primera letra de cada palabra en mayúscula; el resto se respeta.
  /// "coca cola  1.5l" -> "Coca Cola 1.5l". Así "YPF" no se rompe.
  static String normalizarNombre(String texto) {
    return texto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + p.substring(1))
        .join(' ');
  }

  factory Producto.fromMap(Map<String, dynamic> map) {
    return Producto(
      id: (map['id'] as num?)?.toInt(),
      codigoBarras: map['codigo_barras']?.toString(),
      nombre: map['nombre']?.toString() ?? 'Producto sin nombre',
      categoria: map['categoria']?.toString() ?? 'General',
      precioCosto: (map['precio_costo'] as num?)?.toDouble() ?? 0,
      precioVenta: (map['precio_venta'] as num?)?.toDouble() ?? 0,
      stockActual: (map['stock_actual'] as num?)?.toInt() ?? 0,
      stockMinimo: (map['stock_minimo'] as num?)?.toInt() ?? 3,
      esAccesoRapido: ((map['es_acceso_rapido'] as num?)?.toInt() ?? 0) == 1,
      activo: ((map['activo'] as num?)?.toInt() ?? 1) == 1,
    );
  }

  Producto copyWith({
    int? id,
    String? codigoBarras,
    String? nombre,
    String? categoria,
    double? precioCosto,
    double? precioVenta,
    int? stockActual,
    int? stockMinimo,
    bool? esAccesoRapido,
    bool? activo,
  }) {
    return Producto(
      id: id ?? this.id,
      codigoBarras: codigoBarras ?? this.codigoBarras,
      nombre: nombre ?? this.nombre,
      categoria: categoria ?? this.categoria,
      precioCosto: precioCosto ?? this.precioCosto,
      precioVenta: precioVenta ?? this.precioVenta,
      stockActual: stockActual ?? this.stockActual,
      stockMinimo: stockMinimo ?? this.stockMinimo,
      esAccesoRapido: esAccesoRapido ?? this.esAccesoRapido,
      activo: activo ?? this.activo,
    );
  }
}

class ItemCarrito {
  final Producto producto;
  int cantidad;
  double precioUnitario;

  ItemCarrito({
    required this.producto,
    this.cantidad = 1,
    double? precioUnitario,
  }) : precioUnitario = precioUnitario ?? producto.precioVenta;

  double get subtotal => cantidad * precioUnitario;
}

class Rol {
  final int? id;
  final String nombre;
  final String descripcion;
  final bool puedeVender;
  final bool puedeAnularVentas;
  final bool puedeMovimientosCaja;
  final bool puedeEditarProductos;
  final bool puedeDesactivarProductos;
  final bool puedeVerHistorialCajas;
  final bool puedeAdministrarPerfiles;
  final bool puedeConfigurar;
  final String rangoTiempoDefecto;
  final int diasHistorialMax; // 0 = Solo turno actual, >0 = días máx, -1 = sin límite
  final bool esSistema;

  Rol({
    this.id,
    required this.nombre,
    this.descripcion = '',
    this.puedeVender = true,
    this.puedeAnularVentas = false,
    this.puedeMovimientosCaja = false,
    this.puedeEditarProductos = false,
    this.puedeDesactivarProductos = false,
    this.puedeVerHistorialCajas = false,
    this.puedeAdministrarPerfiles = false,
    this.puedeConfigurar = false,
    this.rangoTiempoDefecto = 'TURNO',
    this.diasHistorialMax = 0,
    this.esSistema = false,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nombre': nombre.trim(),
      'descripcion': descripcion.trim(),
      'puede_vender': puedeVender ? 1 : 0,
      'puede_anular_ventas': puedeAnularVentas ? 1 : 0,
      'puede_movimientos_caja': puedeMovimientosCaja ? 1 : 0,
      'puede_editar_productos': puedeEditarProductos ? 1 : 0,
      'puede_desactivar_productos': puedeDesactivarProductos ? 1 : 0,
      'puede_ver_historial_cajas': puedeVerHistorialCajas ? 1 : 0,
      'puede_administrar_perfiles': puedeAdministrarPerfiles ? 1 : 0,
      'puede_configurar': puedeConfigurar ? 1 : 0,
      'rango_tiempo_defecto': rangoTiempoDefecto,
      'dias_historial_max': diasHistorialMax,
      'es_sistema': esSistema ? 1 : 0,
    };
  }

  factory Rol.fromMap(Map<String, dynamic> map) {
    return Rol(
      puedeDesactivarProductos:
          ((map['puede_desactivar_productos'] as num?)?.toInt() ?? 0) == 1,
      id: (map['id'] as num?)?.toInt(),
      nombre: map['nombre']?.toString() ?? 'Operador',
      descripcion: map['descripcion']?.toString() ?? '',
      puedeVender: ((map['puede_vender'] as num?)?.toInt() ?? 1) == 1,
      puedeAnularVentas:
          ((map['puede_anular_ventas'] as num?)?.toInt() ?? 0) == 1,
      puedeMovimientosCaja:
          ((map['puede_movimientos_caja'] as num?)?.toInt() ?? 0) == 1,
      puedeEditarProductos:
          ((map['puede_editar_productos'] as num?)?.toInt() ?? 0) == 1,
      puedeVerHistorialCajas:
          ((map['puede_ver_historial_cajas'] as num?)?.toInt() ?? 0) == 1,
      puedeAdministrarPerfiles:
          ((map['puede_administrar_perfiles'] as num?)?.toInt() ?? 0) == 1,
      puedeConfigurar:
          ((map['puede_configurar'] as num?)?.toInt() ?? 0) == 1,
      rangoTiempoDefecto:
          map['rango_tiempo_defecto']?.toString() ?? 'TURNO',
      diasHistorialMax:
          (map['dias_historial_max'] as num?)?.toInt() ?? 0,
      esSistema: ((map['es_sistema'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

class Usuario {
  final int? id;
  final String email;
  final String nombre;
  final String password;
  final int rolId;
  final bool activo;
  final String? fotoPath;
  final Rol? rol;

  Usuario({
    this.id,
    required this.email,
    required this.nombre,
    required this.password,
    required this.rolId,
    this.activo = true,
    this.fotoPath,
    this.rol,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'email': email.trim().toLowerCase(),
      'nombre': nombre.trim(),
      'password': password,
      'rol_id': rolId,
      'activo': activo ? 1 : 0,
      'foto_path':
          (fotoPath != null && fotoPath!.trim().isEmpty) ? null : fotoPath,
    };
  }

  factory Usuario.fromMap(Map<String, dynamic> map, {Rol? rol}) {
    return Usuario(
      id: (map['id'] as num?)?.toInt(),
      email: map['email']?.toString() ?? '',
      nombre: map['nombre']?.toString() ?? 'Usuario',
      password: map['password']?.toString() ?? '',
      rolId: (map['rol_id'] as num?)?.toInt() ?? 3,
      activo: ((map['activo'] as num?)?.toInt() ?? 1) == 1,
      fotoPath: map['foto_path']?.toString(),
      rol: rol,
    );
  }

  Usuario copyWith({
    int? id,
    String? email,
    String? nombre,
    String? password,
    int? rolId,
    bool? activo,
    String? fotoPath,
    bool limpiarFoto = false,
    Rol? rol,
  }) {
    return Usuario(
      id: id ?? this.id,
      email: email ?? this.email,
      nombre: nombre ?? this.nombre,
      password: password ?? this.password,
      rolId: rolId ?? this.rolId,
      activo: activo ?? this.activo,
      fotoPath: limpiarFoto ? null : (fotoPath ?? this.fotoPath),
      rol: rol ?? this.rol,
    );
  }
}

class TurnoCaja {
  final int? id;
  final int? usuarioId;
  final String? usuarioNombre;
  final String fechaApertura;
  final String? fechaCierre;
  final double montoInicial;
  final double totalEfectivoSistema;
  final double totalTransferenciaSistema;
  final double totalIngresos;
  final double totalRetiros;
  final double? efectivoRealContado;
  final String? observacionApertura;
  final String? observacionCierre;
  final String estado; // 'ABIERTO' o 'CERRADO'

  TurnoCaja({
    this.id,
    this.usuarioId,
    this.usuarioNombre,
    required this.fechaApertura,
    this.fechaCierre,
    required this.montoInicial,
    this.totalEfectivoSistema = 0,
    this.totalTransferenciaSistema = 0,
    this.totalIngresos = 0,
    this.totalRetiros = 0,
    this.efectivoRealContado,
    this.observacionApertura,
    this.observacionCierre,
    this.estado = 'ABIERTO',
  });

  double get esperadoEnCajon =>
      montoInicial + totalEfectivoSistema + totalIngresos - totalRetiros;

  double get totalVentasTurno =>
      totalEfectivoSistema + totalTransferenciaSistema;

  double? get diferenciaCierre => efectivoRealContado != null
      ? efectivoRealContado! - esperadoEnCajon
      : null;

  factory TurnoCaja.fromMap(Map<String, dynamic> map) {
    return TurnoCaja(
      id: (map['id'] as num?)?.toInt(),
      usuarioId: (map['usuario_id'] as num?)?.toInt(),
      usuarioNombre: map['usuario_nombre']?.toString(),
      fechaApertura:
          map['fecha_apertura']?.toString() ?? DateTime.now().toIso8601String(),
      fechaCierre: map['fecha_cierre']?.toString(),
      montoInicial: (map['monto_inicial'] as num?)?.toDouble() ?? 0,
      totalEfectivoSistema:
          (map['total_efectivo_sistema'] as num?)?.toDouble() ?? 0,
      totalTransferenciaSistema:
          (map['total_transferencia_sistema'] as num?)?.toDouble() ?? 0,
      totalIngresos: (map['total_ingresos'] as num?)?.toDouble() ?? 0,
      totalRetiros: (map['total_retiros'] as num?)?.toDouble() ?? 0,
      efectivoRealContado:
          (map['efectivo_real_contado'] as num?)?.toDouble(),
      observacionApertura: map['observacion_apertura']?.toString(),
      observacionCierre: map['observacion_cierre']?.toString(),
      estado: map['estado']?.toString() ?? 'CERRADO',
    );
  }
}

class Venta {
  final int? id;
  final int turnoId;
  final String fechaHora;
  final double total;
  final String metodoPago; // 'EFECTIVO', 'TRANSFERENCIA', 'MIXTO'
  final double montoEfectivo;
  final double montoTransferencia;
  final bool anulada;

  Venta({
    this.id,
    required this.turnoId,
    required this.fechaHora,
    required this.total,
    required this.metodoPago,
    required this.montoEfectivo,
    required this.montoTransferencia,
    this.anulada = false,
  });

  factory Venta.fromMap(Map<String, dynamic> map) {
    return Venta(
      id: (map['id'] as num?)?.toInt(),
      turnoId: (map['turno_id'] as num?)?.toInt() ?? 0,
      fechaHora:
          map['fecha_hora']?.toString() ?? DateTime.now().toIso8601String(),
      total: (map['total'] as num?)?.toDouble() ?? 0,
      metodoPago: map['metodo_pago']?.toString() ?? 'EFECTIVO',
      montoEfectivo: (map['monto_efectivo'] as num?)?.toDouble() ?? 0,
      montoTransferencia:
          (map['monto_transferencia'] as num?)?.toDouble() ?? 0,
      anulada: ((map['anulada'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

class DetalleVenta {
  final int? id;
  final int ventaId;
  final int? productoId;
  final String nombreProducto;
  final int cantidad;
  final double precioUnitario;
  final double subtotal;

  DetalleVenta({
    this.id,
    required this.ventaId,
    this.productoId,
    required this.nombreProducto,
    required this.cantidad,
    required this.precioUnitario,
    required this.subtotal,
  });

  factory DetalleVenta.fromMap(Map<String, dynamic> map) {
    return DetalleVenta(
      id: (map['id'] as num?)?.toInt(),
      ventaId: (map['venta_id'] as num?)?.toInt() ?? 0,
      productoId: (map['producto_id'] as num?)?.toInt(),
      nombreProducto: map['nombre_producto']?.toString() ?? 'Producto',
      cantidad: (map['cantidad'] as num?)?.toInt() ?? 1,
      precioUnitario: (map['precio_unitario'] as num?)?.toDouble() ?? 0,
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
    );
  }
}

class MovimientoCaja {
  final int? id;
  final int turnoId;
  final String tipo; // 'INGRESO' o 'RETIRO'
  final double monto;
  final String motivo;
  final String fechaHora;

  MovimientoCaja({
    this.id,
    required this.turnoId,
    required this.tipo,
    required this.monto,
    required this.motivo,
    required this.fechaHora,
  });

  factory MovimientoCaja.fromMap(Map<String, dynamic> map) {
    return MovimientoCaja(
      id: (map['id'] as num?)?.toInt(),
      turnoId: (map['turno_id'] as num?)?.toInt() ?? 0,
      tipo: map['tipo']?.toString() ?? 'INGRESO',
      monto: (map['monto'] as num?)?.toDouble() ?? 0,
      motivo: map['motivo']?.toString() ?? '',
      fechaHora:
          map['fecha_hora']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }
}