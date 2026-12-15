import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Singleton SQLite lokal khusus penyimpanan draf laporan offline (Layar 04-06).
class LocalDbService {
  LocalDbService._();

  static final LocalDbService instance = LocalDbService._();

  static const String dbName = 'campus_lost_local.db';
  static const int dbVersion = 1;
  static const String tableLocalDrafts = 'local_drafts';

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, dbName);

    return openDatabase(
      fullPath,
      version: dbVersion,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE $tableLocalDrafts (
            client_draft_id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            type TEXT NOT NULL,
            category TEXT NOT NULL,
            title TEXT NOT NULL,
            public_description TEXT NOT NULL,
            secret_clue TEXT,
            area_name TEXT NOT NULL,
            latitude REAL,
            longitude REAL,
            event_date TEXT NOT NULL,
            local_photo_path TEXT,
            sync_status TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_local_drafts_user_id '
          'ON $tableLocalDrafts (user_id, updated_at DESC)',
        );
      },
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
