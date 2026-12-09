// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/formatters.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';
import '../widgets/paginador_bar.dart';

class HistorialScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onOpenMenu;
  const HistorialScreen({
    super.key,
    required this.isActive,
    required this.onOpenMenu,
  });

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  static const int _porPagina = 20;

  final _db = DbService.instance;
  List<Venta> _ventas = [];
  final Map<int, String> _resumenVentas = {};
  bool _cargando = true;
  String _filtroEstado = 'EXITOSAS'; // 'EXITOSAS', 'ANULADAS'
  String _filtroTiempo = FiltroTiempoHelper.turno;
  DateTime? _customDesde;
  DateTime? _customHasta;
  int? _ultimoRolId;
  int _paginaActual = 0;

  @override
  void initState() {
    super.initState();
    final rol = context.read<PosProvider>().rolActual;
    _ultimoRolId = rol?.id;
    _filtroTiempo = FiltroTiempoHelper.turno;
    _cargarVentas();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rol = context.watch<PosProvider>().rolActual;
    if (rol?.id != _ultimoRolId) {
      _ultimoRolId = rol?.id;
      _filtroTiempo = FiltroTiempoHelper.turno;
      _customDesde = null;
      _customHasta = null;
      _paginaActual = 0;
      _cargarVentas();
    }
  }

  @override
  void didUpdateWidget(covariant HistorialScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _cargarVentas();
    }
  }

  Future<void> _seleccionarRangoPersonalizado() async {
    final ahora = DateTime.now();
    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: ahora,
      initialDateRange: (_customDesde != null && _customHasta != null)
          ? DateTimeRange(start: _customDesde!, end: _customHasta!)
          : DateTimeRange(
              start: ahora.subtract(const Duration(days: 6)),
              end: ahora,
            ),
      helpText: 'Seleccioná el rango de fechas',
      saveText: 'Aplicar',
    );
    if (rango == null || !mounted) return;
    setState(() {
      _customDesde = rango.start;
      _customHasta = rango.end;
      _filtroTiempo = FiltroTiempoHelper.personalizado;
      _paginaActual = 0;
      _cargando = true;
    });
    await _cargarVentas();
  }

  Future<void> _cambiarFiltroTiempo(String codigo) async {
    if (codigo == FiltroTiempoHelper.personalizado) {
      await _seleccionarRangoPersonalizado();
      return;
    }
    setState(() {
      _filtroTiempo = codigo;
      _paginaActual = 0;
      _cargando = true;
    });
    await _cargarVentas();
  }

  Future<void> _cargarVentas() async {
    final pos = context.read<PosProvider>();
    final turno = pos.turnoActivo;
    final rol = pos.rolActual;
    final permitidas =
        FiltroTiempoHelper.opcionesParaRol(rol, incluirTurno: true);

    if (!permitidas.contains(_filtroTiempo)) {
      _filtroTiempo = FiltroTiempoHelper.turno;
    }

    List<Venta> lista;
    if (_filtroTiempo == FiltroTiempoHelper.turno) {
      if (turno?.id == null) {
        lista = [];
      } else {
        lista = await _db.obtenerVentasTurno(turno!.id!);
      }
    } else {
      final rango = FiltroTiempoHelper.calcularFechas(
        _filtroTiempo,
        customDesde: _customDesde,
        customHasta: _customHasta,
        diasMax: rol?.diasHistorialMax ?? 0,
      );
      lista = await _db.obtenerVentasPorRango(rango?.desde, rango?.hasta,
      );
    }

    final db = await _db.database;
    final Map<int, List<String>> agrupados = {};
    if (lista.isNotEmpty) {
      final ids = lista.map((v) => v.id).whereType<int>().toList();
      if (ids.isNotEmpty) {
        final placeholders = List.filled(ids.length, '?').join(',');
        final rows = await db.rawQuery(
          'SELECT venta_id, nombre_producto, cantidad FROM detalle_ventas WHERE venta_id IN ($placeholders) ORDER BY id ASC',
          ids,
        );
        for (final r in rows) {
          final vId = (r['venta_id'] as num?)?.toInt();
          if (vId == null) continue;
          final nombre = r['nombre_producto']?.toString().trim() ?? '';
          final cantNum = (r['cantidad'] as num?) ?? 0;
          final cantTxt = (cantNum % 1 == 0)
              ? cantNum.toInt().toString()
              : cantNum.toString();
          if (nombre.isNotEmpty) {
            agrupados.putIfAbsent(vId, () => []).add('${cantTxt}x $nombre');
          }
        }
      }
    }

    final Map<int, String> resumenes = {};
    for (final entry in agrupados.entries) {
      final items = entry.value;
      if (items.isEmpty) continue;
      final visibles = items.take(3).join(', ');
      final restantes = items.length - 3;
      resumenes[entry.key] =
          restantes > 0 ? '$visibles (+$restantes más)' : visibles;
    }

    if (!mounted) return;
    setState(() {
      _ventas = lista;
      _resumenVentas
        ..clear()
        ..addAll(resumenes);
      final maxPag =
          lista.isEmpty ? 0 : ((lista.length - 1) / _porPagina).floor();
      if (_paginaActual > maxPag) _paginaActual = maxPag;
      _cargando = false;
    });
  }

  String _etiquetaChip(String codigo) {
    if (codigo == FiltroTiempoHelper.personalizado &&
        _customDesde != null &&
        _customHasta != null) {
      final fmt = DateFormat('dd/MM');
      return '${fmt.format(_customDesde!)} - ${fmt.format(_customHasta!)}';
    }
    return FiltroTiempoHelper.etiqueta(codigo);
  }

  Future<void> _verDetalleVenta(Venta venta) async {
    if (venta.id == null) return;
    final detalles = await _db.obtenerDetalleVenta(venta.id!);
    if (!mounted) return;
    final pos = context.read<PosProvider>();

    await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final modalScheme = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewPaddingOf(ctx).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Venta #${venta.id} (${Formatters.fechaHora(venta.fechaHora)})',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Chip(label: Text(venta.metodoPago)),
                ],
              ),
              const Divider(),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: detalles.length,
                  itemBuilder: (_, i) {
                    final d = detalles[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${d.cantidad}x ${d.nombreProducto}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle:
                          Text('${Formatters.pesos(d.precioUnitario)} c/u'),
                      trailing: Text(Formatters.pesos(d.subtotal),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    );
                  },
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('TOTAL',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(
                    Formatters.pesos(venta.total),
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              if (!venta.anulada && pos.puedeAnularVentas) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: modalScheme.error,
                    side: BorderSide(color: modalScheme.error),
                  ),
                  onPressed: () async {
                    await _db.anularVenta(venta.id!);
                    await pos.recargarTurno();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('ANULAR VENTA Y DEVOLVER STOCK'),
                ),
              ],
            ],
          ),
        );
      },
    );

    await _cargarVentas();
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final rol = pos.rolActual;
    final opcionesTiempo =
        FiltroTiempoHelper.opcionesParaRol(rol, incluirTurno: true);
    final bloqueadoPorRol = opcionesTiempo.length <= 1;

    final exitosas = _ventas.where((v) => !v.anulada).toList();
    final anuladas = _ventas.where((v) => v.anulada).toList();
    final totalVendido =
        exitosas.fold<double>(0, (sum, v) => sum + v.total);

    final listaFiltrada = _filtroEstado == 'ANULADAS' ? anuladas : exitosas;
    final validas = listaFiltrada.length;
    final inicio = _paginaActual * _porPagina;
    final paginaItems = inicio >= listaFiltrada.length
        ? const <Venta>[]
        : listaFiltrada.skip(inicio).take(_porPagina).toList();
    final scheme = Theme.of(context).colorScheme;
    final turnoId = pos.turnoActivo?.id;
    final esTurnoActual = _filtroTiempo == FiltroTiempoHelper.turno;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: widget.onOpenMenu,
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            esTurnoActual && turnoId != null
                ? 'Turno #$turnoId • Ventas: $validas'
                : 'Ventas (${_etiquetaChip(_filtroTiempo)}): $validas',
            maxLines: 1,
            softWrap: false,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
            child: bloqueadoPorRol
                ? Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_clock,
                                size: 16,
                                color: scheme.onSecondaryContainer),
                            const SizedBox(width: 6),
                            Text(
                              'Turno actual (según tu rol)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final cod in opcionesTiempo) ...[
                          ChoiceChip(
                            avatar: cod == FiltroTiempoHelper.personalizado
                                ? const Icon(Icons.date_range, size: 16)
                                : null,
                            label: Text(_etiquetaChip(cod)),
                            selected: _filtroTiempo == cod,
                            onSelected: (_) => _cambiarFiltroTiempo(cod),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text('Exitosas (${exitosas.length})'),
                    selected: _filtroEstado == 'EXITOSAS',
                    onSelected: (_) => setState(() {
                      _filtroEstado = 'EXITOSAS';
                      _paginaActual = 0;
                    }),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text('Anuladas (${anuladas.length})'),
                    selected: _filtroEstado == 'ANULADAS',
                    onSelected: (_) => setState(() {
                      _filtroEstado = 'ANULADAS';
                      _paginaActual = 0;
                    }),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.payments_outlined,
                    size: 20,
                    color: scheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      esTurnoActual
                          ? 'Recaudado en el turno'
                          : 'Total recaudado (${_etiquetaChip(_filtroTiempo)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    Formatters.pesos(totalVendido),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : listaFiltrada.isEmpty
                    ? Center(
                        child: Text(
                          _filtroEstado == 'ANULADAS'
                              ? 'No hay ventas anuladas en este período.'
                              : 'No hay ventas exitosas en este período.',
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          6,
                          12,
                          MediaQuery.viewPaddingOf(context).bottom + 16,
                        ),
                        itemCount: paginaItems.length,
                        itemBuilder: (_, i) {
                          final v = paginaItems[i];
                          final lineaFecha = Formatters.fechaHora(v.fechaHora);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              onTap: () => _verDetalleVenta(v),
                              leading: CircleAvatar(
                                backgroundColor: v.anulada
                                    ? scheme.errorContainer
                                    : scheme.primaryContainer,
                                child: Icon(
                                  v.anulada
                                      ? Icons.block
                                      : Icons.receipt_long,
                                  color: v.anulada
                                      ? scheme.error
                                      : scheme.primary,
                                ),
                              ),
                              title: Text(
                                'VENTA #${v.id}',
                                softWrap: true,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  decoration: v.anulada
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Builder(
                                builder: (_) {
                                  final desc = _resumenVentas[v.id];
                                  final turnoSuffix = esTurnoActual ? '' : ' • Turno #${v.turnoId}';
                                  final lineaPago = v.anulada
                                      ? 'ANULADA • ${v.metodoPago}$turnoSuffix'
                                      : '${v.metodoPago}$turnoSuffix';
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        lineaFecha,
                                        softWrap: true,
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      if (desc != null && desc.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          desc,
                                          softWrap: true,
                                          style: TextStyle(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 2),
                                      Text(
                                        lineaPago,
                                        softWrap: true,
                                        style: TextStyle(
                                          color: v.anulada
                                              ? scheme.error
                                              : scheme.onSurfaceVariant,
                                          fontWeight: v.anulada
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              trailing: Text(
                                Formatters.pesos(v.total),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: v.anulada
                                      ? scheme.outline
                                      : scheme.onSurface,
                                  decoration: v.anulada
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          PaginadorBar(
            paginaActual: _paginaActual,
            totalItems: listaFiltrada.length,
            itemsPorPagina: _porPagina,
            onCambiarPagina: (p) => setState(() => _paginaActual = p),
          ),
        ],
      ),
    );
  }
}