import 'dart:typed_data';

/// Model data kartu kenangan kuliah yang disimpan ke SQLite (termasuk foto BLOB).
class KartuModel {
  const KartuModel({
    this.id,
    this.remoteId,
    required this.userId,
    required this.judul,
    required this.catatan,
    required this.tanggal,
    this.latitude,
    this.longitude,
    this.lokasiNama,
    required this.fotoBlob,
    this.storagePath,
    this.isSynced = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String? remoteId;
  final String userId;
  final String judul;
  final String catatan;
  final DateTime tanggal;
  final double? latitude;
  final double? longitude;
  final String? lokasiNama;
  final Uint8List fotoBlob;
  final String? storagePath;
  final bool isSynced;
  final DateTime createdAt;
  final DateTime updatedAt;

  KartuModel copyWith({
    int? id,
    String? remoteId,
    String? userId,
    String? judul,
    String? catatan,
    DateTime? tanggal,
    double? latitude,
    double? longitude,
    String? lokasiNama,
    Uint8List? fotoBlob,
    String? storagePath,
    bool? isSynced,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return KartuModel(
      id: id ?? this.id,
      remoteId: remoteId ?? this.remoteId,
      userId: userId ?? this.userId,
      judul: judul ?? this.judul,
      catatan: catatan ?? this.catatan,
      tanggal: tanggal ?? this.tanggal,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      lokasiNama: lokasiNama ?? this.lokasiNama,
      fotoBlob: fotoBlob ?? this.fotoBlob,
      storagePath: storagePath ?? this.storagePath,
      isSynced: isSynced ?? this.isSynced,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'remote_id': remoteId,
      'user_id': userId,
      'judul': judul,
      'catatan': catatan,
      'tanggal': tanggal.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'lokasi_nama': lokasiNama,
      'foto_blob': fotoBlob,
      'storage_path': storagePath,
      'is_synced': isSynced ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory KartuModel.fromMap(Map<String, Object?> map) {
    final rawBlob = map['foto_blob'];
    final blob = rawBlob is Uint8List
        ? rawBlob
        : Uint8List.fromList((rawBlob as List<dynamic>).cast<int>());

    return KartuModel(
      id: map['id'] as int?,
      remoteId: map['remote_id'] as String?,
      userId: map['user_id'] as String,
      judul: map['judul'] as String,
      catatan: map['catatan'] as String,
      tanggal: DateTime.parse(map['tanggal'] as String),
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      lokasiNama: map['lokasi_nama'] as String?,
      fotoBlob: blob,
      storagePath: map['storage_path'] as String?,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
