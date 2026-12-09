import '../core/db_service.dart';
import '../core/categorias.dart';
// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../core/feedback_service.dart';
import '../core/formatters.dart';
import '../widgets/selector_categorias.dart';
import '../core/form_validation.dart';
import '../models/modelos.dart';
import '../providers/pos_provider.dart';

class PosScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onOpenMenu;
  const PosScreen({
    super.key,
    required this.isActive,
    required this.onOpenMenu,
  });

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> with WidgetsBindingObserver {
  static const EventChannel _wakeSensorChannel =
      EventChannel('control_pos/wake_sensor');

  late final MobileScannerController _scannerController;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _inactivityTimer;
  StreamSubscription<dynamic>? _wakeSensorSub;

  bool _linternaActiva = false;
  bool _camaraPausadaPorModal = false;
  bool _camaraSuspendida = false;
  bool _apagadaManualmente = false;
  int _scannerKey = 0;
  bool _procesandoLectura = false;
  List<Producto> _resultadosBusqueda = [];
  final Map<String, DateTime> _cooldownCodigos = {};
  DateTime? _ultimoEscaneoGlobal;

  String? _candidatoDesconocido;
  int _lecturasCandidatoDesconocido = 0;
  DateTime? _primerAvistamientoDesconocido;

  int? _ultimoAutoSleepSeg;
  bool? _ultimoDespertarSensor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scannerController = MobileScannerController(
      autoStart: true,
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 350,
      facing: CameraFacing.back,
      torchEnabled: false,
      cameraResolution: const Size(640, 480),
      formats: const [
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
      ],
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reiniciarTemporizadorInactividad();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _inactivityTimer?.cancel();
      _detenerSensorDespertar();
      _scannerController.stop();
    } else if (state == AppLifecycleState.resumed) {
      if (widget.isActive && !_camaraPausadaPorModal && !_camaraSuspendida) {
        _scannerController.start();
        _reiniciarTemporizadorInactividad();
      } else if (widget.isActive && _camaraSuspendida) {
        _iniciarSensorDespertar();
      }
    }
  }

  @override
  void didUpdateWidget(covariant PosScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive && !_camaraPausadaPorModal) {
        if (_camaraSuspendida) {
          _iniciarSensorDespertar();
        } else {
          _scannerController.start();
          _reiniciarTemporizadorInactividad();
        }
      } else {
        _inactivityTimer?.cancel();
        _detenerSensorDespertar();
        _scannerController.stop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchDebounce?.cancel();
    _inactivityTimer?.cancel();
    _detenerSensorDespertar();
    _scannerController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _reiniciarTemporizadorInactividad() {
    _inactivityTimer?.cancel();
    if (!mounted) return;
    final timeoutSeg = context.read<PosProvider>().scannerAutoSleepSegundos;
    if (timeoutSeg <= 0 ||
        !widget.isActive ||
        _camaraPausadaPorModal ||
        _camaraSuspendida) {
      return;
    }

    _inactivityTimer = Timer(
      Duration(seconds: timeoutSeg),
      _suspenderCamaraPorInactividad,
    );
  }

  Future<void> _suspenderCamaraPorInactividad() =>
      _suspenderCamara(manual: false);

  Future<void> _apagarCamaraManual() {
    HapticFeedback.lightImpact();
    return _suspenderCamara(manual: true);
  }

  Future<void> _suspenderCamara({required bool manual}) async {
    if (!mounted ||
        !widget.isActive ||
        _camaraPausadaPorModal ||
        _camaraSuspendida) {
      return;
    }
    _inactivityTimer?.cancel();
    setState(() {
      _camaraSuspendida = true;
      _apagadaManualmente = manual;
      _linternaActiva = false;
    });
    await _scannerController.stop();
    if (!manual && mounted && _camaraSuspendida && widget.isActive) {
      _iniciarSensorDespertar();
    }
  }

  Future<void> _despertarCamara() async {
    await _detenerSensorDespertar();
    if (!mounted) return;
    setState(() {
      _camaraSuspendida = false;
      _apagadaManualmente = false;
      _scannerKey++;
    });
    if (widget.isActive && !_camaraPausadaPorModal) {
      try {
        await _scannerController.stop();
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 120));
      if (!mounted || !widget.isActive || _camaraPausadaPorModal) return;
      try {
        await _scannerController.start();
      } catch (_) {}
      _reiniciarTemporizadorInactividad();
    }
  }

  void _iniciarSensorDespertar() {
    _detenerSensorDespertar();
    if (!mounted ||
        !_camaraSuspendida ||
        _apagadaManualmente ||
        !widget.isActive) {
      return;
    }
    final usarSensor = context.read<PosProvider>().scannerDespertarSensor;
    if (!usarSensor) return;

    _wakeSensorSub = _wakeSensorChannel.receiveBroadcastStream().listen(
      (_) {
        if (mounted && _camaraSuspendida && widget.isActive) {
          _despertarCamara();
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _detenerSensorDespertar() async {
    final sub = _wakeSensorSub;
    _wakeSensorSub = null;
    await sub?.cancel();
  }

  void _sincronizarConfiguracionSuspension(PosProvider pos) {
    final seg = pos.scannerAutoSleepSegundos;
    final sensor = pos.scannerDespertarSensor;
    if (_ultimoAutoSleepSeg == seg && _ultimoDespertarSensor == sensor) return;
    _ultimoAutoSleepSeg = seg;
    _ultimoDespertarSensor = sensor;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (seg <= 0 && _camaraSuspendida) {
        _despertarCamara();
      } else if (_camaraSuspendida) {
        if (sensor) {
          _iniciarSensorDespertar();
        } else {
          _detenerSensorDespertar();
        }
      } else {
        _reiniciarTemporizadorInactividad();
      }
    });
  }

  double? _parseDecimal(String texto) => Formatters.parseDecimal(texto);

  bool _esCodigoValido(String codigo) {
    if (!RegExp(r'^\d{8,13}$').hasMatch(codigo)) return false;

    if (codigo.length == 13 || codigo.length == 12) {
      final ean13 = codigo.padLeft(13, '0');
      int suma = 0;
      for (int i = 0; i < 12; i++) {
        final digito = int.parse(ean13[i]);
        suma += i.isEven ? digito : digito * 3;
      }
      final esperado = (10 - (suma % 10)) % 10;
      return esperado == int.parse(ean13[12]);
    }

    if (codigo.length == 8 &&
        !codigo.startsWith('0') &&
        !codigo.startsWith('1')) {
      int suma = 0;
      for (int i = 0; i < 7; i++) {
        final digito = int.parse(codigo[i]);
        suma += i.isEven ? digito * 3 : digito;
      }
      final esperado = (10 - (suma % 10)) % 10;
      return esperado == int.parse(codigo[7]);
    }

    return true;
  }

  void _limpiarCandidatoDesconocido() {
    _candidatoDesconocido = null;
    _lecturasCandidatoDesconocido = 0;
    _primerAvistamientoDesconocido = null;
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_camaraPausadaPorModal ||
        _camaraSuspendida ||
        !widget.isActive ||
        _procesandoLectura) {
      return;
    }

    String? codigo;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty && _esCodigoValido(raw)) {
        codigo = raw;
        break;
      }
    }
    if (codigo == null) return;

    _reiniciarTemporizadorInactividad();

    final pos = context.read<PosProvider>();
    final ahora = DateTime.now();
    final cooldownMismoProductoMs = pos.scannerCooldownMs;
    const pausaEntreProductosMs = 900;

    final ultimo = _cooldownCodigos[codigo];
    if (ultimo != null &&
        ahora.difference(ultimo).inMilliseconds < cooldownMismoProductoMs) {
      _limpiarCandidatoDesconocido();
      return;
    }

    if (_ultimoEscaneoGlobal != null &&
        ahora.difference(_ultimoEscaneoGlobal!).inMilliseconds <
            pausaEntreProductosMs) {
      return;
    }

    _procesandoLectura = true;

    try {
      final messenger = ScaffoldMessenger.of(context);
      final producto = await pos.buscarPorCodigo(codigo);

      if (!mounted) return;

      if (producto != null && !producto.activo) {
        _limpiarCandidatoDesconocido();
        _ultimoEscaneoGlobal = DateTime.now();
        _cooldownCodigos[codigo] = DateTime.now();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '${producto.nombre} está desactivado. Reactivalo desde el catálogo.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        return;
      }

      if (producto != null) {
        _limpiarCandidatoDesconocido();
        final marcaFinal = DateTime.now();
        _ultimoEscaneoGlobal = marcaFinal;
        _cooldownCodigos[codigo] = marcaFinal;

        FeedbackService.notificarEscaneo(
          sonido: pos.scannerSonido,
          vibracion: pos.scannerVibracion,
        );

        pos.agregarProducto(producto);
        _reiniciarTemporizadorInactividad();

        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '+1 ${producto.nombre} (${Formatters.pesos(producto.precioVenta)})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              duration: const Duration(milliseconds: 900),
              behavior: SnackBarBehavior.floating,
            ),
          );
      } else {
        final dentroDeVentana = _candidatoDesconocido == codigo &&
            _primerAvistamientoDesconocido != null &&
            ahora.difference(_primerAvistamientoDesconocido!).inMilliseconds <=
                1800;

        if (dentroDeVentana) {
          _lecturasCandidatoDesconocido += 1;
        } else {
          _candidatoDesconocido = codigo;
          _lecturasCandidatoDesconocido = 1;
          _primerAvistamientoDesconocido = ahora;
        }

        if (_lecturasCandidatoDesconocido < 3) {
          return;
        }

        _limpiarCandidatoDesconocido();
        _ultimoEscaneoGlobal = ahora;
        _cooldownCodigos[codigo] = ahora;

        FeedbackService.notificarEscaneo(
          sonido: pos.scannerSonido,
          vibracion: pos.scannerVibracion,
        );

        final candidatos = await DbService.instance.buscarProductos(query: codigo);
        Producto? inactivoExistente;
        for (final cand in candidatos) {
          if ((cand.codigoBarras ?? '').trim().toLowerCase() == codigo.trim().toLowerCase() && !cand.activo) {
            inactivoExistente = cand;
            break;
          }
        }
        if (inactivoExistente != null && inactivoExistente.id != null) {
          await DbService.instance.database.then((db) => db.update(
            'productos',
            {'activo': 1, 'desactivado_por_stock': 0},
            where: 'id = ?',
            whereArgs: [inactivoExistente!.id],
          ));
          inactivoExistente = inactivoExistente.copyWith(activo: true);
        }
        await _mostrarDialogoAltaRapida(codigo, productoInactivo: inactivoExistente);
        final marcaFinal = DateTime.now();
        _ultimoEscaneoGlobal = marcaFinal;
        _cooldownCodigos[codigo] = marcaFinal;
      }
    } finally {
      _procesandoLectura = false;
    }
  }

  Future<void> _mostrarDialogoAltaRapida(String codigo, {Producto? productoInactivo}) async {
    _inactivityTimer?.cancel();
    setState(() => _camaraPausadaPorModal = true);
    await _scannerController.stop();

    if (!mounted) return;
    final categoriasBase = await DbService.instance.obtenerCategorias();
    if (!mounted) return;

    final nombreCtrl = TextEditingController(text: productoInactivo?.nombre ?? '');
    final costoCtrl = TextEditingController(text: (productoInactivo != null && productoInactivo.precioCosto > 0) ? Formatters.miles(productoInactivo.precioCosto, decimales: productoInactivo.precioCosto.truncateToDouble() == productoInactivo.precioCosto ? 0 : 2) : '0');
    final ventaCtrl = TextEditingController(text: (productoInactivo != null && productoInactivo.precioVenta > 0) ? Formatters.miles(productoInactivo.precioVenta, decimales: productoInactivo.precioVenta.truncateToDouble() == productoInactivo.precioVenta ? 0 : 2) : '0');
    final stockCtrl = TextEditingController(text: (productoInactivo != null && productoInactivo.stockActual > 0) ? Formatters.miles(productoInactivo.stockActual) : '0');
    final minCtrl = TextEditingController(text: Formatters.miles(productoInactivo?.stockMinimo ?? 0));
    final catCtrl = TextEditingController(text: productoInactivo?.categoria ?? 'General');
    bool esRapido = false;
    bool ventaEditadaManual = false;
    String? errorMsg;

    final todasCategorias = armarListaCategorias(categoriasBase);

    // Mismo formato que en Catálogo: separador de miles mientras se escribe.
    void formatearCampo(TextEditingController c, {bool permitirDecimales = false}) {
      final fmt = Formatters.inputMiles(c.text, permitirDecimales: permitirDecimales);
      if (fmt != c.text) {
        c.value = TextEditingValue(
          text: fmt,
          selection: TextSelection.collapsed(offset: fmt.length),
        );
      }
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final costo = _parseDecimal(costoCtrl.text) ?? 0;
          final venta = _parseDecimal(ventaCtrl.text) ?? 0;
          final gananciaUnit = venta - costo;

          final nombreVal = FormRules.validateRequiredText(
            value: nombreCtrl.text,
            emptyMessage: 'El nombre es obligatorio',
            validMessage: 'Nombre válido',
          );
          final ventaParsed = _parseDecimal(ventaCtrl.text);
          final ventaVal = FormRules.validatePositivePrice(
            rawValue: ventaParsed?.toString() ?? '',
            forceInvalidInitially: ventaCtrl.text.trim().isEmpty,
            invalidMessage: 'Ingresá un precio de venta mayor a 0',
            validMessage: 'Precio de venta válido',
          );
          final stockParsed = Formatters.parseEnteroMiles(stockCtrl.text);
          final stockVal = (stockParsed != null && stockParsed >= 1)
              ? const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Stock inicial válido',
                )
              : const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Con 0 queda desactivado',
                );
          final costoVal = costo > 0
              ? const FieldValidationState(
                  status: FieldStatus.validGreen,
                  message: 'Precio de costo válido',
                )
              : const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Ingresá un costo mayor a 0',
                );
          final minParsed = Formatters.parseEnteroMiles(minCtrl.text) ?? 0;
          final minVal = minParsed <= 0
              ? const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Ingresá un mínimo mayor a 0',
                )
              : (stockParsed != null && minParsed > stockParsed)
                  ? const FieldValidationState(
                      status: FieldStatus.invalidRed,
                      message: 'No puede superar al stock inicial',
                    )
                  : const FieldValidationState(
                      status: FieldStatus.validGreen,
                      message: 'Stock mínimo válido',
                    );
          final stockOk = stockParsed != null && stockParsed > 0 && stockParsed >= minParsed;
          final stockValEfectivo = !stockOk
              ? const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Debe ser > 0 y >= mínimo',
                )
              : stockVal;
          final ventaMayorCosto = venta > costo;
          final ventaValEfectivo = (venta > 0 && !ventaMayorCosto)
              ? const FieldValidationState(
                  status: FieldStatus.invalidRed,
                  message: 'Debe ser mayor al costo',
                )
              : ventaVal;
          final puedeGuardar = nombreVal.isValid &&
              costoVal.isValid &&
              ventaValEfectivo.isValid &&
              stockValEfectivo.isValid &&
              minVal.isValid &&
              ventaMayorCosto &&
              stockOk;
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            title: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Volver',
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
                const Expanded(child: Text('Producto nuevo')),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Código: $codigo',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ValidatedFieldBox(
                    controller: nombreCtrl,
                    label: 'Nombre del producto *',
                    validation: nombreVal,
                    onChanged: (_) => setDialogState(() => errorMsg = null),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ValidatedFieldBox(
                          controller: costoCtrl,
                          label: 'Precio Costo (\$) *',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validation: costoVal,
                          onChanged: (_) {
                            formatearCampo(costoCtrl, permitirDecimales: true);
                            final costoNum = _parseDecimal(costoCtrl.text);
                            if (!ventaEditadaManual && costoNum != null && costoNum > 0) {
                              final sugerida = (costoNum * 1.30).round();
                              ventaCtrl.text = Formatters.miles(sugerida);
                            }
                            setDialogState(() => errorMsg = null);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ValidatedFieldBox(
                          controller: ventaCtrl,
                          label: 'Precio Venta (\$) *',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validation: ventaValEfectivo,
                          onChanged: (_) {
                            ventaEditadaManual = true;
                            formatearCampo(ventaCtrl, permitirDecimales: true);
                            setDialogState(() => errorMsg = null);
                          },
                        ),
                      ),
                    ],
                  ),
                  if (venta > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Ganancia por unidad: ${Formatters.pesos(gananciaUnit)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: gananciaUnit >= 0
                            ? Theme.of(ctx).colorScheme.primary
                            : Theme.of(ctx).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ValidatedFieldBox(
                          controller: stockCtrl,
                          label: 'Stock inicial *',
                          validation: stockValEfectivo,
                          keyboardType: TextInputType.number,
                          onChanged: (_) {
                            formatearCampo(stockCtrl);
                            setDialogState(() => errorMsg = null);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ValidatedFieldBox(
                          controller: minCtrl,
                          label: 'Stock mínimo *',
                          keyboardType: TextInputType.number,
                          validation: minVal,
                          onChanged: (_) {
                            formatearCampo(minCtrl);
                            setDialogState(() => errorMsg = null);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: catCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Rubro / Categoría',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectorCategorias(
                    categorias: todasCategorias,
                    seleccionada: catCtrl.text,
                    onSeleccionar: (c) => setDialogState(() => catCtrl.text = c),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: esRapido,
                    onChanged: (v) =>
                        setDialogState(() => esRapido = v ?? false),
                    title: const Text(
                      'Mostrar en accesos rápidos',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  if ((venta > 0 && venta <= costo) || ((Formatters.parseEnteroMiles(stockCtrl.text) ?? 0) < (Formatters.parseEnteroMiles(minCtrl.text) ?? 0))) ...[
                    const SizedBox(height: 6),
                    Text(
                      (venta > 0 && venta <= costo)
                          ? 'El precio de venta debe ser mayor al costo.'
                          : 'El stock no puede ser menor al mínimo.',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (errorMsg != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      errorMsg!,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: puedeGuardar
                    ? () async {
                        final nombre = nombreCtrl.text.trim();
                        final precioVenta = _parseDecimal(ventaCtrl.text);
                        if (nombre.isEmpty ||
                            precioVenta == null ||
                            precioVenta <= 0) {
                          return;
                        }
                        final precioCosto = _parseDecimal(costoCtrl.text) ?? 0;
                        final stockActual =
                            Formatters.parseEnteroMiles(stockCtrl.text) ?? 0;
                        final stockMinimo =
                            Formatters.parseEnteroMiles(minCtrl.text) ?? 3;
                        final categoria = catCtrl.text.trim().isEmpty
                            ? 'General'
                            : catCtrl.text.trim();

                        await context.read<PosProvider>().crearProductoRapido(
                              Producto(
                                codigoBarras: codigo,
                                nombre: nombre,
                                categoria: categoria,
                                precioCosto: precioCosto,
                                precioVenta: precioVenta,
                                stockActual: stockActual,
                                stockMinimo: stockMinimo,
                                esAccesoRapido: esRapido,
                              ),
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    : null,
                child: const Text('Guardar y Sumar'),
              ),
            ],
          );
        },
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), () {
      nombreCtrl.dispose();
      costoCtrl.dispose();
      ventaCtrl.dispose();
      stockCtrl.dispose();
      minCtrl.dispose();
      catCtrl.dispose();
    });

    if (mounted) {
      setState(() {
        _camaraPausadaPorModal = false;
        _camaraSuspendida = false;
        _apagadaManualmente = false;
      });
      await _detenerSensorDespertar();
      if (widget.isActive) {
        await _scannerController.start();
        _reiniciarTemporizadorInactividad();
      }
    }
  }
  Future<void> _abrirModalCobro() async {
    final pos = context.read<PosProvider>();
    if (pos.carrito.isEmpty) return;

    _inactivityTimer?.cancel();
    await _detenerSensorDespertar();
    setState(() => _camaraPausadaPorModal = true);
    await _scannerController.stop();

    if (!mounted) return;
    final total = pos.totalCarrito;
    String metodo = 'EFECTIVO';
    final pagaConCtrl = TextEditingController(text: total.toStringAsFixed(2));
    final mixtoEfectivoCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final pagaCon = _parseDecimal(pagaConCtrl.text) ?? total;
                        final mixtoEf = _parseDecimal(mixtoEfectivoCtrl.text) ?? 0.0;
            
            final parsedPaga = _parseDecimal(pagaConCtrl.text);
            final pagaVal = parsedPaga != null && parsedPaga >= total
                ? const FieldValidationState(
                    status: FieldStatus.validGreen,
                    message: 'Pago suficiente',
                  )
                : const FieldValidationState(
                    status: FieldStatus.invalidRed,
                    message: 'El monto debe ser igual o mayor al total',
                  );

            final parsedMixto = _parseDecimal(mixtoEfectivoCtrl.text);
            final mixtoVal = parsedMixto != null &&
                    parsedMixto > 0 &&
                    parsedMixto < total
                ? const FieldValidationState(
                    status: FieldStatus.validGreen,
                    message: 'Monto parcial válido',
                  )
                : const FieldValidationState(
                    status: FieldStatus.invalidRed,
                    message: 'Ingresá un monto mayor a 0 y menor al total',
                  );

            final puedeConfirmarCobro = metodo == 'TRANSFERENCIA' ||
                (metodo == 'EFECTIVO' && pagaVal.isValid) ||
                (metodo == 'MIXTO' && mixtoVal.isValid);

            final vueltoActual = (pagaCon - total) > 0 ? (pagaCon - total) : 0.0;
            final mixtoTrActual = (total - mixtoEf) > 0 ? (total - mixtoEf) : 0.0;

            final tecladoBottom = MediaQuery.viewInsetsOf(ctx).bottom;
            final barraSistemaBottom = MediaQuery.viewPaddingOf(ctx).bottom;
            final margenInferior =
                (tecladoBottom > 0 ? tecladoBottom : barraSistemaBottom) + 20;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: margenInferior,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total a cobrar',
                        style: TextStyle(fontSize: 18),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.pesos(total),
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Theme.of(ctx).colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 6),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: 'EFECTIVO',
                        label: Text('Efectivo', maxLines: 1, softWrap: false),
                        icon: Icon(Icons.payments_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: 'TRANSFERENCIA',
                        label: Text(
                          'Transferencia',
                          maxLines: 1,
                          softWrap: false,
                        ),
                        icon: Icon(Icons.account_balance_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: 'MIXTO',
                        label: Text('Mixto', maxLines: 1, softWrap: false),
                        icon: Icon(Icons.call_split, size: 18),
                      ),
                    ],
                    selected: {metodo},
                    onSelectionChanged: (sel) {
                      setModalState(() => metodo = sel.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  if (metodo == 'EFECTIVO') ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Justo'),
                          onPressed: () => setModalState(
                            () => pagaConCtrl.text = total.toStringAsFixed(2),
                          ),
                        ),
                        for (final billete in [2000, 5000, 10000, 20000])
                          if (billete >= total)
                            ActionChip(
                              label: Text('\$ $billete'),
                              onPressed: () => setModalState(
                                () => pagaConCtrl.text = billete.toString(),
                              ),
                            ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ValidatedFieldBox(
                      controller: pagaConCtrl,
                      label: 'Cliente paga con (\$)',
                      validation: pagaVal,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setModalState(() {}),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade400),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Vuelto a entregar:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            Formatters.pesos(vueltoActual),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (metodo == 'MIXTO') ...[
                    ValidatedFieldBox(
                      controller: mixtoEfectivoCtrl,
                      label: 'Monto en Efectivo (\$)',
                      validation: mixtoVal,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setModalState(() {}),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Resto por Transferencia: ${Formatters.pesos(mixtoTrActual)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: puedeConfirmarCobro
                          ? () async {
                              double ef = 0;
                              double tr = 0;
                              if (metodo == 'EFECTIVO') {
                                ef = total;
                              } else if (metodo == 'TRANSFERENCIA') {
                                tr = total;
                              } else {
                                ef = mixtoEf.clamp(0, total);
                                tr = total - ef;
                              }

                              await pos.finalizarVenta(
                                metodoPago: metodo,
                                montoEfectivo: ef,
                                montoTransferencia: tr,
                              );
                              if (pos.sonidoCobro) {
                                FeedbackService.notificarCobro(sonido: true);
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            }
                          : null,
                      icon: const Icon(Icons.check_circle, size: 26),
                      label: const Text(
                        'CONFIRMAR VENTA',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (mounted) {
      setState(() {
        _camaraPausadaPorModal = false;
        _camaraSuspendida = false;
        _apagadaManualmente = false;
      });
      if (widget.isActive) {
        await _scannerController.start();
        _reiniciarTemporizadorInactividad();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    _sincronizarConfiguracionSuspension(pos);

    final scheme = Theme.of(context).colorScheme;
    final esHorizontal =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final alturaCamara =
        (MediaQuery.sizeOf(context).height * 0.27).clamp(150.0, 240.0);

    final visorScanner = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_camaraSuspendida && widget.isActive)
            MobileScanner(
              key: ValueKey('scanner_$_scannerKey'),
              controller: _scannerController,
              onDetect: _onDetect,
            ),
          if (_camaraSuspendida)
            Material(
              color: const Color(0xFF141915),
              child: InkWell(
                onTap: _despertarCamara,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final maxW =
                        (constraints.maxWidth - 32).clamp(120.0, 480.0);
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 42, 16, 58),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: maxW,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.videocam_off_outlined,
                                    color: Colors.redAccent.shade100,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _apagadaManualmente
                                      ? 'Cámara desactivada'
                                      : 'Cámara en reposo',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _apagadaManualmente
                                      ? 'Tocá el botón rojo inferior o este recuadro para iniciar'
                                      : (pos.scannerDespertarSensor
                                          ? 'Tocá acá o pasá la mano cerca del borde superior para activar'
                                          : 'Tocá en cualquier parte de este recuadro para activar'),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            )
          else ...[
            IgnorePointer(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 44, 24, 58),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 315,
                      maxHeight: 116,
                    ),
                    child: Container(
                      width: double.infinity,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Color.lerp(
                            scheme.primary,
                            Colors.white,
                            0.35,
                          )!
                              .withValues(alpha: 0.92),
                          width: 3,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 58,
              right: 58,
              child: IgnorePointer(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Apuntá al código de barras',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  tooltip: _linternaActiva
                      ? 'Apagar linterna'
                      : 'Encender linterna',
                  icon: Icon(
                    _linternaActiva ? Icons.flash_on : Icons.flash_off,
                    color: _linternaActiva ? Colors.amber : Colors.white,
                  ),
                  onPressed: () async {
                    _reiniciarTemporizadorInactividad();
                    try {
                      await _scannerController.toggleTorch();
                      setState(() => _linternaActiva = !_linternaActiva);
                    } catch (_) {}
                  },
                ),
              ),
            ),
          ],
          Positioned(
            top: 8,
            left: 8,
            child: CircleAvatar(
              backgroundColor: Colors.black54,
              child: IconButton(
                tooltip: 'Menú',
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: widget.onOpenMenu,
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 16,
            right: 16,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Material(
                  color: _camaraSuspendida
                      ? const Color(0xFFC62828)
                      : const Color(0xFF2E7D32),
                  elevation: 4,
                  borderRadius: BorderRadius.circular(28),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: _camaraSuspendida
                        ? _despertarCamara
                        : _apagarCamaraManual,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: _camaraSuspendida
                              ? Colors.redAccent.shade100.withValues(alpha: 0.8)
                              : Colors.greenAccent.withValues(alpha: 0.8),
                          width: 1.6,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _camaraSuspendida
                                ? Icons.videocam_off
                                : Icons.videocam,
                            color: Colors.white,
                            size: 25,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            _camaraSuspendida
                                ? 'Cámara apagada'
                                : 'Cámara activa',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final buscadorWidget = Padding(
      padding: EdgeInsets.fromLTRB(
        10,
        esHorizontal ? 6 : 8,
        10,
        4,
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Buscar producto por nombre...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchDebounce?.cancel();
                    _searchController.clear();
                    setState(() => _resultadosBusqueda = []);
                  },
                )
              : null,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onChanged: (txt) {
          _reiniciarTemporizadorInactividad();
          _searchDebounce?.cancel();
          if (txt.trim().isEmpty) {
            setState(() => _resultadosBusqueda = []);
            return;
          }
          _searchDebounce =
              Timer(const Duration(milliseconds: 220), () async {
            final res = await pos.buscarPorTexto(txt);
            if (mounted) setState(() => _resultadosBusqueda = res);
          });
        },
      ),
    );

    Widget resultadosOAccesosWidget() {
      if (_resultadosBusqueda.isNotEmpty) {
        return Container(
          constraints: BoxConstraints(maxHeight: esHorizontal ? 84 : 140),
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: _resultadosBusqueda.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final p = _resultadosBusqueda[i];
              return ListTile(
                dense: true,
                title: Text(
                  p.nombre,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: Text(
                  Formatters.pesos(p.precioVenta),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  _reiniciarTemporizadorInactividad();
                  pos.agregarProducto(p);
                  _searchController.clear();
                  setState(() => _resultadosBusqueda = []);
                  FocusScope.of(context).unfocus();
                },
              );
            },
          ),
        );
      }

      if (pos.accesosRapidos.isEmpty) {
        return const SizedBox.shrink();
      }

      Widget buildChip(Producto p) {
        return ActionChip(
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          avatar: const Icon(Icons.bolt, size: 15),
          label: Text(p.nombre),
          onPressed: () {
            _reiniciarTemporizadorInactividad();
            HapticFeedback.lightImpact();
            pos.agregarProducto(p);
          },
        );
      }

      if (esHorizontal) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < pos.accesosRapidos.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                buildChip(pos.accesosRapidos[i]),
              ],
            ],
          ),
        );
      }

      final fila1 = <Producto>[];
      final fila2 = <Producto>[];
      for (int i = 0; i < pos.accesosRapidos.length; i++) {
        if (i.isEven) {
          fila1.add(pos.accesosRapidos[i]);
        } else {
          fila2.add(pos.accesosRapidos[i]);
        }
      }

      Row buildRow(List<Producto> items) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              buildChip(items[i]),
            ],
          ],
        );
      }

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            buildRow(fila1),
            if (fila2.isNotEmpty) ...[
              const SizedBox(height: 6),
              buildRow(fila2),
            ],
          ],
        ),
      );
    }

    final carritoWidget = pos.carrito.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Escaneá un producto o tocá un acceso rápido',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
              ),
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            itemCount: pos.carrito.length,
            itemBuilder: (_, index) {
              final item = pos.carrito[index];
              return Dismissible(
                key: ValueKey('${item.producto.nombre}_$index'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: Colors.red.shade600,
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                onDismissed: (_) {
                  _reiniciarTemporizadorInactividad();
                  pos.eliminarItem(index);
                },
                child: Card(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.producto.nombre,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${Formatters.pesos(item.precioUnitario)} c/u',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () {
                            _reiniciarTemporizadorInactividad();
                            pos.cambiarCantidad(index, -1);
                          },
                        ),
                        Text(
                          '${item.cantidad}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () {
                            _reiniciarTemporizadorInactividad();
                            pos.cambiarCantidad(index, 1);
                          },
                        ),
                        Flexible(
                            flex: 0,
                            child: Text(
                              Formatters.pesos(item.subtotal),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );

    final barraCobroWidget = Container(
      padding: EdgeInsets.all(esHorizontal ? 8 : 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (pos.carrito.isNotEmpty)
            IconButton.outlined(
              tooltip: 'Vaciar carrito',
              onPressed: () {
                _reiniciarTemporizadorInactividad();
                pos.vaciarCarrito();
              },
              icon: const Icon(Icons.delete_sweep, color: Colors.red),
            ),
          if (pos.carrito.isNotEmpty) const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: esHorizontal ? 60 : 66,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: pos.carrito.isEmpty ? null : _abrirModalCobro,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'COBRAR (${pos.cantidadTotalItems})',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Formatters.pesos(pos.totalCarrito),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: esHorizontal ? 18 : 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (esHorizontal) {
      return Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              children: [
                Expanded(child: visorScanner),
                buscadorWidget,
                resultadosOAccesosWidget(),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            flex: 6,
            child: Column(
              children: [
                Expanded(child: carritoWidget),
                barraCobroWidget,
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        SizedBox(
          height: alturaCamara,
          width: double.infinity,
          child: visorScanner,
        ),
        buscadorWidget,
        resultadosOAccesosWidget(),
        const Divider(height: 8),
        Expanded(child: carritoWidget),
        barraCobroWidget,
      ],
    );
  }
}
