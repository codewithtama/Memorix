/// Model data pengguna aplikasi Memorix dari Supabase Auth.
class PenggunaModel {
  const PenggunaModel({
    required this.id,
    required this.email,
    required this.nama,
    this.createdAt,
  });

  final String id;
  final String email;
  final String nama;
  final DateTime? createdAt;
}
