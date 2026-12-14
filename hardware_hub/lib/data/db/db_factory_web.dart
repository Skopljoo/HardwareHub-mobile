import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Web (Chrome): SQLite preko WebAssembly-ja, podaci se čuvaju u IndexedDB.
void configureDatabaseFactory() {
  databaseFactory = databaseFactoryFfiWeb;
}
