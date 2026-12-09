import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wellhealth/main.dart';
import 'package:wellhealth/store.dart';

void main() {
  sqfliteFfiInit();
  test(
    'readings persist across database reopen, edit, reorder and delete',
    () async {
      final dir = await Directory.systemTemp.createTemp('wellhealth-test');
      final path = '${dir.path}/readings.db';
      var store = await ReadingStore.open(databaseFactoryFfi, path);
      try {
        await store.save(DateTime(2025, 1, 1), 120, 80);
        await store.save(DateTime(2025, 1, 2), 125, 82);
        await store.db.close();
        store = await ReadingStore.open(databaseFactoryFfi, path);
        final rows = await store.history();
        expect(rows.map((r) => r['sys']), [125, 120]);
        final id = rows.last['id'] as int;
        await store.save(DateTime(2025, 1, 3), 121, 81, id: id);
        expect((await store.history()).first['sys'], 121);
        await store.remove(id);
        expect((await store.history()).single['sys'], 125);
      } finally {
        await store.db.close();
        await dir.delete(recursive: true);
      }
    },
  );
  testWidgets('editor validates and returns the entered reading', (
    tester,
  ) async {
    (DateTime, int, int)? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const Editor(null)),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save reading'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a positive whole number up to 999.'),
      findsNWidgets(2),
    );
    await tester.enterText(find.byType(TextFormField).at(0), '118');
    await tester.enterText(find.byType(TextFormField).at(1), '76');
    await tester.tap(find.text('Save reading'));
    await tester.pumpAndSettle();
    expect(result?.$2, 118);
    expect(result?.$3, 76);
  });
}
