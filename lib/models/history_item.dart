class HistoryItem {
  final int? id;
  final String title;
  final String path;
  final String operation; // Exemple: 'Fusion', 'Scanner', 'Compression'
  final DateTime date;

  HistoryItem({
    this.id,
    required this.title,
    required this.path,
    required this.operation,
    required this.date,
  });

  // Convertir l'objet en Map pour l'insérer dans la base SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'path': path,
      'operation': operation,
      'date': date.toIso8601String(),
    };
  }

  // Créer un objet depuis un Map (récupération depuis SQLite)
  factory HistoryItem.fromMap(Map<String, dynamic> map) {
    return HistoryItem(
      id: map['id'],
      title: map['title'],
      path: map['path'],
      operation: map['operation'],
      date: DateTime.parse(map['date']),
    );
  }
}