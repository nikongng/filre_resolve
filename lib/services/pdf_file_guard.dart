import 'dart:io';

class PdfFileGuard {
  static const int maxInMemoryBytes = 64 * 1024 * 1024;

  static Future<void> ensureReadable(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const FileSystemException('Fichier PDF introuvable');
    }

    final size = await file.length();
    if (size > maxInMemoryBytes) {
      throw FileSystemException(
        'PDF trop volumineux pour cette opération (${(size / 1024 / 1024).toStringAsFixed(1)} Mo). '
        'La limite est de ${(maxInMemoryBytes / 1024 / 1024).toStringAsFixed(0)} Mo.',
        filePath,
      );
    }
  }
}
