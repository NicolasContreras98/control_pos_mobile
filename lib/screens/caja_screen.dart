// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/db_service.dart';
import '../core/form_validation.dart';
import '../core/formatters.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';

class CajaScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onOpenMenu;
  const CajaScreen({
    super.key,
    required this.isActive,
    required this.onOpenMenu,
  });

  @override
  State<CajaScreen> createState() => _CajaScreenState();
}

class _CajaScreenState extends State<CajaScreen> {
  final _db = DbService.instance;
  List<MovimientoCaja> _movimientos = [];

  @override
  void initState() {
    super.initState();
    _cargarMovimientos();
  }

  @override
  void didUpdateWidget(covariant CajaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _cargarMovimientos();
    }
  }

  Future<void> _cargarMovimientos() async {
    final turno = context.read<PosProvider>().turnoActivo;
    if (turno?.id == null) return;
    final lista = await _db.obtenerMovimientosTurno(turno!.id!);
    if (!mounted) return;
    setState(() => _movimientos = lista);
  }

  double? _parseDecimal(String texto) {
    final limpio = texto.trim().replaceAll(',', '.');
    return double.tryParse(limpio);
  }

  FieldValidationState _validarMontoNoNegativo(String rawValue) {
    final limpio = rawValue
        .replaceAll('\$', '')
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .trim();
    final parsed = double.tryParse(limpio);
    if (parsed == null || parsed < 0) {
      return const FieldValidationState(
        status: FieldStatus.invalidRed,
        message: 'Ingresá un monto válido (0 o mayor)',
      );
    }
    return const FieldValidationState(
      status: FieldStatus.validGreen,
      message: 'Monto contado válido',
    );
  }

  Future<void> _registrarMovimiento(String tipo) async {
    final pos = context.read<PosProvider>();
    final turno = pos.turnoActivo;
    if (turno?.id == null) return;

    final montoCtrl = TextEditingController();
    final motivoCtrl = TextEditingController();

    final guardado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final montoVal = FormRules.validatePositivePrice(
            rawValue: montoCtrl.text,
            forceInvalidInitially: montoCtrl.text.trim().isEmpty,
            invalidMessage: 'Ingresá un monto mayor a 0',
            validMessage: 'Monto válido',
          );
          final motivoVal = FormRules.validateRequiredText(
            value: motivoCtrl.text,
            emptyMessage: 'El motivo es obligatorio',
            validMessage: 'Motivo válido',
          );
          final puedeGuardar = montoVal.isValid && motivoVal.isValid;

          return AlertDialog(
            title: Text(tipo == 'RETIRO'
                ? 'Registrar Retiro de Caja'
                : 'Registrar Ingreso de Efectivo'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValidatedFieldBox(
                    controller: montoCtrl,
                    label: 'Monto (\$) *',
                    validation: montoVal,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: motivoCtrl,
                    label: 'Motivo *',
                    validation: motivoVal,
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: puedeGuardar
                    ? () async {
                        final monto = _parseDecimal(montoCtrl.text);
                        final motivo = motivoCtrl.text.trim();
                        if (monto == null || monto <= 0 || motivo.isEmpty) {
                          return;
                        }

                        await _db.registrarMovimientoCaja(
                          turnoId: turno!.id!,
                          tipo: tipo,
                          monto: monto,
                          motivo: motivo,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      }
                    : null,
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      montoCtrl.dispose();
      motivoCtrl.dispose();
    });

    if (guardado == true && mounted) {
      await pos.recargarTurno();
      if (mounted) await _cargarMovimientos();
    }
  }

  Future<void> _abrirCierreTurno() async {
    final pos = context.read<PosProvider>();
    final turno = pos.turnoActivo;
    if (turno?.id == null) return;

    final esperado = turno!.esperadoEnCajon;
    final contadoCtrl =
        TextEditingController(text: esperado.toStringAsFixed(2));
    final obsCierreCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final ctxScheme = Theme.of(ctx).colorScheme;
          final ctxDark = Theme.of(ctx).brightness == Brightness.dark;
          final contadoVal = _validarMontoNoNegativo(contadoCtrl.text);
          final contado = _parseDecimal(contadoCtrl.text) ?? 0.0;
          final diferencia = contado - esperado;
          final hayDiferencia = diferencia.abs() > 0.009;

          final obsVal = hayDiferencia
              ? FormRules.validateRequiredText(
                  value: obsCierreCtrl.text,
                  emptyMessage:
                      'Obligatoria cuando hay diferencia en caja',
                  validMessage: 'Observación registrada',
                )
              : const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Opcional sin diferencia de caja',
                );

          final puedeConfirmar = contadoVal.isValid && obsVal.isValid;

          Color colorDif =
              ctxDark ? Colors.greenAccent.shade200 : Colors.green.shade700;
          String textoDif = 'Caja exacta';
          if (diferencia > 0.009) {
            colorDif = ctxDark
                ? Colors.lightBlueAccent.shade100
                : Colors.blue.shade700;
            textoDif = 'Sobrante: +${Formatters.pesos(diferencia)}';
          } else if (diferencia < -0.009) {
            colorDif = ctxScheme.error;
            textoDif = 'Faltante: ${Formatters.pesos(diferencia)}';
          }

          return AlertDialog(
            title: const Text('Cerrar Sesión y Caja'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Efectivo esperado: ${Formatters.pesos(esperado)}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: contadoCtrl,
                    label: 'Efectivo real contado (\$) *',
                    validation: contadoVal,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorDif.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      textoDif,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: colorDif,
                          fontWeight: FontWeight.bold,
                          fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (hayDiferencia)
                    ValidatedFieldBox(
                      controller: obsCierreCtrl,
                      label: 'Observaciones de cierre (obligatoria) *',
                      validation: obsVal,
                      onChanged: (_) => setDialogState(() {}),
                    )
                  else
                    TextField(
                      controller: obsCierreCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Observaciones de cierre (opcional)',
                        hintText: 'Notas del cierre de turno...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Al confirmar el cierre se cerrará automáticamente tu sesión de usuario.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12, color: ctxScheme.onSurfaceVariant),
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
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: puedeConfirmar
                    ? () async {
                        if (!contadoVal.isValid || !obsVal.isValid) return;
                        await pos.cerrarTurnoYCerrarSesion(
                          contado,
                          observacionCierre: obsCierreCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Caja cerrada y sesión finalizada correctamente.'),
                          ),
                        );
                      }
                    : null,
                child: const Text('Confirmar Cierre'),
              ),
            ],
          );
        },
      ),
    );

    contadoCtrl.dispose();
    obsCierreCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final turno = pos.turnoActivo;
    final puedeMovs = pos.puedeMovimientosCaja;
    if (turno == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorEf =
        isDark ? Colors.greenAccent.shade200 : Colors.green.shade800;
    final colorTr =
        isDark ? Colors.lightBlueAccent.shade100 : Colors.blue.shade800;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: widget.onOpenMenu,
        ),
        title: Text('Turno #${turno.id}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            color: scheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    'EFECTIVO ESPERADO EN CAJÓN',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    Formatters.pesos(turno.esperadoEnCajon),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Abierto: ${Formatters.fechaHora(turno.fechaApertura)}',
                    style: TextStyle(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
                      fontSize: 12,
                    ),
                  ),
                  if (turno.observacionApertura != null &&
                      turno.observacionApertura!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Obs. apertura: ${turno.observacionApertura}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color:
                            scheme.onPrimaryContainer.withValues(alpha: 0.92),
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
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
                  _filaResumen('Cambio inicial', turno.montoInicial),
                  const Divider(),
                  _filaResumen('Ventas en Efectivo', turno.totalEfectivoSistema,
                      color: colorEf),
                  const Divider(),
                  _filaResumen(
                      'Ventas por Transferencia', turno.totalTransferenciaSistema,
                      color: colorTr),
                  const Divider(),
                  _filaResumen('Ingresos manuales', turno.totalIngresos),
                  const Divider(),
                  _filaResumen('Retiros / Proveedores', -turno.totalRetiros,
                      color: scheme.error),
                  const Divider(),
                  _filaResumen('TOTAL VENDIDO TURNO', turno.totalVentasTurno,
                      negrita: true),
                ],
              ),
            ),
          ),
          if (puedeMovs) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _registrarMovimiento('INGRESO'),
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Ingreso Efectivo', maxLines: 1, softWrap: false),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _registrarMovimiento('RETIRO'),
                    icon: Icon(Icons.remove_circle_outline,
                        color: scheme.error, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Retiro / Pago',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(color: scheme.error)),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              onPressed: _abrirCierreTurno,
              icon: const Icon(Icons.logout),
              label: const Text(
                'Cerrar Sesión y Caja',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Movimientos de caja del turno',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          if (_movimientos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Sin ingresos ni retiros registrados en este turno.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          else
            for (final m in _movimientos)
              Card(
                child: ListTile(
                  leading: Icon(
                    m.tipo == 'INGRESO'
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                    color: m.tipo == 'INGRESO' ? colorEf : scheme.error,
                  ),
                  title: Text(m.motivo,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(Formatters.hora(m.fechaHora)),
                  trailing: Text(
                    '${m.tipo == 'INGRESO' ? '+' : '-'}${Formatters.pesos(m.monto)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: m.tipo == 'INGRESO' ? colorEf : scheme.error,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _filaResumen(String titulo, double valor,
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
