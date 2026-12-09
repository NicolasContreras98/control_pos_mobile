import 'package:flutter/material.dart';

/// Chips de categorías compactos y colapsables.
/// Lo usan Alta rápida y el formulario de Catálogo.
class SelectorCategorias extends StatefulWidget {
  final List<String> categorias;
  final String seleccionada;
  final ValueChanged<String> onSeleccionar;
  final bool inicialmenteExpandido;

  const SelectorCategorias({
    super.key,
    required this.categorias,
    required this.seleccionada,
    required this.onSeleccionar,
    this.inicialmenteExpandido = false,
  });

  @override
  State<SelectorCategorias> createState() => _SelectorCategoriasState();
}

class _SelectorCategoriasState extends State<SelectorCategorias> {
  late bool _expandido = widget.inicialmenteExpandido;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sel = widget.seleccionada.trim().toLowerCase();
    // Colapsado: solo se ve la categoría elegida. Expandido: todas.
    final visibles = _expandido
        ? widget.categorias
        : widget.categorias.where((c) => c.toLowerCase() == sel).toList();

    final chips = Wrap(
      spacing: 4,
      runSpacing: 2,
      children: visibles
          .map(
            (c) => ChoiceChip(
              label: Text(c, style: const TextStyle(fontSize: 11.5)),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              selected: c.toLowerCase() == sel,
              onSelected: (_) => widget.onSeleccionar(c),
            ),
          )
          .toList(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Categorías',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            IconButton(
              tooltip: _expandido ? 'Ocultar categorías' : 'Ver categorías',
              visualDensity: VisualDensity.compact,
              iconSize: 20,
              onPressed: () => setState(() => _expandido = !_expandido),
              icon: Icon(_expandido ? Icons.expand_less : Icons.expand_more),
            ),
          ],
        ),
        if (visibles.isNotEmpty)
          _expandido
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 120),
                  child: SingleChildScrollView(child: chips),
                )
              : chips,
      ],
    );
  }
}