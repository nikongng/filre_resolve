import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import '../models/history_item.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    _database = await _initDB('pdf_tools_history.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    // Ouvre la base de données (et la crée si elle n'existe pas)
    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';

    await db.execute('''
      CREATE TABLE history (
        id $idType,
        title $textType,
        path $textType,
        operation $textType,
        date $textType
      )
    ''');
  }

  // Ajouter un fichier à l'historique
  Future<int> insertHistory(HistoryItem item) async {
    final db = await instance.database;
    return await db.insert('history', item.toMap());
  }

  // Récupérer tout l'historique, trié du plus récent au plus ancien
  Future<List<HistoryItem>> getAllHistory() async {
    final db = await instance.database;
    final result = await db.query('history', orderBy: 'date DESC');
    return result.map((map) => HistoryItem.fromMap(map)).toList();
  }

  // Supprimer un élément de l'historique
  Future<int> deleteHistory(int id) async {
    final db = await instance.database;
    return await db.delete('history', where: 'id = ?', whereArgs: [id]);
  }
}