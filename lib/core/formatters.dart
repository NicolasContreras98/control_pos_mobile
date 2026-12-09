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

  /// Separador de miles con punto: 1500 -> "1.500"; con decimales: 1500.5 -> "1.500,50"
  static String miles(num valor, {int decimales = 0}) {
    final negativo = valor < 0;
    final absVal = valor.abs();
    final fijo = decimales > 0
        ? absVal.toStringAsFixed(decimales)
        : absVal.round().toString();
    final partes = fijo.split('.');
    final entero = partes[0];
    final buf = StringBuffer();
    for (int i = 0; i < entero.length; i++) {
      if (i > 0 && (entero.length - i) % 3 == 0) buf.write('.');
      buf.write(entero[i]);
    }
    var res = buf.toString();
    if (decimales > 0 && partes.length > 1) res = '$res,${partes[1]}';
    return negativo ? '-$res' : res;
  }

  /// Formatea mientras se escribe, sin romper lo que el usuario tipea.
  static String inputMiles(String raw, {bool permitirDecimales = false}) {
    final s = raw.replaceAll(' ', '').trim();
    if (s.isEmpty) return '';
    if (!permitirDecimales) {
      final n = int.tryParse(s.replaceAll('.', ''));
      if (n == null) return raw;
      return miles(n);
    }
    String parteEntera = s;
    String? sepDecimal;
    String parteDecimal = '';
    final comaIdx = s.lastIndexOf(',');
    if (comaIdx != -1) {
      sepDecimal = ',';
      parteEntera = s.substring(0, comaIdx);
      parteDecimal = s.substring(comaIdx + 1).replaceAll(RegExp(r'[^0-9]'), '');
    } else {
      final partesPunto = s.split('.');
      if (partesPunto.length == 2 &&
          partesPunto.last.length <= 2 &&
          partesPunto.last.isNotEmpty) {
        sepDecimal = ',';
        parteEntera = partesPunto.first;
        parteDecimal = partesPunto.last.replaceAll(RegExp(r'[^0-9]'), '');
      }
    }
    final limpioEntero =
        parteEntera.replaceAll('.', '').replaceAll(RegExp(r'[^0-9]'), '');
    if (limpioEntero.isEmpty) return raw;
    final nEntero = int.tryParse(limpioEntero);
    final enteroFormateado = nEntero != null ? miles(nEntero) : limpioEntero;
    if (sepDecimal != null) return '$enteroFormateado,$parteDecimal';
    return enteroFormateado;
  }

  static int? parseEnteroMiles(String raw) {
    final limpio = raw.replaceAll('.', '').replaceAll(' ', '').trim();
    if (limpio.isEmpty) return null;
    return int.tryParse(limpio);
  }

  /// Lee precios en formato argentino: "1.500", "1.500,50", "1500,5" o "1500.5".
  static double? parseDecimal(String texto) {
    var limpio = texto.trim().replaceAll(' ', '');
    if (limpio.isEmpty) return null;
    if (limpio.contains(',') && limpio.contains('.')) {
      limpio = limpio.replaceAll('.', '').replaceAll(',', '.');
    } else if (limpio.contains(',')) {
      limpio = limpio.replaceAll(',', '.');
    } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(limpio)) {
      limpio = limpio.replaceAll('.', '');
    }
    return double.tryParse(limpio);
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