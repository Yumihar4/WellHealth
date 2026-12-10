import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wellhealth/journal.dart';
import 'package:wellhealth/store.dart';
import 'package:wellhealth/portability.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('encrypted backup rejects wrong passphrase, restores once and generates selected reports', () async {
    FlutterSecureStorage.setMockInitialValues({});
    sqfliteFfiInit();
    final db = await ReadingStore.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
    );
    final j = Journal(const FlutterSecureStorage());
    try {
      await j.setProfile({'Name': 'Example'});
      final e = Entry(42, Area.visits, DateTime(2026, 1, 2), {
        'Visit': 'Example checkup',
      });
      await j.save(e);
      await db.save(e.time, 117, 78);
      final bytes = await encodeBackup(j, db, 'a synthetic test passphrase');
      expect(utf8.decode(bytes), isNot(contains('checkup')));
      await j.remove(e);
      await db.remove((await db.history()).single['id'] as int);
      await expectLater(
        restoreBytes(j, db, 'incorrect passphrase', bytes),
        throwsA(anything),
      );
      expect(j.entries, isEmpty);
      expect(
        await restoreBytes(j, db, 'a synthetic test passphrase', bytes),
        2,
      );
      expect(
        await restoreBytes(j, db, 'a synthetic test passphrase', bytes),
        0,
      );
      for (final section in ['Blood pressure', Area.visits.title]) {
        final pdf = await buildReport(j, db, section);
        expect(ascii.decode(pdf.take(4).toList()), '%PDF');
      }
    } finally {
      await db.db.close();
    }
  });
}
