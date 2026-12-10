import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

enum Area {
  weight('Weight', Icons.monitor_weight_outlined, ['Weight', 'Unit', 'Notes']),
  medicines('Medications', Icons.medication_outlined, [
    'Medicine',
    'Prescribed dose',
    'Prescribed frequency',
    'Course status',
    'Reminder pattern',
    'Daily times',
    'End date',
    'Pharmacy',
    'Refill date',
    'Notes',
  ]),
  appointments('Appointments', Icons.event_outlined, [
    'Appointment or task',
    'Clinician or facility',
    'Location',
    'Notes',
  ]),
  meals('Food diary', Icons.restaurant_outlined, [
    'Food',
    'Portion in grams',
    'Calories per 100 g',
    'Nutrition source',
    'Meal status',
    'Sodium %DV per label serving',
    'Phosphorus %DV per label serving',
    'Nutrient notes',
  ]),
  foods('Food preferences', Icons.list_alt, [
    'Food',
    'Preference',
    'Clinician guidance',
  ]),
  recovery('Recovery', Icons.favorite_border, [
    'Milestone or observation',
    'Entry type',
    'Recovery start',
    'Restrictions or instructions',
    'Follow-up date',
    'Notes',
  ]),
  visits('Doctor visits', Icons.medical_services_outlined, [
    'Visit',
    'Clinician or facility',
    'Visit notes',
    'Clinician instructions',
    'Follow-up task',
    'Follow-up date',
  ]),
  vaccines('Vaccinations', Icons.vaccines_outlined, [
    'Vaccine',
    'Dose or series',
    'Clinic',
    'Remarks',
  ]),
  hospital('Hospital stays', Icons.local_hospital_outlined, [
    'Reason for stay',
    'Facility',
    'Notes',
  ]),
  contacts('Emergency contacts', Icons.call_outlined, [
    'Contact name',
    'Phone number',
    'Relationship or service',
    'Region',
  ]);

  final String title;
  final IconData icon;
  final List<String> fields;
  const Area(this.title, this.icon, this.fields);
}

class Entry {
  final int id;
  final Area area;
  final DateTime time;
  final Map<String, String> values;
  final bool remind;
  final List<String> taken;
  Entry(
    this.id,
    this.area,
    this.time,
    this.values, {
    this.remind = false,
    this.taken = const [],
  });
  String get title => values[area.fields.first] ?? '';
  String get display =>
      area == Area.weight ? '$title ${values['Unit']}' : title;
  double? get calories {
    final g = double.tryParse(values['Portion in grams'] ?? '');
    final kcal = double.tryParse(values['Calories per 100 g'] ?? '');
    return g == null || kcal == null ? null : g * kcal / 100;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'area': area.name,
    'time': time.millisecondsSinceEpoch,
    'values': values,
    'remind': remind,
    'taken': taken,
  };
  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    j['id'] as int,
    Area.values.byName(j['area']),
    DateTime.fromMillisecondsSinceEpoch(j['time']),
    Map<String, String>.from(j['values']),
    remind: j['remind'] == true,
    taken: List<String>.from(j['taken'] ?? []),
  );
}

String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);

class Journal extends ChangeNotifier {
  final FlutterSecureStorage storage;
  Journal(this.storage);
  final Map<int, Entry> _entries = {};
  Map<String, String> profile = {};
  String? pin;
  bool welcomed = false;
  List<Entry> get entries =>
      _entries.values.toList()..sort((a, b) => b.time.compareTo(a.time));
  List<Entry> inArea(Area a) => entries.where((e) => e.area == a).toList();
  Future<void> load() async {
    final all = await storage.readAll();
    for (final item in all.entries.where((p) => p.key.startsWith('record.'))) {
      final e = Entry.fromJson(jsonDecode(item.value));
      _entries[e.id] = e;
    }
    profile = Map<String, String>.from(jsonDecode(all['profile'] ?? '{}'));
    pin = all['pin'];
    welcomed = all['welcomed'] == 'yes';
  }

  Future<void> save(Entry e) async {
    await storage.write(key: 'record.${e.id}', value: jsonEncode(e.toJson()));
    _entries[e.id] = e;
    notifyListeners();
  }

  Future<void> remove(Entry e) async {
    await storage.delete(key: 'record.${e.id}');
    _entries.remove(e.id);
    notifyListeners();
  }

  Future<void> setProfile(Map<String, String> p) async {
    await storage.write(key: 'profile', value: jsonEncode(p));
    profile = p;
    notifyListeners();
  }

  Future<void> finishIntro() async {
    await storage.write(key: 'welcomed', value: 'yes');
    welcomed = true;
    notifyListeners();
  }

  Future<void> setPin(String? value) async {
    await storage.write(key: 'pin', value: value);
    pin = value;
    notifyListeners();
  }

  int newId() {
    var id = DateTime.now().microsecondsSinceEpoch % 2147483647;
    while (_entries.containsKey(id)) {
      id = (id + 1) % 2147483647;
    }
    return id;
  }
}
