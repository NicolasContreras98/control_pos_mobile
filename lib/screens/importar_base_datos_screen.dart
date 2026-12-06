// ignore: deprecated_member_use
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/db_service.dart';
import '../providers/pos_provider.dart';

class ImportarBaseDatosScreen extends StatefulWidget {
  const ImportarBaseDatosScreen({super.key});

  @override
  State<ImportarBaseDatosScreen> createState() => _ImportarBaseDatosScreenState();
}

class _ImportarBaseDatosScreenState extends State<ImportarBaseDatosScreen> {
  bool _cargando = false;
  String? _archivoSeleccionado;
  String? _rutaArchivo;
  int? _tamanoBytes;
  String? _formatoDetectado;
  int? _registrosImportados;
  String? _estadoMensaje;
  bool _esError = false;
  bool _hayCambiosAplicados = false;

  String _detectarFormato(String nombreArchivo) {
    final lower = nombreArchivo.toLowerCase();
    if (lower.endsWith('.db') || lower.endsWith('.sqlite') || lower.endsWith('.sqlite3')) {
      return 'SQLite';
    }
    if (lower.endsWith('.json')) return 'JSON';
    if (lower.endsWith('.csv') || lower.endsWith('.txt')) return 'CSV / Texto';
    if (lower.endsWith('.sql')) return 'SQL';
    return 'Archivo genérico';
  }

  String _formatearTamano(int? bytes) {
    if (bytes == null || bytes <= 0) return 'Tamaño desconocido';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _seleccionarArchivo() async {
    if (_cargando) return;
    setState(() {
      _cargando = true;
      _esError = false;
      _estadoMensaje = null;
      _registrosImportados = null;
    });

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.any,
      );
      if (result.isEmpty) {
        if (!mounted) return;
        setState(() => _cargando = false);
        return;
      }

      final file = result.first;
      final path = file.path;
      int? size;
      if (path != null && path.trim().isNotEmpty && File(path).existsSync()) {
        size = await File(path).length();
      }

      if (!mounted) return;
      setState(() {
        _archivoSeleccionado = file.name;
        _rutaArchivo = path;
        _tamanoBytes = size;
        _formatoDetectado = _detectarFormato(file.name);
        _cargando = false;
        _estadoMensaje = 'Archivo listo. Tocá "Aplicar importación" para procesarlo.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _esError = true;
        _estadoMensaje = 'No se pudo abrir el selector de archivos: $e';
      });
    }
  }

  Future<void> _aplicarImportacion() async {
    if (_cargando) return;
    setState(() {
      _cargando = true;
      _esError = false;
    });

    try {
      String mensaje;
      int? cantidad;
      if (_rutaArchivo != null && _rutaArchivo!.trim().isNotEmpty) {
        cantidad = await DbService.instance.importarArchivoGenerico(_rutaArchivo!);
        mensaje = 'Se importaron $cantidad registros desde "${_archivoSeleccionado ?? _rutaArchivo}".';
      } else {
        mensaje = await DbService.instance.importarBaseDeDatosDesdeSelector();
      }

      if (!mounted) return;
      final pos = context.read<PosProvider>();
      try {
        await (pos as dynamic).cargarProductos();
      } catch (_) {
        try {
          await (pos as dynamic).cargarDatos();
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _cargando = false;
        _esError = false;
        _hayCambiosAplicados = true;
        _registrosImportados = cantidad;
        _estadoMensaje = mensaje;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _esError = true;
        _estadoMensaje = 'Error al aplicar la importación: $e';
      });
    }
  }

  void _limpiarSeleccion() {
    setState(() {
      _archivoSeleccionado = null;
      _rutaArchivo = null;
      _tamanoBytes = null;
      _formatoDetectado = null;
      _registrosImportados = null;
      _esError = false;
      _estadoMensaje = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tieneArchivo = _archivoSeleccionado != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Importar base de datos'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.storage_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Archivo a importar',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Elegí un archivo externo (.db, .sqlite, .json, .csv, .sql, etc.). Se crea un respaldo automático antes de importar.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _cargando ? null : _seleccionarArchivo,
                          icon: const Icon(Icons.folder_open_rounded),
                          label: Text(
                            tieneArchivo ? 'Cambiar archivo' : 'Seleccionar archivo',
                          ),
                        ),
                      ),
                      if (tieneArchivo) ...[
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: _cargando ? null : _limpiarSeleccion,
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Limpiar'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detalle del archivo seleccionado',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  if (!tieneArchivo)
                    Text(
                      'Todavía no seleccionaste ningún archivo externo.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    )
                  else ...[
                    _FilaInfo(etiqueta: 'Nombre', valor: _archivoSeleccionado!),
                    _FilaInfo(etiqueta: 'Formato', valor: _formatoDetectado ?? '—'),
                    _FilaInfo(etiqueta: 'Tamaño', valor: _formatearTamano(_tamanoBytes)),
                    if (_registrosImportados != null)
                      _FilaInfo(
                        etiqueta: 'Registros importados',
                        valor: '$_registrosImportados',
                      ),
                  ],
                  if (_estadoMensaje != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _esError
                            ? scheme.errorContainer
                            : scheme.secondaryContainer.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _estadoMensaje!,
                        style: TextStyle(
                          color: _esError
                              ? scheme.onErrorContainer
                              : scheme.onSecondaryContainer,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_cargando)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: CircularProgressIndicator(),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(_hayCambiosAplicados),
                    child: const Text('Volver'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: !tieneArchivo ? null : _aplicarImportacion,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('Aplicar importación'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _FilaInfo extends StatelessWidget {
  const _FilaInfo({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 155,
            child: Text(
              '$etiqueta:',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}