import 'dart:convert';

import '../db/app_database.dart';
import '../models/component.dart';
import '../models/saved_build.dart';

class BuildRepository {
  BuildRepository(this._db);
  final AppDatabase _db;

  static const _draftKey = 'current_build_draft';

  Future<List<SavedBuild>> all() async {
    final rows = await _db.db.query('builds', orderBy: 'updated_at DESC');
    return rows.map(SavedBuild.fromDb).toList();
  }

  Future<int> insert(SavedBuild b) => _db.db.insert('builds', b.toDb()..remove('id'));

  Future<void> update(SavedBuild b) =>
      _db.db.update('builds', b.toDb(), where: 'id = ?', whereArgs: [b.id]);

  Future<void> delete(int id) => _db.db.delete('builds', where: 'id = ?', whereArgs: [id]);

  // ---- nacrt trenutnog builda (da se ne izgubi pri zatvaranju aplikacije) ----
  Future<void> saveDraft(Map<ComponentCategory, String> partIds, {int? buildId, String? buildName}) =>
      _db.setMeta(
        _draftKey,
        jsonEncode({
          'parts': {for (final e in partIds.entries) e.key.key: e.value},
          'buildId': buildId,
          'buildName': buildName,
        }),
      );

  Future<({Map<ComponentCategory, String> parts, int? buildId, String? buildName})?> loadDraft() async {
    final raw = await _db.getMeta(_draftKey);
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final parts = Map<String, dynamic>.from(j['parts'] as Map);
    return (
      parts: {for (final e in parts.entries) ComponentCategory.fromKey(e.key): e.value.toString()},
      buildId: j['buildId'] as int?,
      buildName: j['buildName'] as String?,
    );
  }
}
