import '../db/app_database.dart';
import '../models/component.dart';

enum ComponentSort {
  priceAsc('Cijena ↑'),
  priceDesc('Cijena ↓'),
  newest('Najnovije'),
  oldest('Najstarije'),
  name('Naziv A–Z');

  const ComponentSort(this.label);
  final String label;

  String get sql => switch (this) {
        ComponentSort.priceAsc => 'price ASC',
        ComponentSort.priceDesc => 'price DESC',
        ComponentSort.newest => 'release_year DESC, price DESC',
        ComponentSort.oldest => 'release_year ASC, price ASC',
        ComponentSort.name => 'name COLLATE NOCASE ASC',
      };
}

/// Upiti nad katalogom (pretraga i filtriranje rade direktno u SQLite-u).
class ComponentRepository {
  ComponentRepository(this._db);
  final AppDatabase _db;

  Future<List<Component>> search({
    ComponentCategory? category,
    String query = '',
    Set<String> brands = const {},
    double? minPrice,
    double? maxPrice,
    int? minYear,
    int? maxYear,
    ComponentSort sort = ComponentSort.priceAsc,
  }) async {
    final where = <String>[];
    final args = <Object?>[];

    if (category != null) {
      where.add('category = ?');
      args.add(category.key);
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      // svaka riječ mora se pojaviti u nazivu, brendu ili generaciji
      for (final word in q.split(RegExp(r'\s+'))) {
        where.add('(name LIKE ? OR brand LIKE ? OR generation LIKE ?)');
        final like = '%$word%';
        args.addAll([like, like, like]);
      }
    }
    if (brands.isNotEmpty) {
      where.add('brand IN (${List.filled(brands.length, '?').join(',')})');
      args.addAll(brands);
    }
    if (minPrice != null) {
      where.add('price >= ?');
      args.add(minPrice);
    }
    if (maxPrice != null) {
      where.add('price <= ?');
      args.add(maxPrice);
    }
    if (minYear != null) {
      where.add('release_year >= ?');
      args.add(minYear);
    }
    if (maxYear != null) {
      where.add('release_year <= ?');
      args.add(maxYear);
    }

    final rows = await _db.db.query(
      'components',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: sort.sql,
    );
    return rows.map(Component.fromDb).toList();
  }

  Future<List<Component>> byCategory(ComponentCategory category) =>
      search(category: category, sort: ComponentSort.priceAsc);

  Future<Component?> byId(String id) async {
    final rows = await _db.db.query('components', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Component.fromDb(rows.first);
  }

  Future<Map<String, Component>> byIds(Iterable<String> ids) async {
    final list = ids.toSet().toList();
    if (list.isEmpty) return {};
    final rows = await _db.db.query(
      'components',
      where: 'id IN (${List.filled(list.length, '?').join(',')})',
      whereArgs: list,
    );
    return {for (final r in rows.map(Component.fromDb)) r.id: r};
  }

  Future<List<String>> brands({ComponentCategory? category}) async {
    final rows = await _db.db.rawQuery(
      'SELECT DISTINCT brand FROM components ${category == null ? '' : 'WHERE category = ?'} '
      'ORDER BY brand COLLATE NOCASE',
      category == null ? null : [category.key],
    );
    return rows.map((r) => r['brand'] as String).toList();
  }

  Future<int> count() async {
    final rows = await _db.db.rawQuery('SELECT COUNT(*) AS c FROM components');
    return (rows.first['c'] as num).toInt();
  }
}
