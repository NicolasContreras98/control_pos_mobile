// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class PaginadorBar extends StatelessWidget {
  final int paginaActual;
  final int totalItems;
  final int itemsPorPagina;
  final ValueChanged<int> onCambiarPagina;

  const PaginadorBar({
    super.key,
    required this.paginaActual,
    required this.totalItems,
    required this.itemsPorPagina,
    required this.onCambiarPagina,
  });

  @override
  Widget build(BuildContext context) {
    if (totalItems <= itemsPorPagina) return const SizedBox.shrink();

    final totalPaginas = (totalItems / itemsPorPagina).ceil();
    final pagSegura = paginaActual.clamp(0, totalPaginas - 1);
    final desde = pagSegura * itemsPorPagina + 1;
    final hasta = ((pagSegura + 1) * itemsPorPagina).clamp(1, totalItems);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Mostrando $desde-$hasta de $totalItems',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.outlined(
                visualDensity: VisualDensity.compact,
                tooltip: 'Página anterior',
                onPressed: pagSegura > 0
                    ? () => onCambiarPagina(pagSegura - 1)
                    : null,
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'Pág. ${pagSegura + 1} / $totalPaginas',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              IconButton.outlined(
                visualDensity: VisualDensity.compact,
                tooltip: 'Página siguiente',
                onPressed: pagSegura < totalPaginas - 1
                    ? () => onCambiarPagina(pagSegura + 1)
                    : null,
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
