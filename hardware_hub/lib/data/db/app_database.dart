import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/component.dart';
import '../models/listing.dart';
import 'db_factory_stub.dart' if (dart.library.js_interop) 'db_factory_web.dart';

/// Lokalna SQLite baza. Pri prvom pokretanju (ili kad se poveća verzija
/// seed fajla) učitava katalog iz `assets/data/components_seed.json`.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const _dbName = 'hardware_hub.db';
  static const _schemaVersion = 1;
  static const _seedAsset = 'assets/data/components_seed.json';

  static Future<AppDatabase> open() async {
    configureDatabaseFactory();
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, _dbName),
      version: _schemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _createSchema(db);
        await _seedDemoListings(db);
      },
    );
    final app = AppDatabase._(db);
    await app._ensureCatalogSeeded();
    return app;
  }

  static Future<void> _createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE components (
        id TEXT PRIMARY KEY,
        category TEXT NOT NULL,
        name TEXT NOT NULL,
        brand TEXT NOT NULL,
        price REAL NOT NULL,
        release_year INTEGER NOT NULL,
        generation TEXT NOT NULL,
        tdp INTEGER NOT NULL,
        specs TEXT NOT NULL
      )
    ''');
    batch.execute('CREATE INDEX idx_components_category ON components(category)');
    batch.execute('CREATE INDEX idx_components_brand ON components(brand)');
    batch.execute('''
      CREATE TABLE builds (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        parts TEXT NOT NULL,
        price_at_save REAL NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE listings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        component_id TEXT,
        price REAL NOT NULL,
        condition TEXT NOT NULL,
        location TEXT NOT NULL,
        contact TEXT NOT NULL,
        description TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    await batch.commit(noResult: true);
  }

  // ---------------- meta (key/value) ----------------
  Future<String?> getMeta(String key) async {
    final rows = await db.query('meta', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setMeta(String key, String value) =>
      db.insert('meta', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------------- seed ----------------
  Future<void> _ensureCatalogSeeded() async {
    final raw = await rootBundle.loadString(_seedAsset);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final seedVersion = (json['version'] as num).toInt().toString();
    final current = await getMeta('seed_version');
    if (current == seedVersion) return;

    final items = (json['components'] as List)
        .map((e) => Component.fromSeed(Map<String, dynamic>.from(e as Map)))
        .toList();

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final c in items) {
        batch.insert('components', c.toDb(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      batch.insert('meta', {'key': 'seed_version', 'value': seedVersion},
          conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }

  static Future<void> _seedDemoListings(Database db) async {
    final now = DateTime.now();
    final demo = <Listing>[
      Listing(
        title: 'RTX 3060 12GB – ASUS Dual, ispravna',
        category: ComponentCategory.gpu,
        componentId: 'gpu-asus-dual-geforce-rtx-3060-12gb',
        priceKm: 380,
        condition: ListingCondition.used,
        location: 'Sarajevo',
        contact: '061 000 000',
        description: 'Korištena 2 godine za gaming, nikad rudarena. Originalna kutija.',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Listing(
        title: 'Ryzen 5 5600X + Wraith Stealth',
        category: ComponentCategory.cpu,
        componentId: 'cpu-amd-ryzen-5-5600x',
        priceKm: 190,
        condition: ListingCondition.asNew,
        location: 'Zenica',
        contact: '062 000 000',
        description: 'Procesor izvađen iz rada nakon prelaska na AM5. Stock hladnjak gratis.',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Listing(
        title: 'Corsair Vengeance LPX 16GB DDR4-3200',
        category: ComponentCategory.ram,
        componentId: 'ram-corsair-vengeance-lpx-16gb-2x8gb-ddr4-3200',
        priceKm: 55,
        condition: ListingCondition.used,
        location: 'Tuzla',
        contact: 'oglas@example.com',
        description: 'Kit 2x8GB, XMP stabilan.',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      Listing(
        title: 'Corsair 4000D Airflow – crno',
        category: ComponentCategory.pcCase,
        componentId: 'case-corsair-4000d-airflow',
        priceKm: 120,
        condition: ListingCondition.worn,
        location: 'Mostar',
        contact: '063 000 000',
        description: 'Ogrebotina na staklu (vidi se samo izbliza). Svi ventilatori ispravni.',
        createdAt: now.subtract(const Duration(days: 9)),
      ),
      Listing(
        title: 'GTX 1080 Ti FE – za dijelove',
        category: ComponentCategory.gpu,
        componentId: 'gpu-nvidia-geforce-gtx-1080-ti-founders-edition',
        priceKm: 90,
        condition: ListingCondition.faulty,
        location: 'Banja Luka',
        contact: '065 000 000',
        description: 'Artefakti nakon 10 min opterećenja. Prodajem kao neispravnu.',
        createdAt: now.subtract(const Duration(days: 12)),
      ),
    ];
    final batch = db.batch();
    for (final l in demo) {
      batch.insert('listings', l.toDb());
    }
    await batch.commit(noResult: true);
  }
}
