import 'password_hasher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../models/modelos.dart';

class DbService {
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  static const String _claveSmtpPass = 'smtp_app_password';
  static final String _hashAdminDefault = PasswordHasher.hash('1234');
  static final DbService instance = DbService._internal();
  DbService._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'control_pos.db');

    return openDatabase(
      path,
      version: 3,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          try {
            await db.execute("ALTER TABLE productos ADD COLUMN activo INTEGER NOT NULL DEFAULT 1");
          } catch (_) {}
          try {
            await db.execute("ALTER TABLE roles ADD COLUMN puede_desactivar_productos INTEGER NOT NULL DEFAULT 0");
          } catch (_) {}
          try {
            await db.execute("UPDATE roles SET puede_desactivar_productos = 1 WHERE LOWER(nombre) LIKE '%admin%'");
          } catch (_) {}
        }
        if (oldVersion < 3) {
          try {
            await db.execute("ALTER TABLE productos ADD COLUMN desactivado_por_stock INTEGER NOT NULL DEFAULT 0");
          } catch (_) {}
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS roles (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nombre TEXT NOT NULL UNIQUE,
            descripcion TEXT NOT NULL DEFAULT '',
            puede_vender INTEGER NOT NULL DEFAULT 1,
            puede_anular_ventas INTEGER NOT NULL DEFAULT 0,
            puede_movimientos_caja INTEGER NOT NULL DEFAULT 0,
            puede_editar_productos INTEGER NOT NULL DEFAULT 0,
            puede_desactivar_productos INTEGER NOT NULL DEFAULT 0,
            puede_ver_historial_cajas INTEGER NOT NULL DEFAULT 0,
            puede_administrar_perfiles INTEGER NOT NULL DEFAULT 0,
            puede_configurar INTEGER NOT NULL DEFAULT 0,
            rango_tiempo_defecto TEXT NOT NULL DEFAULT 'TURNO',
            dias_historial_max INTEGER NOT NULL DEFAULT 0,
            es_sistema INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS usuarios (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            email TEXT NOT NULL UNIQUE,
            nombre TEXT NOT NULL,
            password TEXT NOT NULL,
            rol_id INTEGER NOT NULL DEFAULT 1,
            activo INTEGER NOT NULL DEFAULT 1,
            foto_path TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS config_smtp (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            host TEXT NOT NULL DEFAULT '',
            puerto INTEGER NOT NULL DEFAULT 587,
            usuario TEXT NOT NULL DEFAULT '',
            password TEXT NOT NULL DEFAULT '',
            ssl INTEGER NOT NULL DEFAULT 1,
            email_remitente TEXT NOT NULL DEFAULT '',
            app_password TEXT NOT NULL DEFAULT ''
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS turnos_caja (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            usuario_id INTEGER,
            usuario_nombre TEXT,
            fecha_apertura TEXT NOT NULL,
            fecha_cierre TEXT,
            monto_inicial REAL NOT NULL DEFAULT 0.0,
            total_efectivo_sistema REAL NOT NULL DEFAULT 0.0,
            total_transferencia_sistema REAL NOT NULL DEFAULT 0.0,
            total_ingresos REAL NOT NULL DEFAULT 0.0,
            total_retiros REAL NOT NULL DEFAULT 0.0,
            efectivo_real_contado REAL,
            observacion_apertura TEXT,
            observacion_cierre TEXT,
            estado TEXT NOT NULL DEFAULT 'ABIERTO'
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS movimientos_caja (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            turno_id INTEGER NOT NULL,
            tipo TEXT NOT NULL,
            monto REAL NOT NULL DEFAULT 0.0,
            motivo TEXT NOT NULL DEFAULT '',
            fecha_hora TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS productos (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            codigo_barras TEXT UNIQUE,
            nombre TEXT NOT NULL,
            categoria TEXT NOT NULL DEFAULT 'General',
            precio_costo REAL NOT NULL DEFAULT 0.0,
            precio_venta REAL NOT NULL DEFAULT 0.0,
            stock_actual INTEGER NOT NULL DEFAULT 0,
            stock_minimo INTEGER NOT NULL DEFAULT 3,
            es_acceso_rapido INTEGER NOT NULL DEFAULT 0,
            activo INTEGER NOT NULL DEFAULT 1,
            desactivado_por_stock INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS ventas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            turno_id INTEGER NOT NULL,
            fecha_hora TEXT NOT NULL,
            total REAL NOT NULL DEFAULT 0.0,
            metodo_pago TEXT NOT NULL DEFAULT 'EFECTIVO',
            monto_efectivo REAL NOT NULL DEFAULT 0.0,
            monto_transferencia REAL NOT NULL DEFAULT 0.0,
            anulada INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS detalle_ventas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            venta_id INTEGER NOT NULL,
            producto_id INTEGER,
            nombre_producto TEXT NOT NULL,
            cantidad INTEGER NOT NULL DEFAULT 1,
            precio_unitario REAL NOT NULL DEFAULT 0.0,
            subtotal REAL NOT NULL DEFAULT 0.0
          )
        ''');

        await db.insert(
          'roles',
          {
            'id': 1,
            'nombre': 'Administrador',
            'descripcion': 'Acceso total al sistema',
            'puede_vender': 1,
            'puede_anular_ventas': 1,
            'puede_movimientos_caja': 1,
            'puede_editar_productos': 1,
            'puede_desactivar_productos': 1,
            'puede_ver_historial_cajas': 1,
            'puede_administrar_perfiles': 1,
            'puede_configurar': 1,
            'rango_tiempo_defecto': 'TODO',
            'dias_historial_max': -1,
            'es_sistema': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        await db.insert(
          'roles',
          {
            'id': 2,
            'nombre': 'Cajero',
            'descripcion': 'Operacion de caja y ventas',
            'puede_vender': 1,
            'puede_anular_ventas': 0,
            'puede_movimientos_caja': 1,
            'puede_editar_productos': 0,
            'puede_ver_historial_cajas': 0,
            'puede_administrar_perfiles': 0,
            'puede_configurar': 0,
            'rango_tiempo_defecto': 'TURNO',
            'dias_historial_max': 0,
            'es_sistema': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        await db.insert(
          'usuarios',
          {
            'email': 'admin@kiosco.com',
            'nombre': 'Admin',
            'password': _hashAdminDefault,
            'rol_id': 1,
            'activo': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        await seedProductosDesdeAssetCsv(db);
      },
      onOpen: (db) async {
        await db.delete(
          'usuarios',
          where: 'email = ?',
          whereArgs: ['admin@controlsoftware.local'],
        );        await db.insert(
          'usuarios',
          {
            'email': 'admin@kiosco.com',
            'nombre': 'Admin',
            'password': _hashAdminDefault,
            'rol_id': 1,
            'activo': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        final countRes = await db.rawQuery('SELECT COUNT(*) AS total FROM productos');
        final total = Sqflite.firstIntValue(countRes) ?? 0;
        if (total == 0) {
          await seedProductosDesdeAssetCsv(db);
        }
              await _sanearProductosExistentes(db);
},
    );
  }

  Future<int> seedProductosDesdeAssetCsv(
    Database db, {
    String assetPath = 'assets/data/importacion_kiosco.csv',
  }) async {
    final raw = await rootBundle.loadString(assetPath);
    return importarDesdeCsvString(raw, targetDb: db);
  }

  Future<String> importarBaseDeDatosDesdeSelector() async {
    final result = await FilePicker.pickFiles(
      type: FileType.any,
    );

    if (result.isEmpty) {
      return 'Importación cancelada.';
    }

    final filePath = result.first.path;
    if (filePath == null || filePath.trim().isEmpty) {
      return 'No se pudo obtener la ruta del archivo seleccionado.';
    }

    final file = File(filePath);
    if (!await file.exists()) {
      return 'El archivo no existe en el almacenamiento.';
    }

    final fileName = result.first.name;
    final lowerName = fileName.toLowerCase();

    try {
      final cantidad = await importarArchivoGenerico(filePath);
      if (cantidad > 0) {
        return 'Se importaron $cantidad registros desde "$fileName".';
      }

      final appDir = await getApplicationDocumentsDirectory();
      final importDir = Directory(p.join(appDir.path, 'bases_importadas'));
      if (!await importDir.exists()) {
        await importDir.create(recursive: true);
      }
      final destino = File(
        p.join(importDir.path, '${DateTime.now().millisecondsSinceEpoch}_$fileName'),
      );
      await file.copy(destino.path);

      final extLabel = lowerName.contains('.') ? lowerName.split('.').last : 'sin extensión';
      return 'Archivo "$fileName" ($extLabel) recibido y guardado en bases_importadas.';
    } catch (e) {
      return 'No se pudo importar "$fileName" directamente ($e).';
    }
  }
  Future<int> importarArchivoGenerico(String filePath) async {
    final ext = p.extension(filePath).toLowerCase();
    if (ext == '.db' || ext == '.sqlite' || ext == '.sqlite3') {
      return importarDesdeSqliteExterno(filePath);
    }
    if (ext == '.json') {
      final content = await File(filePath).readAsString();
      return importarDesdeJsonString(content);
    }
    if (ext == '.csv' || ext == '.txt') {
      final content = await File(filePath).readAsString();
      return importarDesdeCsvString(content);
    }

    try {
      return await importarDesdeSqliteExterno(filePath);
    } catch (_) {
      final content = await File(filePath).readAsString();
      final trimmed = content.trim();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        return importarDesdeJsonString(trimmed);
      }
      return importarDesdeCsvString(trimmed);
    }
  }

  Future<int> importarDesdeSqliteExterno(String externalDbPath) async {
    final targetDb = await database;
    final sourceDb = await openDatabase(externalDbPath, readOnly: true);
    int procesados = 0;

    try {
      final tablesRes = await sourceDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      );
      final tableNames = tablesRes
          .map((row) => (row['name'] ?? '').toString())
          .where((name) => name.isNotEmpty)
          .toList();

      if (tableNames.isEmpty) return 0;

      final targetTable = tableNames.firstWhere(
        (t) => t.toLowerCase().contains('producto') || t.toLowerCase().contains('item'),
        orElse: () => tableNames.first,
      );

      final rows = await sourceDb.query(targetTable);
      final batch = targetDb.batch();

      for (final row in rows) {
        final nombre = _pickString(row, ['nombre', 'descripcion', 'producto', 'name', 'title']);
        if (nombre == null || nombre.trim().isEmpty) continue;

        final rawCodigo = _pickString(row, ['codigo_barras', 'codigo', 'barcode', 'ean', 'sku']);
        final codigoBarras = (rawCodigo == null || rawCodigo.trim().isEmpty) ? null : rawCodigo.trim();
        final categoria = _resolverCategoria(nombre, _pickString(row, ['categoria', 'rubro', 'category']));
        final precioCosto = _pickDouble(row, ['precio_costo', 'costo', 'cost_price', 'compra']) ?? 0.0;
        final precioVenta = _pickDouble(row, ['precio_venta', 'precio', 'sale_price', 'venta']) ?? 0.0;
        final stockActual = _pickInt(row, ['stock_actual', 'stock', 'cantidad', 'existencia']) ?? 0;
        final stockMinimo = _pickInt(row, ['stock_minimo', 'min_stock', 'stock_min']) ?? 3;
        final esAccesoRapido = _pickInt(row, ['es_acceso_rapido', 'acceso_rapido', 'quick_access']) ?? 0;

        batch.insert(
          'productos',
          {
            'codigo_barras': codigoBarras,
            'nombre': nombre.trim(),
            'categoria': _limpiarTexto(categoria),
            'precio_costo': precioCosto,
            'precio_venta': precioVenta,
            'stock_actual': stockActual,
            'stock_minimo': stockMinimo,
            'es_acceso_rapido': esAccesoRapido,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        procesados++;
      }

      await batch.commit(noResult: true);
    } finally {
      await sourceDb.close();
    }

    return procesados;
  }

  Future<int> importarDesdeJsonString(String jsonStr) async {
    final db = await database;
    final decoded = jsonDecode(jsonStr);

    List<dynamic> list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final found = decoded.values.firstWhere(
        (v) => v is List,
        orElse: () => <dynamic>[],
      );
      list = found is List ? found : <dynamic>[];
    } else {
      return 0;
    }

    final batch = db.batch();
    int procesados = 0;

    for (final item in list) {
      if (item is! Map) continue;
      final row = item.map((k, v) => MapEntry(k.toString().toLowerCase(), v));

      final nombre = _pickString(row, ['nombre', 'descripcion', 'producto', 'name', 'title']);
      if (nombre == null || nombre.trim().isEmpty) continue;

      final rawCodigo = _pickString(row, ['codigo_barras', 'codigo', 'barcode', 'ean', 'sku']);
      final codigoBarras = (rawCodigo == null || rawCodigo.trim().isEmpty) ? null : rawCodigo.trim();
      final categoria = _resolverCategoria(nombre, _pickString(row, ['categoria', 'rubro', 'category']));
      final precioCosto = _pickDouble(row, ['precio_costo', 'costo', 'cost_price', 'compra']) ?? 0.0;
      final precioVenta = _pickDouble(row, ['precio_venta', 'precio', 'sale_price', 'venta']) ?? 0.0;
      final stockActual = _pickInt(row, ['stock_actual', 'stock', 'cantidad', 'existencia']) ?? 0;
      final stockMinimo = _pickInt(row, ['stock_minimo', 'min_stock', 'stock_min']) ?? 3;
      final esAccesoRapido = _pickInt(row, ['es_acceso_rapido', 'acceso_rapido', 'quick_access']) ?? 0;

      batch.insert(
        'productos',
        {
          'codigo_barras': codigoBarras,
          'nombre': nombre.trim(),
          'categoria': _limpiarTexto(categoria),
          'precio_costo': precioCosto,
          'precio_venta': precioVenta,
          'stock_actual': stockActual,
          'stock_minimo': stockMinimo,
          'es_acceso_rapido': esAccesoRapido,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      procesados++;
    }

    await batch.commit(noResult: true);
    return procesados;
  }

  Future<int> importarDesdeCsvString(String rawCsv, {Database? targetDb}) async {
    final db = targetDb ?? await database;
    final lines = rawCsv
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .toList();

    if (lines.length <= 1) return 0;

    final batch = db.batch();
    int procesados = 0;

    for (int i = 1; i < lines.length; i++) {
      final cols = _parseCsvLine(lines[i]);
      if (cols.length < 2) continue;

      final rawCode = _limpiarTexto(cols[0].trim());
      final codigoBarras = rawCode.isEmpty ? null : rawCode;
      final nombre = cols[1].trim();
      if (nombre.isEmpty) continue;

      final categoria = _resolverCategoria(nombre, cols.length > 2 ? cols[2] : null);
      final precioCosto =
          cols.length > 3 ? (double.tryParse(cols[3].replaceAll(',', '.').trim()) ?? 0.0) : 0.0;
      final precioVenta =
          cols.length > 4 ? (double.tryParse(cols[4].replaceAll(',', '.').trim()) ?? 0.0) : 0.0;
      final stockActual =
          cols.length > 5 ? (int.tryParse(cols[5].trim()) ?? 0) : 0;
      final stockMinimo =
          cols.length > 6 ? (int.tryParse(cols[6].trim()) ?? 3) : 3;
      final esAccesoRapido =
          cols.length > 7 ? (int.tryParse(cols[7].trim()) ?? 0) : 0;

      batch.insert(
        'productos',
        {
          'codigo_barras': codigoBarras,
          'nombre': nombre,
          'categoria': categoria,
          'precio_costo': precioCosto,
          'precio_venta': precioVenta,
          'stock_actual': stockActual,
          'stock_minimo': stockMinimo,
          'es_acceso_rapido': esAccesoRapido,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      procesados++;
    }

    await batch.commit(noResult: true);
    return procesados;
  }

  // --- SMTP ---
  Future<Map<String, dynamic>?> obtenerConfigSmtp() async {
    final db = await database;
    final rows = await db.query('config_smtp', limit: 1);
    if (rows.isEmpty) return null;
    final mapa = Map<String, dynamic>.from(rows.first);

    String? clave = await _secure.read(key: _claveSmtpPass);
    final vieja = (mapa['app_password'] ?? '').toString();
    if ((clave == null || clave.isEmpty) && vieja.isNotEmpty) {
      // Migración: la clave que estaba en sqlite pasa al almacenamiento seguro.
      await _secure.write(key: _claveSmtpPass, value: vieja);
      await db.update(
        'config_smtp',
        {'app_password': '', 'password': ''},
        where: 'id = ?',
        whereArgs: [mapa['id']],
      );
      clave = vieja;
    }
    mapa['app_password'] = clave ?? '';
    mapa['password'] = '';
    return mapa;
  }

  Future<int> guardarConfigSmtp({
    Map<String, dynamic>? data,
    String? emailRemitente,
    String? appPassword,
    String? host,
    int? puerto,
    String? usuario,
    String? password,
    bool? ssl,
  }) async {
    final db = await database;
    final existing = await obtenerConfigSmtp();
    final payload = <String, dynamic>{
      ...?data,
      if (emailRemitente != null) 'email_remitente': emailRemitente.trim(),
      if (emailRemitente != null) 'usuario': emailRemitente.trim(),
      if (host != null) 'host': host.trim(),
      'puerto': ?puerto,
      if (usuario != null) 'usuario': usuario.trim(),
      if (ssl != null) 'ssl': ssl ? 1 : 0,
    };

    // La clave de Gmail va al almacenamiento seguro, nunca a sqlite.
    final claveNueva = (appPassword ?? data?['app_password'] ?? data?['password'] ?? password)
        ?.toString()
        .trim();
    if (claveNueva != null && claveNueva.isNotEmpty) {
      await _secure.write(key: _claveSmtpPass, value: claveNueva);
    }
    payload['app_password'] = '';
    payload['password'] = '';

    if (existing == null) {
      return db.insert('config_smtp', payload);
    }
    return db.update('config_smtp', payload, where: 'id = ?', whereArgs: [existing['id']]);
  }

  // --- ROLES Y USUARIOS ---
  Future<List<Rol>> obtenerRoles() async {
    final db = await database;
    final rows = await db.query('roles', orderBy: 'id ASC');
    return rows.map((r) => Rol.fromMap(r)).toList();
  }

  Future<Rol?> _obtenerRolPorId(int rolId) async {
    final db = await database;
    final rows = await db.query('roles', where: 'id = ?', whereArgs: [rolId], limit: 1);
    return rows.isNotEmpty ? Rol.fromMap(rows.first) : null;
  }

  Future<int> guardarRol(Rol rol) async {
    final db = await database;
    final map = rol.toMap();
    if (rol.id == null) {
      return db.insert('roles', map, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    return db.update('roles', map, where: 'id = ?', whereArgs: [rol.id]);
  }

  Future<List<Usuario>> obtenerUsuarios({bool soloActivos = false}) async {
    final db = await database;
    final roles = await obtenerRoles();
    final roleMap = {for (final r in roles) r.id: r};
    final rows = await db.query(
      'usuarios',
      where: soloActivos ? 'activo = 1' : null,
      orderBy: 'id ASC',
    );
    return rows.map((r) {
      final rolId = (r['rol_id'] as num?)?.toInt();
      return Usuario.fromMap(r, rol: roleMap[rolId]);
    }).toList();
  }

  Future<Usuario?> obtenerUsuarioPorId(int id) async {
    final db = await database;
    final rows = await db.query('usuarios', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    final map = rows.first;
    final rolId = (map['rol_id'] as num?)?.toInt() ?? 1;
    final rol = await _obtenerRolPorId(rolId);
    return Usuario.fromMap(map, rol: rol);
  }

  Future<Usuario?> obtenerUsuarioPorEmail(String email) async {
    final db = await database;
    final rows = await db.query(
      'usuarios',
      where: 'LOWER(email) = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final map = rows.first;
    final rolId = (map['rol_id'] as num?)?.toInt() ?? 1;
    final rol = await _obtenerRolPorId(rolId);
    return Usuario.fromMap(map, rol: rol);
  }

  Future<Usuario?> autenticarUsuario(String email, String password) async {
    final candidato = await obtenerUsuarioPorEmail(email.trim().toLowerCase());
    if (candidato == null || !candidato.activo) return null;
    if (!PasswordHasher.verificar(password, candidato.password)) return null;

    if (PasswordHasher.requiereMigracion(candidato.password)) {
      // Clave vieja en texto plano: ahora que es correcta, la pasamos a hash.
      await actualizarPasswordPorEmail(candidato.email, password);
      return obtenerUsuarioPorId(candidato.id!);
    }
    return candidato;
  }

  Future<Usuario> guardarUsuario(Usuario usuario) async {
    final db = await database;
    final hashed = PasswordHasher.estaHasheada(usuario.password)
        ? usuario.password
        : PasswordHasher.hash(usuario.password);
    final map = usuario.toMap()..['password'] = hashed;
    if (usuario.id == null) {
      final newId = await db.insert('usuarios', map);
      return usuario.copyWith(id: newId, password: hashed);
    }
    await db.update('usuarios', map, where: 'id = ?', whereArgs: [usuario.id]);
    return usuario.copyWith(password: hashed);
  }

  Future<int> cambiarEstadoUsuario(int id, bool activo) async {
    final db = await database;
    return db.update('usuarios', {'activo': activo ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> actualizarPasswordPorEmail(String email, String nuevaPassword) async {
    final db = await database;
    return db.update(
      'usuarios',
      {'password': PasswordHasher.hash(nuevaPassword)},
      where: 'LOWER(email) = ?',
      whereArgs: [email.trim().toLowerCase()],
    );
  }

  // --- TURNOS Y CAJA ---
  Future<TurnoCaja?> obtenerTurnoAbierto() async {
    final db = await database;
    final rows = await db.query(
      'turnos_caja',
      where: "estado = 'ABIERTO'",
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isNotEmpty ? TurnoCaja.fromMap(rows.first) : null;
  }

  Future<TurnoCaja> abrirTurno(
    double montoInicial, {
    int? usuarioId,
    String? usuarioNombre,
    String? observacionApertura,
  }) async {
    final db = await database;
    final data = {
      'usuario_id': usuarioId,
      'usuario_nombre': usuarioNombre,
      'fecha_apertura': DateTime.now().toIso8601String(),
      'monto_inicial': montoInicial,
      'total_efectivo_sistema': 0.0,
      'total_transferencia_sistema': 0.0,
      'total_ingresos': 0.0,
      'total_retiros': 0.0,
      'observacion_apertura': observacionApertura,
      'estado': 'ABIERTO',
    };
    final id = await db.insert('turnos_caja', data);
    final rows = await db.query('turnos_caja', where: 'id = ?', whereArgs: [id], limit: 1);
    return TurnoCaja.fromMap(rows.first);
  }

  Future<void> cerrarTurno(
    int turnoId,
    double efectivoRealContado, {
    String? observacionCierre,
  }) async {
    final db = await database;
    await db.update(
      'turnos_caja',
      {
        'fecha_cierre': DateTime.now().toIso8601String(),
        'efectivo_real_contado': efectivoRealContado,
        'observacion_cierre': observacionCierre,
        'estado': 'CERRADO',
      },
      where: 'id = ?',
      whereArgs: [turnoId],
    );
  }

  Future<List<TurnoCaja>> obtenerHistorialTurnos({DateTime? desde, DateTime? hasta}) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <dynamic>[];

    if (desde != null) {
      whereParts.add('fecha_apertura >= ?');
      args.add(desde.toIso8601String());
    }
    if (hasta != null) {
      whereParts.add('fecha_apertura <= ?');
      args.add(hasta.toIso8601String());
    }

    final rows = await db.query(
      'turnos_caja',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'id DESC',
    );
    return rows.map((r) => TurnoCaja.fromMap(r)).toList();
  }

  Future<List<MovimientoCaja>> obtenerMovimientosTurno(int turnoId) async {
    final db = await database;
    final rows = await db.query(
      'movimientos_caja',
      where: 'turno_id = ?',
      whereArgs: [turnoId],
      orderBy: 'id DESC',
    );
    return rows.map((r) => MovimientoCaja.fromMap(r)).toList();
  }

  Future<void> registrarMovimientoCaja({
    required int turnoId,
    required String tipo,
    required double monto,
    required String motivo,
  }) async {
    final db = await database;
    final upperTipo = tipo.trim().toUpperCase();
    await db.transaction((txn) async {
      await txn.insert('movimientos_caja', {
        'turno_id': turnoId,
        'tipo': upperTipo,
        'monto': monto,
        'motivo': motivo.trim(),
        'fecha_hora': DateTime.now().toIso8601String(),
      });

      if (upperTipo == 'INGRESO') {
        await txn.rawUpdate(
          'UPDATE turnos_caja SET total_ingresos = total_ingresos + ? WHERE id = ?',
          [monto, turnoId],
        );
      } else if (upperTipo == 'RETIRO') {
        await txn.rawUpdate(
          'UPDATE turnos_caja SET total_retiros = total_retiros + ? WHERE id = ?',
          [monto, turnoId],
        );
      }
    });
  }

// --- PRODUCTOS Y CATEGORÍAS ---
  Future<List<String>> obtenerCategorias() async {
    final db = await database;
    final rows = await db.rawQuery(
      "SELECT DISTINCT categoria FROM productos WHERE categoria IS NOT NULL AND TRIM(categoria) != '' ORDER BY categoria ASC",
    );
    return rows.map((r) => r['categoria'].toString()).toList();
  }

  Future<void> desactivarProducto(int id) async {
    final db = await database;
    await db.update(
      'productos',
      {'activo': 0, 'es_acceso_rapido': 0, 'desactivado_por_stock': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Desactiva el producto si quedó sin stock. Lo reactiva si volvió a tener
  /// stock y había sido desactivado por esa razón (no por decisión manual).
  Future<void> _sincronizarEstadoStock(DatabaseExecutor txn, int productoId) async {
    final rows = await txn.query(
      'productos',
      columns: ['stock_actual', 'activo', 'desactivado_por_stock'],
      where: 'id = ?',
      whereArgs: [productoId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final stock = (rows.first['stock_actual'] as num?)?.toInt() ?? 0;
    final activo = ((rows.first['activo'] as num?)?.toInt() ?? 1) == 1;
    final porStock = ((rows.first['desactivado_por_stock'] as num?)?.toInt() ?? 0) == 1;

    if (stock <= 0 && activo) {
      await txn.update(
        'productos',
        {'activo': 0, 'desactivado_por_stock': 1},
        where: 'id = ?',
        whereArgs: [productoId],
      );
    } else if (stock > 0 && !activo && porStock) {
      await txn.update(
        'productos',
        {'activo': 1, 'desactivado_por_stock': 0},
        where: 'id = ?',
        whereArgs: [productoId],
      );
    }
  }

  /// Reactiva un producto. Devuelve false si no tiene stock.
  Future<bool> reactivarProducto(int id) async {
    final db = await database;
    final rows = await db.query(
      'productos',
      columns: ['stock_actual'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final stock = (rows.first['stock_actual'] as num?)?.toInt() ?? 0;
    if (stock <= 0) return false;
    await db.update(
      'productos',
      {'activo': 1, 'desactivado_por_stock': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    return true;
  }

  Future<List<Producto>> obtenerAccesosRapidos() async {
    final db = await database;
    final rows = await db.query('productos', where: 'COALESCE(activo, 1) = 1 AND es_acceso_rapido = 1', orderBy: 'nombre ASC');
    return rows.map((r) => Producto.fromMap(r)).toList();
  }

  Future<Producto?> buscarPorCodigo(String codigo) async {
    final db = await database;
    final rows = await db.query(
      'productos',
      where: 'codigo_barras = ?',
      whereArgs: [codigo.trim()],
      limit: 1,
    );
    return rows.isNotEmpty ? Producto.fromMap(rows.first) : null;
  }

  Future<List<Producto>> buscarProductos({
    String? query,
    String? categoria,
    bool soloStockBajo = false,
  }) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <dynamic>[];

    if (query != null && query.trim().isNotEmpty) {
      whereParts.add('(LOWER(nombre) LIKE ? OR codigo_barras LIKE ?)');
      final q = '%${query.trim().toLowerCase()}%';
      args.addAll([q, '%${query.trim()}%']);
    }

    if (categoria != null && categoria.trim().isNotEmpty && categoria != 'Todas') {
      whereParts.add('categoria = ?');
      args.add(categoria.trim());
    }

    if (soloStockBajo) {
      whereParts.add('stock_actual <= stock_minimo');
    }

    final rows = await db.query(
      'productos',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'nombre ASC',
    );
    return rows.map((r) => Producto.fromMap(r)).toList();
  }

  Future<Producto> guardarProducto(Producto original) async {
    final db = await database;
    // Nombre con mayúscula por palabra antes de guardar.
    final producto = original.copyWith(
      nombre: Producto.normalizarNombre(original.nombre),
    );
    // "activo" y "desactivado_por_stock" no vienen del formulario:
    // solo cambian con desactivar/reactivar y con el stock.
    final map = producto.toMap()
      ..remove('activo')
      ..remove('desactivado_por_stock');
    if (producto.id == null) {
      final newId = await db.insert('productos', map, conflictAlgorithm: ConflictAlgorithm.replace);
      await _sincronizarEstadoStock(db, newId);
      return producto.copyWith(id: newId);
    }
    await db.update('productos', map, where: 'id = ?', whereArgs: [producto.id]);
    await _sincronizarEstadoStock(db, producto.id!);
    return producto;
  }
  double _redondearMultiplo(double valor, double multiplo) {
    if (multiplo <= 0) return double.parse(valor.toStringAsFixed(2));
    return (valor / multiplo).ceil() * multiplo;
  }

  Future<int> aumentoMasivo({
    required double porcentaje,
    String? categoria,
    double multiploRedondeo = 0,
  }) async {
    final db = await database;
    final factor = 1.0 + (porcentaje / 100.0);
    final rows = await db.query(
      'productos',
      where: (categoria != null && categoria.trim().isNotEmpty && categoria != 'Todas')
          ? 'categoria = ?'
          : null,
      whereArgs: (categoria != null && categoria.trim().isNotEmpty && categoria != 'Todas')
          ? [categoria.trim()]
          : null,
    );

    final batch = db.batch();
    for (final row in rows) {
      final id = (row['id'] as num?)?.toInt();
      if (id == null) continue;
      final costoActual = ((row['precio_costo'] as num?)?.toDouble() ?? 0.0) * factor;
      final ventaActual = ((row['precio_venta'] as num?)?.toDouble() ?? 0.0) * factor;
      final nuevoCosto = multiploRedondeo > 0
          ? _redondearMultiplo(costoActual, multiploRedondeo)
          : double.parse(costoActual.toStringAsFixed(2));
      final nuevaVenta = multiploRedondeo > 0
          ? _redondearMultiplo(ventaActual, multiploRedondeo)
          : double.parse(ventaActual.toStringAsFixed(2));

      batch.update(
        'productos',
        {'precio_costo': nuevoCosto, 'precio_venta': nuevaVenta},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
    return rows.length;
  }

  // --- VENTAS ---
  Future<int> registrarVenta({
    required int turnoId,
    required List<ItemCarrito> items,
    required String metodoPago,
    required double montoEfectivo,
    required double montoTransferencia,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final total = items.fold<double>(0, (sum, i) => sum + i.subtotal);
      final ventaId = await txn.insert('ventas', {
        'turno_id': turnoId,
        'fecha_hora': DateTime.now().toIso8601String(),
        'total': total,
        'metodo_pago': metodoPago,
        'monto_efectivo': montoEfectivo,
        'monto_transferencia': montoTransferencia,
        'anulada': 0,
      });

      for (final item in items) {
        await txn.insert('detalle_ventas', {
          'venta_id': ventaId,
          'producto_id': item.producto.id,
          'nombre_producto': item.producto.nombre,
          'cantidad': item.cantidad,
          'precio_unitario': item.precioUnitario,
          'subtotal': item.subtotal,
        });

        if (item.producto.id != null) {
          await txn.rawUpdate(
            'UPDATE productos SET stock_actual = stock_actual - ? WHERE id = ?',
            [item.cantidad, item.producto.id],
          );
          await _sincronizarEstadoStock(txn, item.producto.id!);
        }
      }

      await txn.rawUpdate(
        'UPDATE turnos_caja SET total_efectivo_sistema = total_efectivo_sistema + ?, total_transferencia_sistema = total_transferencia_sistema + ? WHERE id = ?',
        [montoEfectivo, montoTransferencia, turnoId],
      );

      return ventaId;
    });
  }

  Future<List<Venta>> obtenerVentasTurno(int turnoId) async {
    final db = await database;
    final rows = await db.query('ventas', where: 'turno_id = ?', whereArgs: [turnoId], orderBy: 'id DESC');
    return rows.map((r) => Venta.fromMap(r)).toList();
  }

  Future<List<Venta>> obtenerVentasPorRango([
    DateTime? desdePos,
    DateTime? hastaPos,
    DateTime? desde,
    DateTime? hasta,
  ]) async {
    final db = await database;
    final d = desde ?? desdePos;
    final h = hasta ?? hastaPos;
    final whereParts = <String>[];
    final args = <dynamic>[];

    if (d != null) {
      whereParts.add('fecha_hora >= ?');
      args.add(d.toIso8601String());
    }
    if (h != null) {
      whereParts.add('fecha_hora <= ?');
      args.add(h.toIso8601String());
    }

    final rows = await db.query(
      'ventas',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'fecha_hora DESC',
    );
    return rows.map((r) => Venta.fromMap(r)).toList();
  }

  Future<List<DetalleVenta>> obtenerDetalleVenta(int ventaId) async {
    final db = await database;
    final rows = await db.query('detalle_ventas', where: 'venta_id = ?', whereArgs: [ventaId], orderBy: 'id ASC');
    return rows.map((r) => DetalleVenta.fromMap(r)).toList();
  }

  Future<void> anularVenta(int ventaId) async {
    final db = await database;
    await db.transaction((txn) async {
      final ventas = await txn.query('ventas', where: 'id = ?', whereArgs: [ventaId], limit: 1);
      if (ventas.isEmpty) return;
      final venta = Venta.fromMap(ventas.first);
      if (venta.anulada) return;

      final detalles = await txn.query('detalle_ventas', where: 'venta_id = ?', whereArgs: [ventaId]);
      for (final det in detalles) {
        final prodId = (det['producto_id'] as num?)?.toInt();
        final cant = (det['cantidad'] as num?)?.toInt() ?? 0;
        if (prodId != null && cant > 0) {
          await txn.rawUpdate(
            'UPDATE productos SET stock_actual = stock_actual + ? WHERE id = ?',
            [cant, prodId],
          );
          await _sincronizarEstadoStock(txn, prodId);
        }
      }

      await txn.update('ventas', {'anulada': 1}, where: 'id = ?', whereArgs: [ventaId]);
      await txn.rawUpdate(
        'UPDATE turnos_caja SET total_efectivo_sistema = CASE WHEN total_efectivo_sistema - ? < 0 THEN 0 ELSE total_efectivo_sistema - ? END, total_transferencia_sistema = CASE WHEN total_transferencia_sistema - ? < 0 THEN 0 ELSE total_transferencia_sistema - ? END WHERE id = ?',
        [venta.montoEfectivo, venta.montoEfectivo, venta.montoTransferencia, venta.montoTransferencia, venta.turnoId],
      );
    });
  }

  String? _pickString(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      if (map.containsKey(k) && map[k] != null) {
        final s = map[k].toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
      }
    }
    return null;
  }

  double? _pickDouble(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      if (map.containsKey(k) && map[k] != null) {
        if (map[k] is num) return (map[k] as num).toDouble();
        final parsed = double.tryParse(map[k].toString().replaceAll(',', '.').trim());
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  int? _pickInt(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      if (map.containsKey(k) && map[k] != null) {
        if (map[k] is int) return map[k] as int;
        if (map[k] is num) return (map[k] as num).toInt();
        final parsed = int.tryParse(map[k].toString().trim());
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  List<String> _parseCsvLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    result.add(buffer.toString());
    return result;
  }
  
  String _limpiarTexto(String input) {
    var text = input.trim();
    if (text.isEmpty) return text;

    const cp1252Extra = <int, int>{
      0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x0192, 0x84: 0x201E, 0x85: 0x2026,
      0x86: 0x2020, 0x87: 0x2021, 0x88: 0x02C6, 0x89: 0x2030, 0x8A: 0x0160,
      0x8B: 0x2039, 0x8C: 0x0152, 0x8E: 0x017D, 0x91: 0x2018, 0x92: 0x2019,
      0x93: 0x201C, 0x94: 0x201D, 0x95: 0x2022, 0x96: 0x2013, 0x97: 0x2014,
      0x98: 0x02DC, 0x99: 0x2122, 0x9A: 0x0161, 0x9B: 0x203A, 0x9C: 0x0153,
      0x9E: 0x017E, 0x9F: 0x0178,
    };

    for (int pass = 0; pass < 4; pass++) {
      final before = text;
      final bytes = <int>[];
      var convertible = true;
      for (final codeUnit in text.codeUnits) {
        if (codeUnit <= 0xFF) {
          bytes.add(codeUnit);
        } else {
          int? b;
          cp1252Extra.forEach((byteVal, uniVal) {
            if (uniVal == codeUnit) b = byteVal;
          });
          if (b != null) {
            bytes.add(b!);
          } else {
            convertible = false;
            break;
          }
        }
      }
      if (convertible && bytes.isNotEmpty) {
        try {
          final decoded = utf8.decode(bytes, allowMalformed: false);
          if (decoded != text && !decoded.contains('\uFFFD')) {
            text = decoded;
          }
        } catch (_) {}
      }
      if (text == before) break;
    }

    return text.replaceAll('\u00C2', '');
  }
  String _normalizarBusqueda(String s) {
    return s
        .toUpperCase()
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E')
        .replaceAll('Í', 'I')
        .replaceAll('Ó', 'O')
        .replaceAll('Ú', 'U')
        .replaceAll('Ü', 'U')
        .replaceAll('Ñ', 'N');
  }

  String _resolverCategoria(String nombreProducto, String? categoriaOrigen) {
    final n = _normalizarBusqueda(_limpiarTexto(nombreProducto));
    final origen = _normalizarBusqueda(_limpiarTexto(categoriaOrigen ?? '')).trim();

    // 1. Alcohólicas
    if (RegExp(r'\b(FERNET|CERVEZA|BIRRA|VINO|TINTO|MALBEC|CABERNET|CAB SAUV|CHARDON|SYRAH|MERLOT|TEMPRANILLO|BONARDA|TORRONTES|MOSCATO|WHISKY|VODKA|GIN|RON|APERITIVO|GANCIA|CINZANO|CAMPARI|ESPUMANTE|SIDRA|FRIZZE|BRANCA|BRAHMA|BUDW|QUILMES|STELLA|CORONA|ANDES|IMPERIAL|SCHNEIDER|DILEMA|FINCA MAGNOLIA)\b').hasMatch(n)) {
      return 'Alcohólicas';
    }

    // 2. Bebidas
    if (RegExp(r'\b(GASEOSA|COCA|COLA|PEPSI|SPRITE|FANTA|7UP|MIRINDA|PASO DE LOS TOROS|CRUSH|AGUA|SODA|JUGO|AQUARIUS|CEPITA|BAGGIO|ADES|ENERGIZANTE|SPEED|MONSTER|RED BULL|ISOTONICA|GATORADE|POWERADE|TERMA|CHOCOLATADA|CINDOR|CLIGHT|TANG)\b').hasMatch(n)) {
      return 'Bebidas';
    }

    // 3. Lácteos y Refrigerados
    if (RegExp(r'\b(LECHE|QUESO|YOGUR|YOGURT|MANTECA|RICOTA|MASCARPONE|DULCE DE LECHE|FINLANDIA|SERENISIMA|ILOLAY|CASANCREM|MENDICRIM|DANONINO|COSALTA|SER|FIAMBRE|JAMON|SALAME)\b').hasMatch(n) ||
        RegExp(r'\bCREMA\s+(DE\s+LECHE|CHANTILLY)\b').hasMatch(n)) {
      return 'Lácteos y Refrigerados';
    }

    // 4. Panadería y Galletas
    if (RegExp(r'\b(GALLETITA|GALLETITAS|GALLETA|GALLETAS|GALL|BIZCOCHO|BIZCOCHOS|BIZCOCHUELO|PAN|LACTAL|TOSTADA|TOSTADAS|GRISIN|GRISINES|FACTURA|FACTURAS|MEDIALUNA|MEDIALUNAS|VAINILLA|VAINILLAS|DUQUESA|MEDIA TARDE|MERENGADAS|SONRISAS|TRAVIATA|GRANIX)\b').hasMatch(n)) {
      return 'Panadería y Galletas';
    }

    // 5. Golosinas y Snacks
    if (RegExp(r'\b(CARAMELO|CARAMELOS|CHICLE|CHICLES|CHUPETIN|GOMITA|GOMITAS|TURRON|TURRONES|OBLEA|ALFAJOR|ALFAJORES|CHOCOLATE|CHOCO|AGUILA|BOMBON|BONOBON|BAZOOKA|HALLS|BELDENT|BUBBALOO|PALITO DE LA SELVA|PICO DULCE|TOFFI|SUGUS|FLYNN|ROCKLETS|MILKA|COFLER|BON O BON|MOGUL|ARITOS|BOCADITO|BOCADITOS|PAPA FRITA|PAPAS|MANI|PALITOS|CHIZITOS|DORITOS|LAYS|SNACK|SNACKS|MAIZ INFLADO|TUTUCA|POSTRE|GELATINA|FLAN|HELADO)\b').hasMatch(n)) {
      return 'Golosinas y Snacks';
    }

    // 6. Desayuno y Merienda
    if (RegExp(r'\b(YERBA|MATE|CAFE|CAFÉ|TE|SAQUITO|SAQUITOS|CACAO|NESQUIK|TODDY|CEREAL|CEREALES|COPOS|GRANOLA|FRUTIGRAN|MERMELADA|MERM|MIEL|DOLCA|EDULCORANTE|EDULC|AVENA)\b').hasMatch(n)) {
      return 'Desayuno y Merienda';
    }

    // 7. Limpieza y Cuidado
    if (RegExp(r'\b(SHAMPOO|SHAM|ACONDICIONADOR|ACOND|DESODORANTE|DESOD|ANTITRANSPIRANTE|PASTA DENTAL|DENTIFRICO|CEPILLO|PERFUME|COLONIA|TALCO|PROTECTOR SOLAR|ALGODON|HISOPO|TOALLITA|TOALLITAS|PROTECTOR DIARIO|PAÑAL|PANAL|DOVE|SEDAL|REXONA|PLUSBELLE|SUAVE|DETERGENTE|DETERG|DETER|LAVANDINA|LAVAND|CLORO|LIMPIADOR|LIMP|DESENGRASANTE|ESPONJA|VIRULANA|TRAPO|REJILLA|PAPEL HIGIENICO|ROLLO|SERVILLETA|PANUELO|PAÑUELO|BOLSA|BOLSAS|CONSORCIO|RESIDUO|SUAVIZANTE|QUITAMANCHA|AERO|BAYGON|RAID|ESPIRAL|ESPIR|BLEM|GLADE|LYSOFORM|CIF|ALA|ALCOHOL|CERAMICOL|ECHO|MUSCULO|VELA|VELAS|GIG|LAVAV)\b').hasMatch(n)) {
      return 'Limpieza y Cuidado';
    }
    if (RegExp(r'\bMAROLIO\b').hasMatch(n) && !n.contains('ACEITE')) {
      return 'Limpieza y Cuidado';
    }
    if (RegExp(r'\b(JABON|JABÓN|JAB)\b').hasMatch(n) &&
        !RegExp(r'\b(PVO|POLVO|MATIC|ROPA|ECOLAV|COCO|LIQUIDO|LIQ)\b').hasMatch(n)) {
      return 'Limpieza y Cuidado';
    }

    if (origen == 'GOLOSINAS' || origen == 'SNACKS' || origen == 'GOLOSINAS Y SNACKS') {
      return 'Golosinas y Snacks';
    }
    if (origen == 'PERFUMERIA' ||
        origen == 'PERFUMERIA Y CUIDADO' ||
        origen == 'LIMPIEZA' ||
        origen == 'LIMPIEZA Y HOGAR' ||
        origen == 'LIMPIEZA Y CUIDADO') {
      return 'Limpieza y Cuidado';
    }
    if (origen == 'LACTEOS' || origen == 'LACTEOS Y REFRIGERADOS') {
      return 'Lácteos y Refrigerados';
    }
    if (origen == 'PANADERIA' || origen == 'PANADERIA Y GALLETAS' || origen == 'SNACKS Y PANADERIA') {
      return 'Panadería y Galletas';
    }
    if (origen.isNotEmpty &&
        origen != 'GENERAL' &&
        origen != 'ALMACEN' &&
        origen != 'DESPENSA' &&
        origen != 'VARIOS') {
      return _limpiarTexto(categoriaOrigen!);
    }

    return 'General';
  }

  Future<void> _sanearProductosExistentes(Database db) async {
    final rows = await db.query('productos', columns: ['id', 'nombre', 'categoria']);
    if (rows.isEmpty) return;

    final batch = db.batch();
    for (final row in rows) {
      final id = row['id'];
      final nombreLimpio = _limpiarTexto((row['nombre'] ?? '').toString());
      // Solo se recalcula la categoría de los productos en "General".
      // Así no se pisan las categorías elegidas a mano en cada arranque.
      final catActual = (row['categoria'] ?? '').toString().trim();
      final catLimpia = (catActual.isEmpty || catActual == 'General')
          ? _resolverCategoria(nombreLimpio, catActual)
          : _limpiarTexto(catActual);
      batch.update(
        'productos',
        {
          'nombre': nombreLimpio,
          'categoria': catLimpia,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }
}
