// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/formatters.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';
import '../widgets/paginador_bar.dart';

class HistorialTurnosScreen extends StatefulWidget {
  const HistorialTurnosScreen({super.key});

  @override
  State<HistorialTurnosScreen> createState() => _HistorialTurnosScreenState();
}

class _HistorialTurnosScreenState extends State<HistorialTurnosScreen> {
  static const int _porPagina = 15;

  final _db = DbService.instance;
  List<TurnoCaja> _turnos = [];
  String _filtro = 'ABIERTAS'; // 'ABIERTAS', 'CUADRADAS', 'SOBRANTE', 'FALTANTE'
  String _filtroTiempo = FiltroTiempoHelper.sieteDias;
  DateTime? _customDesde;
  DateTime? _customHasta;
  bool _cargando = true;
  int _paginaActual = 0;

  @override
  void initState() {
    super.initState();
    final rol = context.read<PosProvider>().rolActual;
    _filtroTiempo =
        FiltroTiempoHelper.rangoInicialParaRol(rol, incluirTurno: false);
    _cargarTurnos();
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
    await _cargarTurnos();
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
    await _cargarTurnos();
  }

  Future<void> _cargarTurnos() async {
    final rol = context.read<PosProvider>().rolActual;
    final rango = FiltroTiempoHelper.calcularFechas(
      _filtroTiempo,
      customDesde: _customDesde,
      customHasta: _customHasta,
      diasMax: rol?.diasHistorialMax ?? 0,
    );
    final lista = await _db.obtenerHistorialTurnos(
      desde: rango?.desde,
      hasta: rango?.hasta,
    );
    if (!mounted) return;
    setState(() {
      _turnos = lista;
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

  List<TurnoCaja> get _turnosFiltrados {

    if (_filtro == 'ABIERTAS') {
      return _turnos.where((t) => t.estado == 'ABIERTO').toList();
    }
    if (_filtro == 'CUADRADAS') {
      return _turnos.where((t) {
        if (t.estado == 'ABIERTO') return false;
        final dif = t.diferenciaCierre;
        return dif == null || dif.abs() <= 0.009;
      }).toList();
    }
    if (_filtro == 'SOBRANTE') {
      return _turnos.where((t) {
        final dif = t.diferenciaCierre;
        return dif != null && dif > 0.009;
      }).toList();
    }
    if (_filtro == 'FALTANTE') {
      return _turnos.where((t) {
        final dif = t.diferenciaCierre;
        return dif != null && dif < -0.009;
      }).toList();
    }
    return _turnos.where((t) => t.estado == 'ABIERTO').toList();
  }

  void _alternarFiltro(String valor) {
    setState(() {
      _filtro = valor;
      _paginaActual = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rol = context.watch<PosProvider>().rolActual;
    final opcionesTiempo =
        FiltroTiempoHelper.opcionesParaRol(rol, incluirTurno: false);
    final lista = _turnosFiltrados;
    final maxPag =
        lista.isEmpty ? 0 : ((lista.length - 1) / _porPagina).floor();
    final pagSegura = _paginaActual.clamp(0, maxPag);
    final paginaItems =
        lista.skip(pagSegura * _porPagina).take(_porPagina).toList();

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorVerde =
        isDark ? Colors.greenAccent.shade200 : Colors.green.shade700;
    final colorAzul =
        isDark ? Colors.lightBlueAccent.shade100 : Colors.blue.shade700;

    return Scaffold(
      appBar: AppBar(
        title: Text('Historial de Cajas (${lista.length})'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
            child: SingleChildScrollView(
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
                    label: const Text('Abiertas'),
                    selected: _filtro == 'ABIERTAS',
                    onSelected: (_) => _alternarFiltro('ABIERTAS'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Cuadradas'),
                    selected: _filtro == 'CUADRADAS',
                    onSelected: (_) => _alternarFiltro('CUADRADAS'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Sobrante'),
                    selected: _filtro == 'SOBRANTE',
                    onSelected: (_) => _alternarFiltro('SOBRANTE'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Faltante'),
                    selected: _filtro == 'FALTANTE',
                    onSelected: (_) => _alternarFiltro('FALTANTE'),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 8),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : lista.isEmpty
                    ? const Center(
                        child: Text('No hay sesiones de caja para mostrar.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                        itemCount: paginaItems.length,
                        itemBuilder: (_, i) {
                          final t = paginaItems[i];
                          final abierta = t.estado == 'ABIERTO';
                          final dif = t.diferenciaCierre ?? 0;

                          String badgeArqueo = 'En curso';
                          Color colorBadge = colorVerde;
                          if (!abierta) {
                            if (dif.abs() <= 0.009) {
                              badgeArqueo = 'Caja exacta';
                              colorBadge = colorVerde;
                            } else if (dif > 0) {
                              badgeArqueo =
                                  'Sobrante +${Formatters.pesos(dif)}';
                              colorBadge = colorAzul;
                            } else {
                              badgeArqueo = 'Faltante ${Formatters.pesos(dif)}';
                              colorBadge = scheme.error;
                            }
                          }

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        DetalleTurnoScreen(turno: t),
                                  ),
                                );
                                _cargarTurnos();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'Turno #${t.id}',
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: colorBadge.withValues(
                                                  alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              badgeArqueo,
                                              style: TextStyle(
                                                color: colorBadge,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (t.usuarioNombre != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Operador: ${t.usuarioNombre}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Text(
                                      'Apertura: ${Formatters.fechaHora(t.fechaApertura)}',
                                      style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 13),
                                    ),
                                    if (t.fechaCierre != null)
                                      Text(
                                        'Cierre: ${Formatters.fechaHora(t.fechaCierre!)}',
                                        style: TextStyle(
                                            color: scheme.onSurfaceVariant,
                                            fontSize: 13),
                                      ),
                                    const Divider(height: 16),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Total vendido:',
                                          style: TextStyle(
                                              color: scheme.onSurfaceVariant),
                                        ),
                                        Row(
                                          children: [
                                            Text(
                                              Formatters.pesos(
                                                  t.totalVentasTurno),
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                color: scheme.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(Icons.chevron_right,
                                                size: 20),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          PaginadorBar(
            paginaActual: pagSegura,
            totalItems: lista.length,
            itemsPorPagina: _porPagina,
            onCambiarPagina: (p) => setState(() => _paginaActual = p),
          ),
        ],
      ),
    );
  }
}

class DetalleTurnoScreen extends StatefulWidget {
  final TurnoCaja turno;
  const DetalleTurnoScreen({super.key, required this.turno});

  @override
  State<DetalleTurnoScreen> createState() => _DetalleTurnoScreenState();
}

class _DetalleTurnoScreenState extends State<DetalleTurnoScreen> {
  final _db = DbService.instance;
  List<MovimientoCaja> _movimientos = [];
  List<Venta> _ventas = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargarDetalleCompleto();
  }

  Future<void> _cargarDetalleCompleto() async {
    final id = widget.turno.id;
    if (id == null) return;
    final movs = await _db.obtenerMovimientosTurno(id);
    final vtas = await _db.obtenerVentasTurno(id);
    if (!mounted) return;
    setState(() {
      _movimientos = movs;
      _ventas = vtas;
      _cargando = false;
    });
  }

  Future<void> _verProductosVenta(Venta venta) async {
    if (venta.id == null) return;
    final detalles = await _db.obtenerDetalleVenta(venta.id!);
    if (!mounted) return;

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
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        'Ticket #${venta.id} (${Formatters.hora(venta.fechaHora)})',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  Chip(label: Text(venta.metodoPago)),
                ],
              ),
              if (venta.metodoPago == 'MIXTO')
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Efectivo: ${Formatters.pesos(venta.montoEfectivo)} • Transferencia: ${Formatters.pesos(venta.montoTransferencia)}',
                    style: TextStyle(
                        color: modalScheme.onSurfaceVariant, fontSize: 13),
                  ),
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
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.turno;
    final abierta = t.estado == 'ABIERTO';
    final dif = t.diferenciaCierre ?? 0;
    final ventasValidas = _ventas.where((v) => !v.anulada).length;
    final ventasAnuladas = _ventas.where((v) => v.anulada).length;

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorVerde =
        isDark ? Colors.greenAccent.shade200 : Colors.green.shade700;
    final colorAzul =
        isDark ? Colors.lightBlueAccent.shade100 : Colors.blue.shade700;

    Color colorArqueo = colorVerde;
    String textoArqueo = 'Turno actualmente abierto';
    if (!abierta) {
      if (dif.abs() <= 0.009) {
        colorArqueo = colorVerde;
        textoArqueo = 'Arqueo exacto (\$ 0,00 de diferencia)';
      } else if (dif > 0) {
        colorArqueo = colorAzul;
        textoArqueo = 'Sobrante en cajón: +${Formatters.pesos(dif)}';
      } else {
        colorArqueo = scheme.error;
        textoArqueo = 'Faltante en cajón: ${Formatters.pesos(dif)}';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Detalle Turno #${t.id}'),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                12,
                12,
                12,
                MediaQuery.viewPaddingOf(context).bottom + 24,
              ),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              abierta ? 'SESIÓN EN CURSO' : 'SESIÓN CERRADA',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: abierta
                                    ? colorVerde
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              '$ventasValidas ventas${ventasAnuladas > 0 ? ' ($ventasAnuladas anuladas)' : ''}',
                              style: TextStyle(
                                  color: scheme.onSurfaceVariant, fontSize: 13),
                            ),
                          ],
                        ),
                        if (t.usuarioNombre != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Operador: ${t.usuarioNombre}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                            'Apertura: ${Formatters.fechaHora(t.fechaApertura)}'),
                        if (t.fechaCierre != null)
                          Text(
                              'Cierre: ${Formatters.fechaHora(t.fechaCierre!)}'),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorArqueo.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            textoArqueo,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colorArqueo,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _fila('Cambio inicial', t.montoInicial),
                        const Divider(),
                        _fila('Ventas en Efectivo', t.totalEfectivoSistema,
                            color: colorVerde),
                        const Divider(),
                        _fila('Ventas por Transferencia',
                            t.totalTransferenciaSistema,
                            color: colorAzul),
                        const Divider(),
                        _fila('Ingresos manuales', t.totalIngresos),
                        const Divider(),
                        _fila('Retiros / Proveedores', -t.totalRetiros,
                            color: scheme.error),
                        const Divider(),
                        _fila('Efectivo esperado en cajón', t.esperadoEnCajon,
                            negrita: true),
                        if (t.efectivoRealContado != null) ...[
                          const Divider(),
                          _fila('Efectivo real contado',
                              t.efectivoRealContado!,
                              negrita: true),
                        ],
                        const Divider(),
                        _fila('TOTAL VENDIDO EN TURNO', t.totalVentasTurno,
                            color: scheme.primary, negrita: true),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Movimientos de caja (${_movimientos.length})',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                if (_movimientos.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'No hubo ingresos ni retiros manuales en esta sesión.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                else
                  for (final m in _movimientos)
                    Card(
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          m.tipo == 'INGRESO'
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                          color:
                              m.tipo == 'INGRESO' ? colorVerde : scheme.error,
                        ),
                        title: Text(m.motivo,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(Formatters.hora(m.fechaHora)),
                        trailing: Text(
                          '${m.tipo == 'INGRESO' ? '+' : '-'}${Formatters.pesos(m.monto)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color:
                                m.tipo == 'INGRESO' ? colorVerde : scheme.error,
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 16),
                Text(
                  'Ventas del turno (${_ventas.length})',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                if (_ventas.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'No se registraron ventas en esta sesión.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                else
                  for (final v in _ventas)
                    Card(
                      child: ListTile(
                        onTap: () => _verProductosVenta(v),
                        leading: CircleAvatar(
                          backgroundColor: v.anulada
                              ? scheme.errorContainer
                              : scheme.primaryContainer,
                          child: Icon(
                            v.anulada
                                ? Icons.block
                                : (v.metodoPago == 'TRANSFERENCIA'
                                    ? Icons.account_balance
                                    : Icons.payments),
                            color: v.anulada
                                ? scheme.onErrorContainer
                                : scheme.onPrimaryContainer,
                          ),
                        ),
                        title: Text(
                          'Ticket #${v.id} • ${Formatters.hora(v.fechaHora)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            decoration:
                                v.anulada ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        subtitle: Text(
                          v.anulada ? 'ANULADA' : v.metodoPago,
                          style: TextStyle(
                            color: v.anulada ? scheme.error : null,
                            fontWeight:
                                v.anulada ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              Formatters.pesos(v.total),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: v.anulada
                                    ? scheme.outline
                                    : scheme.onSurface,
                                decoration: v.anulada
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right, size: 18),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }

  Widget _fila(String titulo, double valor,
      {Color? color, bool negrita = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                titulo,
                style: TextStyle(
                    fontWeight: negrita ? FontWeight.bold : FontWeight.normal),
              ),
            ),
          ),
          Text(
            Formatters.pesos(valor),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: negrita ? 16 : 14,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
