import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wellhealth/home.dart';
import 'package:wellhealth/journal.dart';
import 'package:wellhealth/main.dart';
import 'package:wellhealth/profile.dart';
import 'package:wellhealth/records.dart';
import 'package:wellhealth/store.dart';

class DashboardStore extends Fake implements ReadingStore {
  @override
  Future<List<Map<String, Object?>>> history() async => [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('every record category survives reopen with edits, timestamps and dose history', () async {
    final j = Journal(const FlutterSecureStorage());
    await j.load();
    for (final a in Area.values) {
      final e = Entry(j.newId(), a, DateTime(2026, 2, 1), {
        a.fields.first: 'Sample',
      }, taken: a == Area.medicines ? ['2026-02-01 08:30'] : []);
      await j.save(e);
      await j.save(
        Entry(e.id, a, e.time, {
          ...e.values,
          'Notes': 'Edited',
        }, taken: e.taken),
      );
    }
    final reopened = Journal(const FlutterSecureStorage());
    await reopened.load();
    expect(reopened.entries.length, Area.values.length);
    for (final a in Area.values) {
      final e = reopened.inArea(a).single;
      expect(e.values['Notes'], 'Edited');
      expect(e.time, DateTime(2026, 2, 1));
      if (a == Area.medicines) expect(e.taken.length, 1);
      await reopened.remove(e);
    }
    expect(reopened.entries, isEmpty);
  });
  test('manual food portions scale the label energy', () {
    final e = Entry(1, Area.meals, DateTime(2026), {
      'Portion in grams': '75',
      'Calories per 100 g': '220',
    });
    expect(e.calories, 165);
  });
  testWidgets(
    'one home opens pressure, weight, profile and emergency details with opt-in visibility',
    (t) async {
      final j = Journal(const FlutterSecureStorage());
      await j.finishIntro();
      await j.setProfile({
        'Name': 'Sample Person',
        'Allergies': 'Sample allergy',
        'show.Name': 'yes',
        'show.Allergies': 'no',
      });
      final store = DashboardStore();
      await t.pumpWidget(
        MaterialApp(
          home: Home(
            j,
            store,
            pressure: () => History(store),
            sharing: () => const SizedBox(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Weight'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Weight'));
      await t.pumpAndSettle();
      expect(find.byType(RecordsPage), findsOneWidget);
      await t.tap(find.text('Add entry'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, '64.5');
      await t.tap(find.text('Save entry'));
      await t.pumpAndSettle();
      expect(find.text('64.5 kg'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('64.5 kg'), findsOneWidget);
      await t.drag(find.byType(ListView).first, const Offset(0, 700));
      await t.pumpAndSettle();
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Emergency card'));
      await t.pumpAndSettle();
      expect(find.byType(EmergencyPage), findsOneWidget);
      expect(find.text('Sample Person'), findsOneWidget);
      expect(find.text('Sample allergy'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Blood pressure'));
      await t.pumpAndSettle();
      await t.tap(find.text('Blood pressure'));
      await t.pumpAndSettle();
      expect(find.byType(History), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
