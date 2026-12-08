import '../widgets/menu_hamburguesa_drawer.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/form_validation.dart';
import '../core/formatters.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';
import '../widgets/paginador_bar.dart';

class CatalogoScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onOpenMenu;
  const CatalogoScreen({
    super.key,
    required this.isActive,
    required this.onOpenMenu,
  });

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  static const int _porPagina = 20;

  final _db = DbService.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  List<Producto> _productos = [];
  List<String> _categorias = [];
  String _categoriaFiltro = '';
  bool _soloStockBajo = false;
  bool _cargando = true;
  int _paginaActual = 0;

  @override
  void initState() {
    super.initState();
    _cargarCatalogo();
  }

  @override
  void didUpdateWidget(covariant CatalogoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _cargarCatalogo(reiniciarPagina: false);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int? _parseEnteroMiles(String raw) {
    final limpio = raw.replaceAll('.', '').replaceAll(' ', '').trim();
    if (limpio.isEmpty) return null;
    return int.tryParse(limpio);
  }

  String _formatearInputMiles(String raw, {bool permitirDecimales = false}) {
    final s = raw.replaceAll(' ', '').trim();
    if (s.isEmpty) return '';
    if (!permitirDecimales) {
      final limpio = s.replaceAll('.', '');
      final n = int.tryParse(limpio);
      if (n == null) return raw;
      return _formatearMiles(n);
    }
    String parteEntera = s;
    String? sepDecimal;
    String parteDecimal = '';
    final comaIdx = s.lastIndexOf(',');
    if (comaIdx != -1) {
      sepDecimal = ',';
      parteEntera = s.substring(0, comaIdx);
      parteDecimal = s.substring(comaIdx + 1).replaceAll(RegExp(r'[^0-9]'), '');
    } else {
      final partesPunto = s.split('.');
      if (partesPunto.length == 2 && partesPunto.last.length <= 2 && partesPunto.last.isNotEmpty) {
        sepDecimal = ',';
        parteEntera = partesPunto.first;
        parteDecimal = partesPunto.last.replaceAll(RegExp(r'[^0-9]'), '');
      }
    }
    final limpioEntero = parteEntera.replaceAll('.', '').replaceAll(RegExp(r'[^0-9]'), '');
    if (limpioEntero.isEmpty) return raw;
    final nEntero = int.tryParse(limpioEntero);
    final enteroFormateado = nEntero != null ? _formatearMiles(nEntero) : limpioEntero;
    if (sepDecimal != null) {
      return '$enteroFormateado,$parteDecimal';
    }
    return enteroFormateado;
  }

  String _formatearMiles(num valor, {int decimales = 0}) {
    final negativo = valor < 0;
    final absVal = valor.abs();
    final fijo = decimales > 0
        ? absVal.toStringAsFixed(decimales)
        : absVal.round().toString();
    final partes = fijo.split('.');
    final entero = partes[0];
    final buf = StringBuffer();
    for (int i = 0; i < entero.length; i++) {
      if (i > 0 && (entero.length - i) % 3 == 0) {
        buf.write('.');
      }
      buf.write(entero[i]);
    }
    var res = buf.toString();
    if (decimales > 0 && partes.length > 1) {
      res = '$res,${partes[1]}';
    }
    return negativo ? '-$res' : res;
  }

  double? _parseDecimal(String texto) {
    var limpio = texto.trim().replaceAll(' ', '');
    if (limpio.isEmpty) return null;
    if (limpio.contains(',') && limpio.contains('.')) {
      limpio = limpio.replaceAll('.', '').replaceAll(',', '.');
    } else if (limpio.contains(',')) {
      limpio = limpio.replaceAll(',', '.');
    } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(limpio)) {
      limpio = limpio.replaceAll('.', '');
    }
    return double.tryParse(limpio);
  }

  Future<void> _cargarCatalogo({bool reiniciarPagina = true}) async {
    final cats = await _db.obtenerCategorias();
    if (!mounted) return;

    final categoriaEfectiva = cats.contains('General')
        ? (_categoriaFiltro.isEmpty || !cats.contains(_categoriaFiltro)
            ? 'General'
            : _categoriaFiltro)
        : (cats.isNotEmpty
            ? (cats.contains(_categoriaFiltro) ? _categoriaFiltro : cats.first)
            : 'General');

    final lista = await _db.buscarProductos(
      query: _searchCtrl.text,
      categoria: categoriaEfectiva,
      soloStockBajo: _soloStockBajo,
    );
    if (!mounted) return;

    final ordenadas = List<String>.from(cats)
      ..sort((a, b) {
        if (a == 'General') return -1;
        if (b == 'General') return 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

    setState(() {
      _categorias = ordenadas;
      _categoriaFiltro = categoriaEfectiva;
      _productos = lista;
      if (reiniciarPagina) {
        _paginaActual = 0;
      } else {
        final maxPag =
            lista.isEmpty ? 0 : ((lista.length - 1) / _porPagina).floor();
        if (_paginaActual > maxPag) _paginaActual = maxPag;
      }
      _cargando = false;
    });
  }

  Future<String?> _escanearCodigoUnico() async {
    String? detectado;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Escanear código'),
        content: SizedBox(
          width: 280,
          height: 220,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: MobileScanner(
              controller: MobileScannerController(
                cameraResolution: const Size(640, 480),
                formats: const [
                  BarcodeFormat.ean13,
                  BarcodeFormat.ean8,
                  BarcodeFormat.upcA,
                  BarcodeFormat.upcE,
                  BarcodeFormat.code128,
                ],
              ),
              onDetect: (capture) {
                if (detectado != null) return;
                for (final b in capture.barcodes) {
                  final raw = b.rawValue?.trim();
                  if (raw != null && raw.isNotEmpty) {
                    detectado = raw;
                    Navigator.pop(ctx);
                    break;
                  }
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    return detectado;
  }

  Future<Producto?> _buscarDuplicadoCodigo(
    String codigo, {
    int? excluirId,
  }) async {
    final limpio = codigo.trim().toLowerCase();
    if (limpio.isEmpty) return null;
    final encontrados = await _db.buscarProductos(query: codigo.trim());
    for (final p in encontrados) {
      if (excluirId != null && p.id == excluirId) continue;
      if ((p.codigoBarras ?? '').trim().toLowerCase() == limpio) {
        return p;
      }
    }
    return null;
  }

  bool _estaEnCarrito(PosProvider pos, Producto producto) {
    return pos.carrito.any((item) =>
        (producto.id != null && item.producto.id == producto.id) ||
        item.producto.nombre.trim().toLowerCase() ==
            producto.nombre.trim().toLowerCase());
  }

  void _mostrarBloqueoCarrito(String accion) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'No podés  un producto que está en el carrito. Quitálo primero.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmarDesactivarProducto(Producto p) async {
    final pos = context.read<PosProvider>();
    if (!pos.puedeDesactivarProductos) return;
    if (_estaEnCarrito(pos, p)) {
      _mostrarBloqueoCarrito('desactivar');
      return;
    }
    if (p.id == null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desactivar producto'),
        content: Text(
          '¿Querés desactivar ""? No aparecerá para vender ni en el catálogo activo, pero se conserva el historial.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    if (_estaEnCarrito(pos, p)) {
      _mostrarBloqueoCarrito('desactivar');
      return;
    }
    await _db.desactivarProducto(p.id!);
    await pos.refrescarAccesosRapidos();
    await _cargarCatalogo(reiniciarPagina: false);
  }

  Future<void> _abrirFormularioProducto([Producto? existente]) async {
    final codigoCtrl =
        TextEditingController(text: existente?.codigoBarras ?? '');
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final catCtrl =
        TextEditingController(text: existente?.categoria ?? 'General');
    final costoCtrl = TextEditingController(
        text: existente != null && existente.precioCosto > 0
            ? _formatearMiles(existente.precioCosto, decimales: 2)
            : '');
    final ventaCtrl = TextEditingController(
        text: existente != null
            ? _formatearMiles(existente.precioVenta, decimales: 2)
            : '');
    final stockCtrl = TextEditingController(
        text: _formatearMiles(existente?.stockActual ?? 10));
    final minCtrl = TextEditingController(
        text: _formatearMiles(existente?.stockMinimo ?? 3));
    bool esRapido = existente?.esAccesoRapido ?? false;
    bool ventaEditadaManual = existente != null;
    Producto? codigoDuplicado;
    int codigoCheckSeq = 0;

    final todasCategorias = <String>{
      ..._categorias.where((c) => c.trim().isNotEmpty && c.trim() != 'Todas'),
      if ((existente?.categoria ?? '').trim().isNotEmpty) existente!.categoria.trim(),
      'Bebidas',
      'Alcohólicas',
      'Lácteos y Refrigerados',
      'Panadería y Pastelería',
      'Golosinas y Snacks',
      'Despensa Seca',
      'Desayuno y Merienda',
      'Congelados',
      'Limpieza',
      'Higiene y Cuidado Personal',
      'Kiosco y Tabaco',
      'Mascotas',
      'General',
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final pos = context.read<PosProvider>();

    Future<Producto?> consultarDuplicado(String rawCodigo) async {
      final seq = ++codigoCheckSeq;
      final limpio = rawCodigo.trim();
      if (limpio.isEmpty) return null;
      final dup = await _buscarDuplicadoCodigo(limpio, excluirId: existente?.id);
      if (seq != codigoCheckSeq) return codigoDuplicado;
      return dup;
    }

    if ((existente?.codigoBarras ?? '').trim().isNotEmpty) {
      codigoDuplicado = await consultarDuplicado(existente!.codigoBarras!);
      if (!mounted) return;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final nombreVal = FormRules.validateRequiredText(
            value: nombreCtrl.text,
            emptyMessage: 'El nombre del producto es obligatorio',
            validMessage: 'Nombre válido',
          );

          final ventaParsed = _parseDecimal(ventaCtrl.text);
          final ventaRawNorm = ventaCtrl.text.trim().isEmpty
              ? ''
              : ((ventaParsed != null && ventaParsed > 0)
                  ? ventaParsed.toStringAsFixed(ventaParsed.truncateToDouble() == ventaParsed ? 0 : 2)
                  : '0');
          final ventaVal = FormRules.validatePositivePrice(
            rawValue: ventaRawNorm,
            forceInvalidInitially:
                existente == null && ventaCtrl.text.trim().isEmpty,
            invalidMessage: 'Ingresá un precio de venta mayor a 0',
            validMessage: 'Precio válido',
          );

          final costoParsed = _parseDecimal(costoCtrl.text);
          final costoRawNorm = costoCtrl.text.trim().isEmpty
              ? ''
              : ((costoParsed != null && costoParsed > 0)
                  ? costoParsed.toStringAsFixed(costoParsed.truncateToDouble() == costoParsed ? 0 : 2)
                  : '0');
          final costoVal = costoCtrl.text.trim().isEmpty
              ? const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Opcional (se tomará \$0)',
                )
              : FormRules.validatePositivePrice(
                  rawValue: costoRawNorm,
                  invalidMessage: 'Ingresá un costo válido mayor a 0',
                  validMessage: 'Costo válido',
                );

          final stockParsed = _parseEnteroMiles(stockCtrl.text);
          final stockRawNorm = stockCtrl.text.trim().isEmpty
              ? ''
              : ((stockParsed != null && stockParsed >= 0)
                  ? stockParsed.toString()
                  : '-1');
          final stockVal = FormRules.validateNonNegativeInt(
            rawValue: stockRawNorm,
            invalidMessage: 'Ingresá un stock entero válido (0 o mayor)',
            validMessage: 'Stock válido',
          );

          final minParsed = _parseEnteroMiles(minCtrl.text);
          final minRawNorm = minCtrl.text.trim().isEmpty
              ? ''
              : ((minParsed != null && minParsed >= 0)
                  ? minParsed.toString()
                  : '-1');
          final minVal = FormRules.validateNonNegativeInt(
            rawValue: minRawNorm,
            invalidMessage: 'Ingresá un mínimo entero válido (0 o mayor)',
            validMessage: 'Mínimo válido',
          );

          final codigoLimpio = codigoCtrl.text.trim();
          final codigoValido = codigoDuplicado == null;

          final catEfectiva =
              catCtrl.text.trim().isEmpty ? 'General' : catCtrl.text.trim();
          final costoEfectivo = _parseDecimal(costoCtrl.text) ?? 0;
          final stockEfectivo = _parseEnteroMiles(stockCtrl.text) ?? 0;
          final minEfectivo = _parseEnteroMiles(minCtrl.text) ?? 3;

          final hayCambios = existente == null
              ? true
              : (codigoLimpio != (existente.codigoBarras ?? '').trim() ||
                  nombreCtrl.text.trim() != existente.nombre.trim() ||
                  catEfectiva != existente.categoria.trim() ||
                  costoEfectivo != existente.precioCosto ||
                  (ventaParsed ?? -1) != existente.precioVenta ||
                  stockEfectivo != existente.stockActual ||
                  minEfectivo != existente.stockMinimo ||
                  esRapido != existente.esAccesoRapido);

          final puedeGuardar = nombreVal.isValid &&
              ventaVal.isValid &&
              costoVal.isValid &&
              stockVal.isValid &&
              minVal.isValid &&
              codigoValido &&
              hayCambios;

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
                    existente == null ? 'Nuevo Producto' : 'Editar Producto',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codigoCtrl,
                          onChanged: (v) async {
                            setModalState(() {});
                            final dup = await consultarDuplicado(v);
                            if (ctx.mounted) {
                              setModalState(() => codigoDuplicado = dup);
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Código de barras (opcional)',
                            helperText: codigoDuplicado != null
                                ? 'Ya lo usa: ${codigoDuplicado!.nombre}'
                                : (codigoLimpio.isEmpty
                                    ? 'Opcional'
                                    : 'Código disponible'),
                            helperStyle: TextStyle(
                              color: codigoDuplicado != null
                                  ? Colors.red.shade600
                                  : (codigoLimpio.isEmpty
                                      ? null
                                      : Colors.green.shade600),
                              fontWeight: codigoDuplicado != null
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                            enabledBorder: codigoDuplicado != null
                                ? OutlineInputBorder(
                                    borderSide: BorderSide(
                                        color: Colors.red.shade600, width: 1.8),
                                    borderRadius: BorderRadius.circular(10),
                                  )
                                : null,
                            focusedBorder: codigoDuplicado != null
                                ? OutlineInputBorder(
                                    borderSide: BorderSide(
                                        color: Colors.red.shade600, width: 2.4),
                                    borderRadius: BorderRadius.circular(10),
                                  )
                                : null,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Escanear con cámara',
                        onPressed: () async {
                          final code = await _escanearCodigoUnico();
                          if (code == null) return;
                          codigoCtrl.text = code;
                          final dup = await consultarDuplicado(code);
                          if (!ctx.mounted) return;
                          setModalState(() => codigoDuplicado = dup);
                        },
                        icon: const Icon(Icons.qr_code_scanner),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: nombreCtrl,
                    label: 'Nombre del producto *',
                    validation: nombreVal,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: catCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Rubro / Categoría',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: todasCategorias
                        .map((r) => ChoiceChip(
                              label: Text(r, maxLines: 1, overflow: TextOverflow.ellipsis),
                              selected: catCtrl.text.trim().toLowerCase() == r.toLowerCase(),
                              onSelected: (_) =>
                                  setModalState(() => catCtrl.text = r),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: costoCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (v) {
                            final fmt = _formatearInputMiles(v, permitirDecimales: true);
                            if (fmt != v) {
                              costoCtrl.value = TextEditingValue(
                                text: fmt,
                                selection: TextSelection.collapsed(offset: fmt.length),
                              );
                            }
                            final costoNum = _parseDecimal(costoCtrl.text);
                            if (!ventaEditadaManual && costoNum != null && costoNum > 0) {
                              final sugerida = (costoNum * 1.30).round();
                              ventaCtrl.text = _formatearMiles(sugerida);
                            }
                            setModalState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Costo (\$)',
                            helperText: costoVal.message,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ValidatedFieldBox(
                          controller: ventaCtrl,
                          label: 'Venta (\$) *',
                          validation: ventaVal,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) {
                            ventaEditadaManual = true;
                            setModalState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: stockCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final fmt = _formatearInputMiles(v, permitirDecimales: false);
                            if (fmt != v) {
                              stockCtrl.value = TextEditingValue(
                                text: fmt,
                                selection: TextSelection.collapsed(offset: fmt.length),
                              );
                            }
                            setModalState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Stock actual',
                            helperText: stockVal.message,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final fmt = _formatearInputMiles(v, permitirDecimales: false);
                            if (fmt != v) {
                              minCtrl.value = TextEditingValue(
                                text: fmt,
                                selection: TextSelection.collapsed(offset: fmt.length),
                              );
                            }
                            setModalState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Mínimo',
                            helperText: minVal.message,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Acceso rápido en caja'),
                    subtitle:
                        const Text('Aparece como botón directo al vender'),
                    value: esRapido,
                    onChanged: (v) => setModalState(() => esRapido = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: puedeGuardar
                          ? () async {
                              final nombre = nombreCtrl.text.trim();
                              final venta = _parseDecimal(ventaCtrl.text);
                              if (nombre.isEmpty ||
                                  venta == null ||
                                  venta <= 0 ||
                                  codigoDuplicado != null) {
                                return;
                              }

                              final prod = Producto(
                                id: existente?.id,
                                codigoBarras: codigoCtrl.text.trim(),
                                nombre: nombre,
                                categoria: catCtrl.text.trim().isEmpty
                                    ? 'General'
                                    : catCtrl.text.trim(),
                                precioCosto: _parseDecimal(costoCtrl.text) ?? 0,
                                precioVenta: venta,
                                stockActual:
                                    _parseEnteroMiles(stockCtrl.text) ?? 0,
                                stockMinimo:
                                    _parseEnteroMiles(minCtrl.text) ?? 3,
                                esAccesoRapido: esRapido,
                              );

                              await _db.guardarProducto(prod);
                              await pos.refrescarAccesosRapidos();
                              if (ctx.mounted) Navigator.pop(ctx);
                            }
                          : null,
                      child: const Text('GUARDAR PRODUCTO',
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

    // Controllers locales liberados al desmontar el modal sin disparar _dependents.isEmpty
    await _cargarCatalogo(reiniciarPagina: false);
  }

  Future<void> _abrirAumentoMasivo() async {
    final cats = await _db.obtenerCategorias();
    if (!mounted) return;
    if (cats.isEmpty) return;

    String catElegida = cats.first;
    final pctCtrl = TextEditingController(text: '10');
    int multiplo = 50;
    final messenger = ScaffoldMessenger.of(context);
    final pos = context.read<PosProvider>();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final pctParsed = _parseDecimal(pctCtrl.text);
          final pctValido = pctParsed != null && pctParsed != 0;

          return AlertDialog(
            title: const Text('Aumento Masivo por Rubro'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: catElegida,
                    decoration: const InputDecoration(
                      labelText: 'Rubro a actualizar',
                      border: OutlineInputBorder(),
                    ),
                    items: cats
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => catElegida = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pctCtrl,
                    onChanged: (_) => setDialogState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Porcentaje de aumento (%)',
                      suffixText: '%',
                      helperText: pctValido
                          ? 'Porcentaje válido'
                          : 'Ingresá un porcentaje distinto de 0',
                      helperStyle: TextStyle(
                        color: pctValido
                            ? Colors.green.shade600
                            : Colors.red.shade600,
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Redondeo de precio:',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Exacto')),
                      ButtonSegment(value: 1, label: Text('\$1')),
                      ButtonSegment(value: 50, label: Text('\$50')),
                      ButtonSegment(value: 100, label: Text('\$100')),
                    ],
                    selected: {multiplo},
                    onSelectionChanged: (s) =>
                        setDialogState(() => multiplo = s.first),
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
                onPressed: pctValido
                    ? () async {
                        final pct = _parseDecimal(pctCtrl.text);
                        if (pct == null || pct == 0) return;

                        final cant = await _db.aumentoMasivo(
                          categoria: catElegida,
                          porcentaje: pct,
                          multiploRedondeo: multiplo.toDouble(),
                        );
                        await pos.refrescarAccesosRapidos();
                        if (ctx.mounted) Navigator.pop(ctx);

                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                                'Se actualizaron $cant productos de $catElegida (+$pct%)'),
                          ),
                        );
                      }
                    : null,
                child: const Text('Aplicar Aumento'),
              ),
            ],
          );
        },
      ),
    );

    pctCtrl.dispose();
    await _cargarCatalogo(reiniciarPagina: false);
  }

  List<Producto> get _productosPagina {
    if (_productos.isEmpty) return const [];
    final inicio = _paginaActual * _porPagina;
    if (inicio >= _productos.length) return const [];
    return _productos.skip(inicio).take(_porPagina).toList();
  }

  @override
  Widget build(BuildContext context) {
    final posState = context.watch<PosProvider>();
    final puedeEditar = posState.puedeEditarProductos;
    final puedeDesactivar = posState.puedeDesactivarProductos;
    final paginaItems = _productosPagina;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const MenuHamburguesaDrawer(),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: widget.onOpenMenu,
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '$_categoriaFiltro (${_productos.length})',
            maxLines: 1,
            softWrap: false,
          ),
        ),
        actions: [
          if (puedeEditar) ...[
            TextButton.icon(
              onPressed: _abrirAumentoMasivo,
              icon: const Icon(Icons.trending_up),
              label: const Text('Aumento %'),
            ),
            const SizedBox(width: 4),
          ],
        ],
      ),
      floatingActionButton: puedeEditar
          ? Padding(
              padding: EdgeInsets.only(
                bottom: _productos.length > _porPagina ? 48 : 0,
              ),
              child: FloatingActionButton.extended(
                onPressed: () => _abrirFormularioProducto(),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo'),
              ),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o código...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _cargarCatalogo();
                        },
                      )
                    : null,
                isDense: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (_) => _cargarCatalogo(),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                FilterChip(
                  label: Text(
                    'Stock bajo',
                    style: TextStyle(
                      color: _soloStockBajo ? scheme.onErrorContainer : null,
                    ),
                  ),
                  selected: _soloStockBajo,
                  selectedColor: scheme.errorContainer,
                  checkmarkColor: scheme.onErrorContainer,
                  onSelected: (v) {
                    _soloStockBajo = v;
                    _cargarCatalogo();
                  },
                ),
                const SizedBox(width: 8),
                for (final cat in _categorias) ...[
                  ChoiceChip(
                    label: Text(cat),
                    selected: _categoriaFiltro == cat,
                    onSelected: (_) {
                      _categoriaFiltro = cat;
                      _cargarCatalogo();
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const Divider(height: 8),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _productos.isEmpty
                    ? const Center(
                        child: Text('No hay productos con ese filtro'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 80),
                        itemCount: paginaItems.length,
                        itemBuilder: (_, i) {
                          final p = paginaItems[i];
                          final bajo = p.stockActual <= p.stockMinimo;
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: ListTile(
                              onTap: puedeEditar
                                  ? () => _abrirFormularioProducto(p)
                                  : null,
                              title: Row(
                                children: [
                                  if (p.esAccesoRapido)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 4),
                                      child: Icon(Icons.bolt,
                                          size: 18, color: Colors.amber),
                                    ),
                                  Expanded(
                                    child: Text(
                                      p.nombre,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Text(
                                '${p.categoria} • Stock: ${p.stockActual}${p.codigoBarras != null ? ' • ${p.codigoBarras}' : ''}',
                                style: TextStyle(
                                  color: bajo
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                  fontWeight: bajo
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    Formatters.pesos(p.precioVenta),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: scheme.primary,
                                    ),
                                  ),
                                  if (puedeDesactivar)
                                    IconButton(
                                      tooltip: 'Desactivar producto',
                                      icon: const Icon(Icons.block),
                                      onPressed: () => _confirmarDesactivarProducto(p),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          PaginadorBar(
            paginaActual: _paginaActual,
            totalItems: _productos.length,
            itemsPorPagina: _porPagina,
            onCambiarPagina: (p) => setState(() => _paginaActual = p),
          ),
        ],
      ),
    );
  }
}
