import '../core/categorias.dart';
import '../widgets/menu_hamburguesa_drawer.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/form_validation.dart';
import '../core/formatters.dart';
import '../widgets/selector_categorias.dart';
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
  bool _mostrarInactivos = false;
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
    // Con texto escrito la búsqueda es universal: ignora el filtro de categoría.
    final buscando = _searchCtrl.text.trim().isNotEmpty;
    final lista = await _db.buscarProductos(
      query: _searchCtrl.text,
      categoria: buscando ? null : categoriaEfectiva,
      soloStockBajo: _soloStockBajo,
    );
    if (!mounted) return;
    final setCats = <String>{
      'General',
      ..._categorias,
      ...cats,
    }..removeWhere((c) => c.trim().isEmpty);
    final ordenadas = setCats.toList()
      ..sort((a, b) {
        if (a == 'General') return -1;
        if (b == 'General') return 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
    for (final p in lista) {
      if (p.id != null && p.stockActual <= 0 && p.activo) {
        await _db.desactivarProducto(p.id!);
      }
    }
    final actualizados = await _db.buscarProductos(
      query: _searchCtrl.text,
      categoria: buscando ? null : categoriaEfectiva,
      soloStockBajo: _soloStockBajo,
    );
    if (!mounted) return;
    final filtrados = actualizados.where((p) => _mostrarInactivos ? !p.activo : p.activo).toList();
    setState(() {
      _categorias = ordenadas;
      _categoriaFiltro = categoriaEfectiva;
      _productos = filtrados;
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
          'No podés $accion un producto que está en el carrito. Quitálo primero.',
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
          '¿Querés desactivar "${p.nombre}"? No aparecerá para vender. Podés reactivarlo desde el catálogo cuando tenga stock.',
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
  Future<void> _reactivarProducto(Producto p) async {
    final pos = context.read<PosProvider>();
    if (!pos.puedeDesactivarProductos || p.id == null) return;
    final ok = await _db.reactivarProducto(p.id!);
    if (!mounted) return;
    if (!ok) {
      final editarParaStock = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Producto sin stock'),
          content: Text(
            '"${p.nombre}" no tiene stock disponible y no se puede reactivar así. ¿Querés editarlo ahora para cargarle stock?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Editar y cargar stock'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (editarParaStock == true) {
        await _abrirFormularioProducto(p);
        if (!mounted) return;
        await _db.reactivarProducto(p.id!);
        if (!mounted) return;
        await pos.refrescarAccesosRapidos();
        await _cargarCatalogo(reiniciarPagina: false);
      }
      return;
    }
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
            ? _formatearMiles(existente.precioCosto, decimales: existente.precioCosto.truncateToDouble() == existente.precioCosto ? 0 : 2)
            : '0');
    final ventaCtrl = TextEditingController(
        text: existente != null
            ? (existente.precioVenta.truncateToDouble() == existente.precioVenta ? _formatearMiles(existente.precioVenta, decimales: 0) : _formatearMiles(existente.precioVenta, decimales: 2))
            : '0');
    final stockCtrl = TextEditingController(
        text: _formatearMiles(existente?.stockActual ?? 0));
    final minCtrl = TextEditingController(
        text: _formatearMiles(existente?.stockMinimo ?? 0));
    bool esRapido = existente?.esAccesoRapido ?? false;
    bool ventaEditadaManual = existente != null;
    bool ventaTocadaEnEdicion = false;
    bool nombreEditado = false;
    bool costoEditado = false;
    bool ventaEditada = false;
    bool stockEditado = false;
    bool minEditado = false;
    final nombresExistentes = _productos.where((p) => p.id != existente?.id).map((p) => p.nombre.trim().toLowerCase()).toSet();
    Producto? codigoDuplicado;
    int codigoCheckSeq = 0;
    final todasCategorias = armarListaCategorias(_categorias, actual: existente?.categoria);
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
          final nombreDuplicado = nombreCtrl.text.trim().isNotEmpty && nombresExistentes.contains(nombreCtrl.text.trim().toLowerCase());
          final nombreBaseVal = nombreDuplicado
              ? const FieldValidationState(status: FieldStatus.invalidRed, message: 'Ya existe un producto con ese nombre')
              : FormRules.validateRequiredText(
                  value: nombreCtrl.text,
                  emptyMessage: 'El nombre del producto es obligatorio',
                  validMessage: 'Nombre válido',
                );
          final nombreVal = (existente != null && !nombreEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : nombreBaseVal;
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
          final costoBaseVal = (costoParsed != null && costoParsed >= 0)
              ? FieldValidationState(
                  status: (existente == null && costoParsed == 0) ? FieldStatus.invalidRed : FieldStatus.validGreen,
                  message: (existente == null && costoParsed == 0) ? 'Ingresá un costo mayor a 0' : 'Costo válido',
                )
              : const FieldValidationState(status: FieldStatus.invalidRed, message: 'Ingresá un costo válido');
          final costoVal = (existente != null && !costoEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : costoBaseVal;
          final stockParsed = _parseEnteroMiles(stockCtrl.text);
          final stockBaseVal = (stockParsed != null && stockParsed >= 0)
              ? FieldValidationState(
                  status: (existente == null && stockParsed == 0) ? FieldStatus.invalidRed : FieldStatus.validGreen,
                  message: (existente == null && stockParsed == 0) ? 'Ingresá un stock mayor a 0' : 'Stock válido',
                )
              : const FieldValidationState(status: FieldStatus.invalidRed, message: 'Ingresá un stock entero válido');
          final stockVal = (existente != null && !stockEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : stockBaseVal;
          final minParsed = _parseEnteroMiles(minCtrl.text);
          final minBaseVal = (minParsed != null && minParsed >= 0)
              ? FieldValidationState(
                  status: (existente == null && minParsed == 0) ? FieldStatus.invalidRed : FieldStatus.validGreen,
                  message: (existente == null && minParsed == 0) ? 'Ingresá un mínimo mayor a 0' : 'Mínimo válido',
                )
              : const FieldValidationState(status: FieldStatus.invalidRed, message: 'Ingresá un mínimo entero válido');
          final minVal = (existente != null && !minEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : minBaseVal;
          final codigoLimpio = codigoCtrl.text.trim();
          final codigoValido = codigoDuplicado == null;
          final catEfectiva =
              catCtrl.text.trim().isEmpty ? 'General' : catCtrl.text.trim();
          final costoEfectivo = _parseDecimal(costoCtrl.text) ?? 0;
          final stockEfectivo = _parseEnteroMiles(stockCtrl.text) ?? 0;
          final minEfectivo = _parseEnteroMiles(minCtrl.text) ?? 0;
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
          final ventaNum = ventaParsed ?? 0;
          final costoMenorVenta = costoEfectivo < ventaNum;
          final costoValEfectivo = !costoMenorVenta
              ? const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Debe ser menor al precio de venta',
                )
              : costoVal;
          final stockNoMenorMin = stockEfectivo >= minEfectivo;
          final stockValEfectivo = !stockNoMenorMin
              ? const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'No puede ser menor al mínimo',
                )
              : stockVal;
          final ventaSinEditar = existente != null && !ventaEditada;
          final ventaValEfectivo = ventaSinEditar
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : ((ventaNum > 0 && !costoMenorVenta)
                  ? const FieldValidationState(
                      status: FieldStatus.invalidRed,
                      message: 'Debe ser mayor al costo',
                    )
                  : ventaVal);
          final costoValFinal = (existente != null && !costoEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : costoValEfectivo;
          final stockValFinal = (existente != null && !stockEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : stockValEfectivo;
          final minValFinal = (existente != null && !minEditado)
              ? const FieldValidationState(status: FieldStatus.neutral, message: null)
              : minVal;
          final puedeGuardar = !nombreDuplicado && nombreBaseVal.isValid && ventaNum > 0 && costoMenorVenta && stockNoMenorMin && codigoValido && hayCambios;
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
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Volver',
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          existente == null ? 'Nuevo Producto' : 'Editar Producto',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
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
                    onChanged: (_) {
                      nombreEditado = true;
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: catCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      nombreEditado = true;
                      setModalState(() {});
                    },
                    decoration: const InputDecoration(
                      labelText: 'Rubro / Categoría',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectorCategorias(
                    categorias: todasCategorias,
                    seleccionada: catCtrl.text,
                    onSeleccionar: (c) => setModalState(() => catCtrl.text = c),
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
                            if ((!ventaEditadaManual || !ventaTocadaEnEdicion) && costoNum != null && costoNum > 0) {
                            costoEditado = true;
                            ventaEditada = true;
                              final sugerida = (costoNum * 1.30).round();
                              ventaCtrl.text = _formatearMiles(sugerida);
                            }
                            setModalState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Costo (\$)',
                            labelStyle: TextStyle(
                              color: costoValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : costoValFinal.color,
                              fontWeight: FontWeight.w600,
                            ),
                            helperText: costoValFinal.message,
                      helperMaxLines: 4,
                      errorMaxLines: 4,
                            helperStyle: TextStyle(
                              color: costoValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : costoValFinal.color,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: costoValFinal.status == FieldStatus.neutral ? Colors.grey.shade400 : costoValFinal.color,
                                width: 1.8,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: costoValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : costoValFinal.color,
                                width: 2.4,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            border: const OutlineInputBorder(),
                          ),
                      ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ValidatedFieldBox(
                          controller: ventaCtrl,
                          label: 'Venta (\$) *',
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          validation: ventaValEfectivo,
                          onChanged: (_) {
                            ventaEditadaManual = true;
                            ventaEditada = true;
                            ventaTocadaEnEdicion = true;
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
                            stockEditado = true;
                            final fmt = _formatearInputMiles(v, permitirDecimales: false);
                            if (fmt != v) {
                              stockEditado = true;
                              stockCtrl.value = TextEditingValue(
                                text: fmt,
                                selection: TextSelection.collapsed(offset: fmt.length),
                              );
                            }
                            setModalState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Stock actual',
                            labelStyle: TextStyle(
                              color: stockValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : stockValFinal.color,
                              fontWeight: FontWeight.w600,
                            ),
                            helperText: stockValFinal.message,
                      helperMaxLines: 4,
                      errorMaxLines: 4,
                            helperStyle: TextStyle(
                              color: stockValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : stockValFinal.color,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: stockValFinal.status == FieldStatus.neutral ? Colors.grey.shade400 : stockValFinal.color,
                                width: 1.8,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: stockValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : stockValFinal.color,
                                width: 2.4,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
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
                              minEditado = true;
                              minCtrl.value = TextEditingValue(
                                text: fmt,
                                selection: TextSelection.collapsed(offset: fmt.length),
                              );
                            }
                            setModalState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Mínimo',
                            labelStyle: TextStyle(
                              color: minValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : minValFinal.color,
                              fontWeight: FontWeight.w600,
                            ),
                            helperText: minValFinal.message,
                      helperMaxLines: 4,
                      errorMaxLines: 4,
                            helperStyle: TextStyle(
                              color: minValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : minValFinal.color,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: minValFinal.status == FieldStatus.neutral ? Colors.grey.shade400 : minValFinal.color,
                                width: 1.8,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: minValFinal.status == FieldStatus.neutral ? Colors.grey.shade600 : minValFinal.color,
                                width: 2.4,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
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
                  if (existente != null &&
                      pos.puedeDesactivarProductos &&
                      existente.activo) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(ctx).colorScheme.error,
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _confirmarDesactivarProducto(existente);
                        },
                        icon: const Icon(Icons.block),
                        label: const Text('DESACTIVAR PRODUCTO'),
                      ),
                    ),
                  ],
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
            '${_searchCtrl.text.trim().isNotEmpty ? 'Búsqueda' : _categoriaFiltro} (${_productos.length})',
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Activos'),
                  selected: !_mostrarInactivos,
                  onSelected: (_) {
                    if (_mostrarInactivos) {
                      _mostrarInactivos = false;
                      _cargarCatalogo();
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Inactivos'),
                  selected: _mostrarInactivos,
                  onSelected: (_) {
                    if (!_mostrarInactivos) {
                      _mostrarInactivos = true;
                      _cargarCatalogo();
                    }
                  },
                ),
              ],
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
                      _searchCtrl.clear();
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
                                '${p.activo ? '' : 'DESACTIVADO • '}${p.categoria} • Stock: ${p.stockActual}${p.codigoBarras != null ? ' • ${p.codigoBarras}' : ''}',
                                style: TextStyle(
                                  color: bajo
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                  fontWeight: bajo
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              trailing: Column(
                                mainAxisSize: MainAxisSize.max,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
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
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: p.activo
                                          ? TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor: scheme.error,
                                                visualDensity: VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                minimumSize: Size.zero,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              ),
                                              onPressed: () => _confirmarDesactivarProducto(p),
                                              icon: const Icon(Icons.block, size: 14),
                                              label: const Text(
                                                'Desactivar',
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                              ),
                                            )
                                          : TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.green.shade700,
                                                visualDensity: VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                minimumSize: Size.zero,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              ),
                                              onPressed: () => _reactivarProducto(p),
                                              icon: const Icon(Icons.check_circle_outline, size: 14),
                                              label: const Text(
                                                'Reactivar',
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                              ),
                                            ),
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
