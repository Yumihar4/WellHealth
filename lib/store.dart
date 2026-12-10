import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

class ReadingStore extends ChangeNotifier {
  final Database db;
  ReadingStore(this.db);

  static Future<ReadingStore> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE readings (id INTEGER PRIMARY KEY, measured INTEGER NOT NULL, '
          'sys INTEGER NOT NULL CHECK(sys > 0), dia INTEGER NOT NULL CHECK(dia > 0))',
        ),
      ),
    );
    return ReadingStore(db);
  }

  Future<List<Map<String, Object?>>> history() =>
      db.query('readings', orderBy: 'measured DESC, id DESC');

  Future<void> save(DateTime measured, int sys, int dia, {int? id}) async {
    final values = {
      'measured': measured.millisecondsSinceEpoch,
      'sys': sys,
      'dia': dia,
    };
    if (id == null) {
      await db.insert('readings', values);
    } else {
      await db.update('readings', values, where: 'id = ?', whereArgs: [id]);
    }
    notifyListeners();
  }

  Future<void> remove(int id) async {
    await db.delete('readings', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }
}
