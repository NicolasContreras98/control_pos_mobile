import 'package:intl/intl.dart';

class Formatters {
  static final _numberFormat = NumberFormat('#,##0.00', 'es_AR');

  /// Devuelve formato con centavos: "$ 1.500,50"
  static String pesos(num valor) {
    return '\$ ${_numberFormat.format(valor)}';
  }

  /// Redondea a 2 decimales o al múltiplo elegido (1 = al peso, 50, 100)
  static double redondearPrecio(double valor, {int multiplo = 0}) {
    if (multiplo <= 0) {
      return double.parse(valor.toStringAsFixed(2));
    }
    if (multiplo == 1) return valor.roundToDouble();
    return ((valor / multiplo).round() * multiplo).toDouble();
  }

  static String hora(String isoFecha) {
    final dt = DateTime.tryParse(isoFecha);
    if (dt == null) return '--:--';
    return DateFormat('HH:mm').format(dt);
  }

  static String fechaHora(String isoFecha) {
    final dt = DateTime.tryParse(isoFecha);
    if (dt == null) return isoFecha;
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }
}