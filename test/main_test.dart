import 'package:flutter_test/flutter_test.dart';
import 'package:file_resolve/main.dart';

void main() {
  group('initial PDF path parsing', () {
    test('extracts a direct PDF path argument', () {
      final result = extractInitialPdfPath(['C:/temp/test.pdf']);
      expect(result, 'C:/temp/test.pdf');
    });

    test('extracts a --file= PDF path argument', () {
      final result = extractInitialPdfPath(['--file=C:/temp/test.pdf']);
      expect(result, 'C:/temp/test.pdf');
    });

    test('returns null for non-PDF arguments', () {
      final result = extractInitialPdfPath(['--foo=bar']);
      expect(result, isNull);
    });
  });
}
