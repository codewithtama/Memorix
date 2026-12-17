import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Layanan penyimpanan foto profil pengguna di perangkat.
class AvatarService {
  const AvatarService();

  Future<File> _avatarFile(String userId) async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'avatar_$userId.jpg'));
  }

  Future<Uint8List?> loadAvatar(String userId) async {
    try {
      final file = await _avatarFile(userId);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveAvatar(String userId, Uint8List bytes) async {
    final file = await _avatarFile(userId);
    await file.writeAsBytes(bytes, flush: true);
  }
}
