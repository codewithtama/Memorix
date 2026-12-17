import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/utils/result.dart';
import '../models/kartu_model.dart';

/// Layanan untuk membagikan kenangan (foto & cerita) ke WhatsApp atau aplikasi lain.
class ShareService {
  const ShareService();

  Future<Result<void>> bagikanKartu({
    required KartuModel kartu,
    required List<Uint8List> fotos,
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final xFiles = <XFile>[];

      for (var i = 0; i < fotos.length; i++) {
        final filePath = p.join(
          tempDir.path,
          'memorix_share_${kartu.id ?? 0}_$i.jpg',
        );
        final file = File(filePath);
        await file.writeAsBytes(fotos[i], flush: true);
        xFiles.add(XFile(file.path, mimeType: 'image/jpeg'));
      }

      final tanggalText = DateFormat(
        'd MMMM yyyy',
        'id_ID',
      ).format(kartu.tanggal);
      final buffer = StringBuffer();
      if (kartu.judul.trim().isNotEmpty) {
        buffer.writeln(kartu.judul.trim());
      }
      buffer.writeln(tanggalText);
      if (kartu.lokasiNama != null && kartu.lokasiNama!.trim().isNotEmpty) {
        buffer.writeln('Lokasi: ${kartu.lokasiNama!.trim()}');
      }
      if (kartu.catatan.trim().isNotEmpty) {
        buffer
          ..writeln()
          ..writeln(kartu.catatan.trim());
      }
      buffer
        ..writeln()
        ..write('Dibagikan dari Memorix');

      await SharePlus.instance.share(
        ShareParams(files: xFiles, text: buffer.toString()),
      );
      return const Success<void>(null);
    } catch (_) {
      return const Failure<void>(
        StorageFailure('Gagal membagikan kenangan. Coba lagi.'),
      );
    }
  }
}
