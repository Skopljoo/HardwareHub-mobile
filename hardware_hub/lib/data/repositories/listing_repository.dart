import '../db/app_database.dart';
import '../models/listing.dart';

class ListingRepository {
  ListingRepository(this._db);
  final AppDatabase _db;

  Future<List<Listing>> all() async {
    final rows = await _db.db.query('listings', orderBy: 'created_at DESC');
    return rows.map(Listing.fromDb).toList();
  }

  Future<int> insert(Listing l) => _db.db.insert('listings', l.toDb()..remove('id'));

  Future<void> delete(int id) => _db.db.delete('listings', where: 'id = ?', whereArgs: [id]);
}
