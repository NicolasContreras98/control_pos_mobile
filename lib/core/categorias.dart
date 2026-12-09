/// Lista única de categorías sugeridas. La usan Catálogo y Alta rápida.
const List<String> categoriasSugeridas = [
  'Bebidas',
  'Alcohólicas',
  'Lácteos y Refrigerados',
  'Panadería y Pastelería',
  'Golosinas y Snacks',
  'Despensa Seca',
  'Desayuno y Merienda',
  'Congelados',
  'Limpieza',
  'Higiene y Cuidado Personal',
  'Kiosco y Tabaco',
  'Mascotas',
  'General',
];

/// Une las categorías de la base con las sugeridas, sin repetir y ordenadas.
List<String> armarListaCategorias(Iterable<String> desdeBase, {String? actual}) {
  final todas = <String>{
    ...desdeBase.map((c) => c.trim()).where((c) => c.isNotEmpty && c != 'Todas'),
    ...categoriasSugeridas,
    if ((actual ?? '').trim().isNotEmpty) actual!.trim(),
  };
  return todas.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}