import 'dart:convert';

import 'component.dart';

/// Sačuvana konfiguracija – čuva samo ID-jeve komponenti po kategoriji.
class SavedBuild {
  const SavedBuild({
    this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.partIds,
    required this.priceAtSave,
  });

  final int? id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Map<ComponentCategory, String> partIds;

  /// Ukupna cijena u trenutku čuvanja (za poređenje sa trenutnom cijenom kataloga).
  final double priceAtSave;

  factory SavedBuild.fromDb(Map<String, Object?> row) {
    final raw = Map<String, dynamic>.from(jsonDecode(row['parts'] as String) as Map);
    return SavedBuild(
      id: row['id'] as int,
      name: row['name'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
      partIds: {
        for (final e in raw.entries) ComponentCategory.fromKey(e.key): e.value.toString(),
      },
      priceAtSave: (row['price_at_save'] as num).toDouble(),
    );
  }

  Map<String, Object?> toDb() => {
        if (id != null) 'id': id,
        'name': name,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'parts': jsonEncode({for (final e in partIds.entries) e.key.key: e.value}),
        'price_at_save': priceAtSave,
      };
}
