import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/kartu_model.dart';

/// Layanan database SQLite lokal untuk menyimpan data kartu dan banyak foto dalam bentuk BLOB.
class SqliteService {
  SqliteService({Future<Database> Function()? customOpener})
    : _customOpener = customOpener;

  static const String _dbName = 'memorix_uas.db';
  static const int _dbVersion = 4;
  static const String tableKartu = 'kartu';
  static const String tableKartuFoto = 'kartu_foto';

  static const String _selectKartuWithCount =
      '''
    SELECT
      k.id,
      k.remote_id,
      k.user_id,
      k.judul,
      k.catatan,
      k.tanggal,
      k.latitude,
      k.longitude,
      k.lokasi_nama,
      k.foto_blob,
      k.storage_path,
      k.is_favorite,
      k.kategori,
      k.suasana,
      k.is_synced,
      k.created_at,
      k.updated_at,
      COALESCE((SELECT COUNT(*) FROM $tableKartuFoto f WHERE f.kartu_id = k.id), 1) AS foto_count
    FROM $tableKartu k
  ''';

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
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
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
        is_favorite INTEGER NOT NULL DEFAULT 0,
        kategori TEXT,
        suasana TEXT,
        is_synced INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_kartu_user_tanggal ON $tableKartu (user_id, tanggal DESC)',
    );
    await _createKartuFotoTable(db);
  }

  static Future<void> _createKartuFotoTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableKartuFoto (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kartu_id INTEGER NOT NULL REFERENCES $tableKartu(id) ON DELETE CASCADE,
        urutan INTEGER NOT NULL,
        foto_blob BLOB NOT NULL,
        storage_path TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_kartu_foto_kartu_id ON $tableKartuFoto (kartu_id, urutan ASC)',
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
    if (oldVersion < 3) {
      await _createKartuFotoTable(db);
      // Salin foto sampul kartu lama ke tabel kartu_foto agar kompatibel.
      await db.execute('''
        INSERT INTO $tableKartuFoto (kartu_id, urutan, foto_blob, storage_path)
        SELECT id, 0, foto_blob, storage_path FROM $tableKartu
      ''');
    }
    if (oldVersion < 4) {
      await db.execute(
        'ALTER TABLE $tableKartu ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('ALTER TABLE $tableKartu ADD COLUMN kategori TEXT');
      await db.execute('ALTER TABLE $tableKartu ADD COLUMN suasana TEXT');
    }
  }

  Future<KartuModel> insertKartu(KartuModel kartu) async {
    final fotos = kartu.fotoList.isNotEmpty
        ? kartu.fotoList
        : <Uint8List>[kartu.fotoBlob];
    return insertKartuWithPhotos(kartu, fotos);
  }

  Future<KartuModel> insertKartuWithPhotos(
    KartuModel kartu,
    List<Uint8List> fotos,
  ) async {
    final db = await database;
    final effectiveFotos = fotos.isNotEmpty
        ? fotos
        : <Uint8List>[kartu.fotoBlob];

    final id = await db.transaction((txn) async {
      final insertedId = await txn.insert(
        tableKartu,
        kartu.copyWith(fotoBlob: effectiveFotos.first).toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (var i = 0; i < effectiveFotos.length; i++) {
        await txn.insert(tableKartuFoto, <String, Object?>{
          'kartu_id': insertedId,
          'urutan': i,
          'foto_blob': effectiveFotos[i],
          'storage_path': i < kartu.storagePaths.length
              ? kartu.storagePaths[i]
              : (i == 0 ? kartu.storagePath : null),
        });
      }
      return insertedId;
    });

    return kartu.copyWith(
      id: id,
      fotoBlob: effectiveFotos.first,
      fotoList: effectiveFotos,
      fotoCount: effectiveFotos.length,
    );
  }

  Future<List<KartuModel>> getAllKartu(String userId) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_selectKartuWithCount WHERE k.user_id = ? ORDER BY k.tanggal DESC, k.created_at DESC',
      <Object?>[userId],
    );
    return rows.map(KartuModel.fromMap).toList();
  }

  Future<KartuModel?> getKartuById(int id, String userId) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_selectKartuWithCount WHERE k.id = ? AND k.user_id = ? LIMIT 1',
      <Object?>[id, userId],
    );
    if (rows.isEmpty) return null;
    final kartu = KartuModel.fromMap(rows.first);
    final fotos = await getFotoListByKartuId(id);
    final paths = await getStoragePathsByKartuId(id);
    return kartu.copyWith(
      fotoList: fotos.isNotEmpty ? fotos : <Uint8List>[kartu.fotoBlob],
      storagePaths: paths,
    );
  }

  Future<List<Uint8List>> getFotoListByKartuId(int kartuId) async {
    final db = await database;
    final rows = await db.query(
      tableKartuFoto,
      columns: const <String>['foto_blob'],
      where: 'kartu_id = ?',
      whereArgs: <Object?>[kartuId],
      orderBy: 'urutan ASC',
    );
    return rows.map((row) {
      final raw = row['foto_blob'];
      return raw is Uint8List
          ? raw
          : Uint8List.fromList((raw as List<dynamic>).cast<int>());
    }).toList();
  }

  Future<List<String>> getStoragePathsByKartuId(int kartuId) async {
    final db = await database;
    final rows = await db.query(
      tableKartuFoto,
      columns: const <String>['storage_path'],
      where: 'kartu_id = ? AND storage_path IS NOT NULL',
      whereArgs: <Object?>[kartuId],
      orderBy: 'urutan ASC',
    );
    return rows
        .map((row) => row['storage_path'] as String?)
        .whereType<String>()
        .toList();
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

  Future<void> updateKartuWithPhotos(
    KartuModel kartu,
    List<Uint8List> fotos,
  ) async {
    if (kartu.id == null) {
      throw ArgumentError('ID kartu wajib diisi untuk operasi ubah.');
    }
    final db = await database;
    final effectiveFotos = fotos.isNotEmpty
        ? fotos
        : <Uint8List>[kartu.fotoBlob];

    await db.transaction((txn) async {
      await txn.update(
        tableKartu,
        kartu.copyWith(fotoBlob: effectiveFotos.first).toMap(),
        where: 'id = ? AND user_id = ?',
        whereArgs: <Object?>[kartu.id, kartu.userId],
      );
      await txn.delete(
        tableKartuFoto,
        where: 'kartu_id = ?',
        whereArgs: <Object?>[kartu.id],
      );
      for (var i = 0; i < effectiveFotos.length; i++) {
        await txn.insert(tableKartuFoto, <String, Object?>{
          'kartu_id': kartu.id,
          'urutan': i,
          'foto_blob': effectiveFotos[i],
          'storage_path': i < kartu.storagePaths.length
              ? kartu.storagePaths[i]
              : null,
        });
      }
    });
  }

  Future<void> setFavorite({
    required int id,
    required String userId,
    required bool isFavorite,
  }) async {
    final db = await database;
    await db.update(
      tableKartu,
      <String, Object?>{
        'is_favorite': isFavorite ? 1 : 0,
        'is_synced': 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[id, userId],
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
    List<String> storagePaths = const <String>[],
    String? remoteId,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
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
      for (var i = 0; i < storagePaths.length; i++) {
        await txn.update(
          tableKartuFoto,
          <String, Object?>{'storage_path': storagePaths[i]},
          where: 'kartu_id = ? AND urutan = ?',
          whereArgs: <Object?>[id, i],
        );
      }
    });
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
      _database = null;
    }
  }
}
