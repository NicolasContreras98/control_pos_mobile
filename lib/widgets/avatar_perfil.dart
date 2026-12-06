// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ResultadoFotoPerfil {
  final bool cambio;
  final String? ruta;

  const ResultadoFotoPerfil({required this.cambio, this.ruta});
}

class AvatarPerfil extends StatelessWidget {
  final String? fotoPath;
  final String? nombre;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const AvatarPerfil({
    super.key,
    this.fotoPath,
    this.nombre,
    this.radius = 24,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? scheme.primaryContainer;
    final fg = foregroundColor ?? scheme.onPrimaryContainer;

    final ruta = fotoPath?.trim();
    final tieneFoto =
        ruta != null && ruta.isNotEmpty && File(ruta).existsSync();

    if (tieneFoto) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: bg,
        backgroundImage: FileImage(File(ruta)),
      );
    }

    final limpio = nombre?.trim() ?? '';
    final inicial = limpio.isNotEmpty ? limpio[0].toUpperCase() : '';

    return CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      child: inicial.isNotEmpty
          ? Text(
              inicial,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.bold,
                fontSize: radius * 0.82,
              ),
            )
          : Icon(
              Icons.person,
              color: fg,
              size: radius * 1.15,
            ),
    );
  }
}

class FotoPerfilHelper {
  FotoPerfilHelper._();

  static Future<ResultadoFotoPerfil> seleccionarFoto(
    BuildContext context, {
    String? fotoActual,
  }) async {
    final tieneActual =
        fotoActual != null && fotoActual.trim().isNotEmpty;

    final opcion = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewPaddingOf(ctx).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Foto de Perfil',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto con cámara'),
              onTap: () => Navigator.pop(ctx, 'camara'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(ctx, 'galeria'),
            ),
            if (tieneActual)
              ListTile(
                leading: Icon(Icons.delete_outline,
                    color: Theme.of(ctx).colorScheme.error),
                title: Text(
                  'Quitar foto actual',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () => Navigator.pop(ctx, 'quitar'),
              ),
          ],
        ),
      ),
    );

    if (opcion == null) {
      return const ResultadoFotoPerfil(cambio: false);
    }

    if (opcion == 'quitar') {
      return const ResultadoFotoPerfil(cambio: true, ruta: null);
    }

    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(
      source: opcion == 'camara' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 85,
    );

    if (picked == null) {
      return const ResultadoFotoPerfil(cambio: false);
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final carpeta = Directory(p.join(docsDir.path, 'perfiles'));
    if (!await carpeta.exists()) {
      await carpeta.create(recursive: true);
    }

    final ext = p.extension(picked.path).isNotEmpty
        ? p.extension(picked.path)
        : '.jpg';
    final destino = p.join(
      carpeta.path,
      'perfil_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(picked.path).copy(destino);

    return ResultadoFotoPerfil(cambio: true, ruta: destino);
  }
}
