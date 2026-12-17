import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:uas_dimas/models/kartu_model.dart';

void main() {
  group('KartuModel', () {
    test('toMap dan fromMap menjaga integritas data dan foto BLOB', () {
      final now = DateTime(2026, 12, 17, 10, 30);
      final blob = Uint8List.fromList(<int>[137, 80, 78, 71, 13, 10, 26, 10]);

      final kartu = KartuModel(
        id: 7,
        remoteId: 'uuid-remote-7',
        userId: 'user-123',
        judul: 'Presentasi UAS',
        catatan: 'Berjalan lancar di Lab Komputer',
        tanggal: now,
        latitude: -6.346,
        longitude: 106.738,
        lokasiNama: 'Pamulang, Tangerang Selatan',
        fotoBlob: blob,
        storagePath: 'user-123/kartu_7.jpg',
        isSynced: true,
        createdAt: now,
        updatedAt: now,
      );

      final map = kartu.toMap();
      final restored = KartuModel.fromMap(map);

      expect(restored.id, 7);
      expect(restored.remoteId, 'uuid-remote-7');
      expect(restored.userId, 'user-123');
      expect(restored.judul, 'Presentasi UAS');
      expect(restored.catatan, 'Berjalan lancar di Lab Komputer');
      expect(restored.tanggal, now);
      expect(restored.latitude, -6.346);
      expect(restored.longitude, 106.738);
      expect(restored.lokasiNama, 'Pamulang, Tangerang Selatan');
      expect(restored.fotoBlob, blob);
      expect(restored.storagePath, 'user-123/kartu_7.jpg');
      expect(restored.isSynced, isTrue);
    });
  });
}
