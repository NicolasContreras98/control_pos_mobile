// ignore: deprecated_member_use
import 'package:flutter/material.dart';

enum FieldStatus { neutral, invalidRed, validGreen }

class FieldValidationState {
  final FieldStatus status;
  final String? message;

  const FieldValidationState({
    required this.status,
    this.message,
  });

  bool get isValid => status == FieldStatus.validGreen;
  Color get color => isValid ? Colors.green.shade600 : Colors.red.shade600;
}

class FormRules {
  static FieldValidationState validateRequiredText({
    required String value,
    Set<String> existingNormalizedValues = const {},
    String emptyMessage = 'Campo obligatorio',
    String duplicateMessage = 'Ya existe un registro igual',
    String validMessage = 'OK',
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return FieldValidationState(status: FieldStatus.invalidRed, message: emptyMessage);
    }
    if (existingNormalizedValues.contains(trimmed.toLowerCase())) {
      return FieldValidationState(status: FieldStatus.invalidRed, message: duplicateMessage);
    }
    return FieldValidationState(status: FieldStatus.validGreen, message: validMessage);
  }

  static FieldValidationState validatePositivePrice({
    required String rawValue,
    bool forceInvalidInitially = false,
    String invalidMessage = 'Ingresá un monto mayor a 0',
    String validMessage = 'OK',
  }) {
    if (forceInvalidInitially) {
      return FieldValidationState(status: FieldStatus.invalidRed, message: invalidMessage);
    }
    final cleaned = rawValue.replaceAll('\$', '').replaceAll(' ', '').replaceAll(',', '.').trim();
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) {
      return FieldValidationState(status: FieldStatus.invalidRed, message: invalidMessage);
    }
    return FieldValidationState(status: FieldStatus.validGreen, message: validMessage);
  }

  static FieldValidationState validateNonNegativeInt({
    required String rawValue,
    bool forceInvalidInitially = false,
    String invalidMessage = 'Ingresá un número válido (0 o mayor)',
    String validMessage = 'OK',
  }) {
    if (forceInvalidInitially) {
      return FieldValidationState(status: FieldStatus.invalidRed, message: invalidMessage);
    }
    final parsed = int.tryParse(rawValue.trim());
    if (parsed == null || parsed < 0) {
      return FieldValidationState(status: FieldStatus.invalidRed, message: invalidMessage);
    }
    return FieldValidationState(status: FieldStatus.validGreen, message: validMessage);
  }
}

class ValidatedFieldBox extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final FieldValidationState validation;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final bool readOnly;
  final Widget? suffixIcon;

  const ValidatedFieldBox({
    super.key,
    required this.controller,
    required this.label,
    required this.validation,
    this.keyboardType,
    this.onChanged,
    this.readOnly = false,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    final isNeutral = validation.status == FieldStatus.neutral;
    final c = isNeutral ? Colors.grey.shade600 : validation.color;
    final borderColor = isNeutral ? Colors.grey.shade400 : c;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: c, fontWeight: FontWeight.w600),
        helperText: validation.message,
        helperMaxLines: 3,
        errorMaxLines: 3,
        helperStyle: TextStyle(color: c, fontWeight: FontWeight.w500),
        suffixIcon: suffixIcon ??
            (isNeutral
                ? null
                : Icon(
                    validation.isValid ? Icons.check_circle : Icons.error,
                    color: c,
                  )),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: borderColor, width: 1.8),
          borderRadius: BorderRadius.circular(10),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: c, width: 2.4),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
