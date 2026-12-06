import '../widgets/menu_hamburguesa_drawer.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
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

  double? _parseDecimal(String texto) {
    final limpio = texto.trim().replaceAll(',', '.');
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

  Future<void> _abrirFormularioProducto([Producto? existente]) async {
    final codigoCtrl =
        TextEditingController(text: existente?.codigoBarras ?? '');
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final catCtrl =
        TextEditingController(text: existente?.categoria ?? 'General');
    final costoCtrl = TextEditingController(
        text: existente != null && existente.precioCosto > 0
            ? existente.precioCosto.toStringAsFixed(2)
            : '');
    final ventaCtrl = TextEditingController(
        text: existente != null ? existente.precioVenta.toStringAsFixed(2) : '');
    final stockCtrl = TextEditingController(
        text: (existente?.stockActual ?? 10).toString());
    final minCtrl =
        TextEditingController(text: (existente?.stockMinimo ?? 3).toString());
    bool esRapido = existente?.esAccesoRapido ?? false;

    final rubrosSugeridos = [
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
];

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
                  existente == null ? 'Nuevo Producto' : 'Editar Producto',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: codigoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Código de barras (opcional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Escanear con cámara',
                      onPressed: () async {
                        final code = await _escanearCodigoUnico();
                        if (code != null) {
                          setModalState(() => codigoCtrl.text = code);
                        }
                      },
                      icon: const Icon(Icons.qr_code_scanner),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nombreCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del producto *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: catCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Rubro / Categoría',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: rubrosSugeridos
                      .map((r) => ActionChip(
                            label: Text(r),
                            onPressed: () =>
                                setModalState(() => catCtrl.text = r),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Precio Costo (\$)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: ventaCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Precio Venta (\$) *',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: stockCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stock actual',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: minCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Alerta stock mín.',
                          border: OutlineInputBorder(),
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
                    onPressed: () async {
                      final nombre = nombreCtrl.text.trim();
                      final venta = _parseDecimal(ventaCtrl.text);
                      if (nombre.isEmpty || venta == null || venta <= 0) {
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
                        stockActual: int.tryParse(stockCtrl.text.trim()) ?? 0,
                        stockMinimo: int.tryParse(minCtrl.text.trim()) ?? 3,
                        esAccesoRapido: esRapido,
                      );

                      await _db.guardarProducto(prod);
                      await pos.refrescarAccesosRapidos();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('GUARDAR PRODUCTO',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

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
        builder: (ctx, setDialogState) => AlertDialog(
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
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Porcentaje de aumento (%)',
                    suffixText: '%',
                    border: OutlineInputBorder(),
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
              onPressed: () async {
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
              },
              child: const Text('Aplicar Aumento'),
            ),
          ],
        ),
      ),
    );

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
    final puedeEditar = context.watch<PosProvider>().puedeEditarProductos;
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
        ),        actions: [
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
                              trailing: Text(
                                Formatters.pesos(p.precioVenta),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: scheme.primary,
                                ),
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
