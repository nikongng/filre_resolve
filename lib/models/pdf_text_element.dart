import 'package:flutter/material.dart';

class PdfTextElement {
  final String text;
  final Offset position;
  final double fontSize;

  PdfTextElement({
    required this.text,
    required this.position,
    this.fontSize = 16,
  });

  PdfTextElement copyWith({
    String? text,
    Offset? position,
  }) {
    return PdfTextElement(
      text: text ?? this.text,
      position: position ?? this.position,
      fontSize: fontSize,
    );
  }
}