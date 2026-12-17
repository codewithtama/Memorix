import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/kartu_model.dart';

/// Layanan database SQLite lokal untuk menyimpan data kartu dan foto dalam bentuk BLOB.
class SqliteService {
  SqliteService({Future<Database> Function()? customOpener})
    : _customOpener = customOpener;

  static const String _dbName = 'memorix_uas.db';
  static const int _dbVersion = 2;
  static const String tableKartu = 'kartu';

  static const List<String> _kartuColumns = <String>[
    'id',
    'remote_id',
    'user_id',
    'judul',
    'catatan',
    'tanggal',
    'latitude',
    'longitude',
    'lokasi_nama',
    'foto_blob',
    'storage_path',
    'is_synced',
    'created_at',
    'updated_at',
  ];

  final Future<Database> Function()? _customOpener;
  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await (_customOpener?.call() ?? _initDatabase());
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    return openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: createSchema,
      onUpgrade: upgradeSchema,
    );
  }

  static Future<void> createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableKartu (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT,
        user_id TEXT NOT NULL,
        judul TEXT NOT NULL,
        catatan TEXT NOT NULL,
        tanggal TEXT NOT NULL,
        latitude REAL,
        longitude REAL,
        lokasi_nama TEXT,
        foto_blob BLOB NOT NULL,
        storage_path TEXT,
        is_synced INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_kartu_user_tanggal ON $tableKartu (user_id, tanggal DESC)',
    );
  }

  static Future<void> upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $tableKartu ADD COLUMN remote_id TEXT');
    }
  }

  Future<KartuModel> insertKartu(KartuModel kartu) async {
    final db = await database;
    final id = await db.insert(
      tableKartu,
      kartu.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return kartu.copyWith(id: id);
  }

  Future<List<KartuModel>> getAllKartu(String userId) async {
    final db = await database;
    final rows = await db.query(
      tableKartu,
      columns: _kartuColumns,
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
      orderBy: 'tanggal DESC, created_at DESC',
    );
    return rows.map(KartuModel.fromMap).toList();
  }

  Future<KartuModel?> getKartuById(int id, String userId) async {
    final db = await database;
    final rows = await db.query(
      tableKartu,
      columns: _kartuColumns,
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[id, userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return KartuModel.fromMap(rows.first);
  }

  /// Mengambil kartu yang dibuat pada tanggal dan bulan yang sama di tahun sebelumnya.
  Future<List<KartuModel>> getKenanganTahunLalu(
    String userId,
    DateTime referenceDate,
  ) async {
    final all = await getAllKartu(userId);
    return all.where((kartu) {
      return kartu.tanggal.year < referenceDate.year &&
          kartu.tanggal.month == referenceDate.month &&
          kartu.tanggal.day == referenceDate.day;
    }).toList();
  }

  Future<int> updateKartu(KartuModel kartu) async {
    if (kartu.id == null) {
      throw ArgumentError('ID kartu wajib diisi untuk operasi ubah.');
    }
    final db = await database;
    return db.update(
      tableKartu,
      kartu.toMap(),
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[kartu.id, kartu.userId],
    );
  }

  Future<int> deleteKartu(int id, String userId) async {
    final db = await database;
    return db.delete(
      tableKartu,
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[id, userId],
    );
  }

  Future<void> markSynced({
    required int id,
    required String userId,
    required String storagePath,
    String? remoteId,
  }) async {
    final db = await database;
    await db.update(
      tableKartu,
      <String, Object?>{
        'remote_id': ?remoteId,
        'storage_path': storagePath,
        'is_synced': 1,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[id, userId],
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
      _database = null;
    }
  }
}
