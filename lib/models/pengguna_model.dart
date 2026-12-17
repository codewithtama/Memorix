/// Model data pengguna aplikasi Memorix.
class PenggunaModel {
  const PenggunaModel({
    required this.id,
    required this.email,
    required this.nama,
    this.kampus,
    this.jurusan,
    this.bio,
    this.createdAt,
  });

  final String id;
  final String email;
  final String nama;
  final String? kampus;
  final String? jurusan;
  final String? bio;
  final DateTime? createdAt;

  PenggunaModel copyWith({
    String? id,
    String? email,
    String? nama,
    String? kampus,
    String? jurusan,
    String? bio,
    DateTime? createdAt,
  }) {
    return PenggunaModel(
      id: id ?? this.id,
      email: email ?? this.email,
      nama: nama ?? this.nama,
      kampus: kampus ?? this.kampus,
      jurusan: jurusan ?? this.jurusan,
      bio: bio ?? this.bio,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
