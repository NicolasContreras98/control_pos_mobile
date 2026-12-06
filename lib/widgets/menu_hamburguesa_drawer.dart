// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/db_service.dart';

class MenuHamburguesaDrawer extends StatefulWidget {
  final VoidCallback? onImportacionCompletada;

  const MenuHamburguesaDrawer({
    super.key,
    this.onImportacionCompletada,
  });

  @override
  State<MenuHamburguesaDrawer> createState() => _MenuHamburguesaDrawerState();
}

class _MenuHamburguesaDrawerState extends State<MenuHamburguesaDrawer> {
  bool _importando = false;

  Future<void> _manejarImportarBaseDeDatos() async {
    if (_importando) return;
    setState(() => _importando = true);

    Navigator.of(context).pop();

    try {
      final mensaje = await DbService.instance.importarBaseDeDatosDesdeSelector();
      widget.onImportacionCompletada?.call();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mensaje),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al importar base de datos: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _importando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            const DrawerHeader(
              margin: EdgeInsets.zero,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.storefront_rounded, size: 36),
                    SizedBox(height: 8),
                    Text(
                      'Control POS',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('Menú principal'),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: const Text('Importar base de datos'),
              subtitle: const Text('Cualquier formato (.db, .sqlite, .json, .csv, etc.)'),
              onTap: _manejarImportarBaseDeDatos,
            ),
            const Divider(),
          ],
        ),
      ),
    );
  }
}