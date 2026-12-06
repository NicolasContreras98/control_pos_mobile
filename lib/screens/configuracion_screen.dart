// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/feedback_service.dart';
import '../providers/pos_provider.dart';

class ConfiguracionScreen extends StatelessWidget {
  const ConfiguracionScreen({super.key});


  String _formatearTiempoSuspension(int segundos) {
    if (segundos <= 0) return 'Nunca';
    if (segundos < 60) return '$segundos seg';
    final mins = segundos ~/ 60;
    final restoSeg = segundos % 60;
    if (restoSeg == 0) return '$mins min';
    return '$mins min $restoSeg s';
  }

  Future<void> _abrirSelectorColorPersonalizado(
    BuildContext context,
    PosProvider pos,
  ) async {
    HSVColor hsv = HSVColor.fromColor(Color(pos.accentColorValue));
    final hexCtrl = TextEditingController(
      text: pos.accentColorValue
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2)
          .toUpperCase(),
    );

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colorActual = hsv.toColor();
          final dialogScheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            title: const Text('Color de énfasis personalizado'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: colorActual,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: dialogScheme.outlineVariant),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '#${hexCtrl.text}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: ThemeData.estimateBrightnessForColor(colorActual) ==
                                Brightness.dark
                            ? Colors.white
                            : Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Tono (Matiz)',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Slider(
                    value: hsv.hue,
                    min: 0,
                    max: 360,
                    onChanged: (v) {
                      setDialogState(() {
                        hsv = hsv.withHue(v);
                        hexCtrl.text = hsv
                            .toColor()
                            .toARGB32()
                            .toRadixString(16)
                            .padLeft(8, '0')
                            .substring(2)
                            .toUpperCase();
                      });
                    },
                  ),
                  const Text('Saturación',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Slider(
                    value: hsv.saturation,
                    min: 0.1,
                    max: 1.0,
                    onChanged: (v) {
                      setDialogState(() {
                        hsv = hsv.withSaturation(v);
                        hexCtrl.text = hsv
                            .toColor()
                            .toARGB32()
                            .toRadixString(16)
                            .padLeft(8, '0')
                            .substring(2)
                            .toUpperCase();
                      });
                    },
                  ),
                  const Text('Intensidad / Brillo',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Slider(
                    value: hsv.value,
                    min: 0.25,
                    max: 0.95,
                    onChanged: (v) {
                      setDialogState(() {
                        hsv = hsv.withValue(v);
                        hexCtrl.text = hsv
                            .toColor()
                            .toARGB32()
                            .toRadixString(16)
                            .padLeft(8, '0')
                            .substring(2)
                            .toUpperCase();
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: hexCtrl,
                    maxLength: 6,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Código HEX (ej: 2E7D32)',
                      prefixText: '#',
                      counterText: '',
                    ),
                    onChanged: (txt) {
                      final limpio = txt.trim().replaceAll('#', '');
                      if (limpio.length == 6) {
                        final parsed = int.tryParse('FF$limpio', radix: 16);
                        if (parsed != null) {
                          setDialogState(() {
                            hsv = HSVColor.fromColor(Color(parsed));
                          });
                        }
                      }
                    },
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
                onPressed: () {
                  pos.setAccentColor(hsv.toColor());
                  Navigator.pop(ctx);
                },
                child: const Text('Aplicar color'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _abrirDialogoTiempoPersonalizado(
    BuildContext context,
    PosProvider pos,
  ) async {
    final inicialMin = pos.scannerAutoSleepSegundos > 0
        ? (pos.scannerAutoSleepSegundos / 60.0)
        : 3.0;
    final ctrl = TextEditingController(
      text: inicialMin == inicialMin.roundToDouble()
          ? inicialMin.toInt().toString()
          : inicialMin.toStringAsFixed(1),
    );
    String unidad = 'MIN'; // 'MIN' o 'SEG'
    String? error;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tiempo de suspensión personalizado'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Indicá cuánto tiempo sin actividad debe pasar antes de suspender la cámara (máximo 60 minutos).',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'MIN', label: Text('Minutos')),
                  ButtonSegment(value: 'SEG', label: Text('Segundos')),
                ],
                selected: {unidad},
                onSelectionChanged: (sel) {
                  setDialogState(() {
                    unidad = sel.first;
                    error = null;
                    ctrl.text = unidad == 'MIN' ? '5' : '45';
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: unidad == 'MIN'
                      ? 'Cantidad de minutos (ej: 5, 10, 15)'
                      : 'Cantidad de segundos (mín. 10)',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final limpio = ctrl.text.trim().replaceAll(',', '.');
                final valor = double.tryParse(limpio);
                if (valor == null || valor <= 0) {
                  setDialogState(
                      () => error = 'Ingresá un número válido mayor a 0.');
                  return;
                }
                final segundos = unidad == 'MIN'
                    ? (valor * 60).round()
                    : valor.round();

                if (segundos < 10) {
                  setDialogState(
                      () => error = 'El tiempo mínimo es de 10 segundos.');
                  return;
                }
                if (segundos > 3600) {
                  setDialogState(
                      () => error = 'El tiempo máximo es de 60 minutos.');
                  return;
                }

                pos.setScannerAutoSleepSegundos(segundos);
                Navigator.pop(ctx);
              },
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final scheme = Theme.of(context).colorScheme;

    if (!pos.puedeConfigurar) {
      return Scaffold(
        appBar: AppBar(title: const Text('Configuración')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 54, color: scheme.error),
                const SizedBox(height: 12),
                const Text(
                  'Acceso restringido',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tu rol (${pos.rolActual?.nombre ?? 'Operador'}) no tiene permisos para modificar la configuración de la aplicación.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final esAdminTotal = pos.puedeAdministrarPerfiles;
    final segundos = pos.scannerCooldownMs / 1000.0;
    const presetsSuspension = [30, 60, 120, 300, 600, 0];
    final esSuspensionPersonalizada =
        !presetsSuspension.contains(pos.scannerAutoSleepSegundos);

    final presetActual = AppTheme.accentPresets.cast<AccentPreset?>().firstWhere(
          (p) => p!.color.toARGB32() == pos.accentColorValue,
          orElse: () => null,
        );
    final colorActual = Color(pos.accentColorValue);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewPaddingOf(context).bottom + 24,
        ),
        children: [
          Text(
            'APARIENCIA',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Tema de la aplicación',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Elegí entre fondo claro, modo oscuro para turnos nocturnos o el tema del teléfono.',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Claro'),
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Oscuro'),
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('Sistema'),
                        icon: Icon(Icons.brightness_auto_outlined, size: 18),
                      ),
                    ],
                    selected: {pos.themeMode},
                    onSelectionChanged: (sel) => pos.setThemeMode(sel.first),
                  ),
                  const Divider(height: 28),
                  const Text(
                    'Color de énfasis',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Elegí el color principal para botones, pestañas activas y controles seleccionados.',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            await showModalBottomSheet<void>(
                              context: context,
                              useSafeArea: true,
                              isScrollControlled: true,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(20),
                                ),
                              ),
                              builder: (sheetCtx) {
                                final sheetScheme = Theme.of(sheetCtx).colorScheme;
                                return DraggableScrollableSheet(
                                  expand: false,
                                  initialChildSize: 0.65,
                                  minChildSize: 0.4,
                                  maxChildSize: 0.9,
                                  builder: (_, scrollCtrl) => Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(18, 12, 8, 6),
                                        child: Row(
                                          children: [
                                            const Expanded(
                                              child: Text(
                                                'Elegir color de énfasis',
                                                style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            TextButton.icon(
                                              onPressed: () => Navigator.pop(sheetCtx),
                                              icon: const Icon(Icons.close, size: 18),
                                              label: const Text('Cerrar'),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Divider(height: 1),
                                      Expanded(
                                        child: ListView(
                                          controller: scrollCtrl,
                                          padding: const EdgeInsets.symmetric(vertical: 6),
                                          children: [
                                            for (final preset in AppTheme.accentPresets)
                                              ListTile(
                                                leading: Container(
                                                  width: 26,
                                                  height: 26,
                                                  decoration: BoxDecoration(
                                                    color: preset.color,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: sheetScheme.outlineVariant,
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                ),
                                                title: Text(
                                                  preset.nombre,
                                                  style: TextStyle(
                                                    fontWeight: presetActual?.id == preset.id
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                  ),
                                                ),
                                                trailing: presetActual?.id == preset.id
                                                    ? Icon(Icons.check_circle, color: sheetScheme.primary)
                                                    : null,
                                                onTap: () {
                                                  pos.setAccentColor(preset.color);
                                                  Navigator.pop(sheetCtx);
                                                },
                                              ),
                                            const Divider(),
                                            ListTile(
                                              leading: Container(
                                                width: 26,
                                                height: 26,
                                                decoration: BoxDecoration(
                                                  color: presetActual == null
                                                      ? colorActual
                                                      : sheetScheme.primary,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: sheetScheme.outlineVariant,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.colorize,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              title: const Text(
                                                'Personalizado...',
                                                style: TextStyle(fontWeight: FontWeight.w700),
                                              ),
                                              subtitle: const Text('Elegir tono exacto o código HEX'),
                                              trailing: presetActual == null
                                                  ? Icon(Icons.check_circle, color: sheetScheme.primary)
                                                  : const Icon(Icons.chevron_right),
                                              onTap: () {
                                                Navigator.pop(sheetCtx);
                                                _abrirSelectorColorPersonalizado(context, pos);
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Seleccionar color',
                              suffixIcon: Icon(Icons.arrow_drop_down),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: colorActual,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    presetActual != null
                                        ? presetActual.nombre
                                        : 'Personalizado (#${pos.accentColorValue.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (presetActual == null) ...[
                        const SizedBox(width: 10),
                        IconButton.filledTonal(
                          tooltip: 'Ajustar color personalizado',
                          onPressed: () =>
                              _abrirSelectorColorPersonalizado(context, pos),
                          icon: const Icon(Icons.palette_outlined),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text(
                'AHORRO DE BATERÍA DE CÁMARA',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (!esAdminTotal) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Solo Administrador',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Suspender cámara tras inactividad',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _formatearTiempoSuspension(
                              pos.scannerAutoSleepSegundos),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Apaga el lente automáticamente si no se escanean productos para cuidar la batería y evitar que el teléfono se caliente.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final seg in presetsSuspension)
                        ChoiceChip(
                          label: Text(_formatearTiempoSuspension(seg)),
                          selected: pos.scannerAutoSleepSegundos == seg,
                          onSelected: esAdminTotal
                              ? (_) => pos.setScannerAutoSleepSegundos(seg)
                              : null,
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.tune, size: 16),
                        label: Text(
                          esSuspensionPersonalizada
                              ? 'Personalizado (${_formatearTiempoSuspension(pos.scannerAutoSleepSegundos)})'
                              : 'Personalizar...',
                        ),
                        backgroundColor: esSuspensionPersonalizada
                            ? scheme.secondaryContainer
                            : null,
                        onPressed: esAdminTotal
                            ? () =>
                                _abrirDialogoTiempoPersonalizado(context, pos)
                            : null,
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.sensors),
                    title:
                        const Text('Activar con sensor de proximidad o movimiento'),
                    subtitle: const Text(
                      'Despierta la cámara al pasar la mano cerca del borde superior (ideal en soporte) o al mover el teléfono',
                    ),
                    value: pos.scannerDespertarSensor,
                    onChanged:
                        (esAdminTotal && pos.scannerAutoSleepSegundos > 0)
                            ? pos.setScannerDespertarSensor
                            : null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ESCÁNER DE CÓDIGO DE BARRAS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Intervalo al mantener el mismo código enfocado',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${segundos.toStringAsFixed(1)} s',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Si dejás el código de barras enfocado frente a la cámara, sumará otra unidad cada este intervalo de tiempo.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Slider(
                    value: pos.scannerCooldownMs.toDouble().clamp(1500, 8000),
                    min: 1500,
                    max: 8000,
                    divisions: 13,
                    label: '${segundos.toStringAsFixed(1)} s',
                    onChanged: (v) => pos.setScannerCooldownMs(v.round()),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final preset in [2000, 3500, 5000, 7000])
                        ChoiceChip(
                          label: Text('${(preset / 1000).toStringAsFixed(1)} s'),
                          selected: pos.scannerCooldownMs == preset,
                          onSelected: (_) => pos.setScannerCooldownMs(preset),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.volume_up_outlined),
                    title: const Text('Sonido al escanear'),
                    subtitle: const Text('Reproduce un bip de caja al leer un código'),
                    value: pos.scannerSonido,
                    onChanged: pos.setScannerSonido,
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.point_of_sale),
                    title: const Text('Sonido al cobrar'),
                    subtitle: const Text(
                        'Reproduce un sonido de confirmación al completar una venta'),
                    value: pos.sonidoCobro,
                    onChanged: pos.setSonidoCobro,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.vibration),
                    title: const Text('Vibración al escanear'),
                    subtitle: const Text('Vibra el teléfono al detectar el producto'),
                    value: pos.scannerVibracion,
                    onChanged: pos.setScannerVibracion,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final estado = await FeedbackService.notificarEscaneo(
                        sonido: pos.scannerSonido,
                        vibracion: pos.scannerVibracion,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(estado),
                              duration: const Duration(seconds: 3),
                            ),
                          );
                      }
                    },
                    icon: const Icon(Icons.sensors),
                    label: const Text('Probar sonido y vibración'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
