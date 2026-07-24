import 'package:flutter/services.dart';
// Ajouté pour Uint8List

class PrinterNativeService {
  static const MethodChannel _channel = MethodChannel('com.votre_app/printer_status');

  /// Récupère le statut matériel brut d'une imprimante spécifiée (Windows uniquement)
  static Future<String> getRealStatus(String printerName) async {
    try {
      final String status = await _channel.invokeMethod('getRealStatus', {
        'printerName': printerName,
      });
      return status;
    } on PlatformException catch (e) {
      return "ERR_${e.code}: ${e.message}";
    } catch (e) {
      return "ERR_UNKNOWN";
    }
  }

  /// Traduit le code de statut d'erreur natif en message convivial lisible par l'utilisateur
  static String translateStatus(String statusCode) {
    // Si c'est une erreur système (ERR_) ou un code brut (RAW_), on l'affiche tel quel
    if (statusCode.startsWith("ERR_")) return "Erreur Système ($statusCode)";
    if (statusCode.startsWith("RAW_")) return "Statut Non-Standard ($statusCode)";
    
    switch (statusCode) {
      case 'READY': return 'Prête';
      case 'OFFLINE': return 'Déconnectée';
      case 'PAPER_JAM': return 'Bourrage papier';
      case 'PAPER_OUT': return 'Plus de papier';
      case 'ERROR': return 'Erreur matérielle';
      default: return 'Statut inconnu: $statusCode';
    }
  }

  /// Envoie l'impression avec tous les paramètres de configuration configurés par l'utilisateur
  static Future<bool> printDocument({
    required String printerName,
    required Uint8List documentBytes,
    required String colorMode,
    required String orientation,
    required String paperFormat,
    required String quality,
  }) async {
    try {
      final bool success = await _channel.invokeMethod('printDocument', {
        'printerName': printerName,
        'documentBytes': documentBytes,
        'colorMode': colorMode,
        'orientation': orientation,
        'paperFormat': paperFormat,
        'quality': quality,
      });
      return success;
    } on PlatformException catch (e) {
      throw Exception("Erreur d'impression native: ${e.message}");
    } catch (e) {
      throw Exception("Erreur inconnue lors de l'impression: $e");
    }
  }
}