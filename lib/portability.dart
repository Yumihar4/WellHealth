import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'journal.dart';
import 'store.dart';

Future<SecretKey> derive(String pass, List<int> salt) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: 210000,
  bits: 256,
).deriveKeyFromPassword(password: pass, nonce: salt);
Future<bool> backup(
  Journal journal,
  ReadingStore store,
  String password,
) async {
  final bytes = await encodeBackup(journal, store, password);
  return await FilePicker.saveFile(
        fileName: 'WellHealth-${dayKey(DateTime.now())}.whbackup',
        bytes: bytes,
      ) !=
      null;
}

Future<Uint8List> encodeBackup(
  Journal journal,
  ReadingStore store,
  String password,
) async {
  final salt = List.generate(16, (_) => Random.secure().nextInt(256));
  final payload = {
    'version': 1,
    'profile': journal.profile,
    'records': journal.entries.map((e) => e.toJson()).toList(),
    'pressure': await store.history(),
  };
  final box = await AesGcm.with256bits().encrypt(
    utf8.encode(jsonEncode(payload)),
    secretKey: await derive(password, salt),
  );
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'format': 'wellhealth-1',
        'salt': base64Encode(salt),
        'box': base64Encode(box.concatenation()),
      }),
    ),
  );
}

Future<int?> restore(
  Journal journal,
  ReadingStore store,
  String password,
) async {
  final file = await FilePicker.pickFile();
  if (file == null) return null;
  return restoreBytes(
    journal,
    store,
    password,
    await File(file.path!).readAsBytes(),
  );
}

Future<int> restoreBytes(
  Journal journal,
  ReadingStore store,
  String password,
  Uint8List bytes,
) async {
  final data = jsonDecode(utf8.decode(bytes));
  if (data['format'] != 'wellhealth-1') throw const FormatException();
  final box = SecretBox.fromConcatenation(
    base64Decode(data['box']),
    nonceLength: 12,
    macLength: 16,
  );
  final payload = jsonDecode(
    utf8.decode(
      await AesGcm.with256bits().decrypt(
        box,
        secretKey: await derive(password, base64Decode(data['salt'])),
      ),
    ),
  );
  if (payload['version'] != 1) throw const FormatException();
  final records = (payload['records'] as List)
      .map((e) => Entry.fromJson(e))
      .toList();
  final bp = (payload['pressure'] as List)
      .map((r) => (r['measured'] as int, r['sys'] as int, r['dia'] as int))
      .toList();
  final profile = Map<String, String>.from(payload['profile']);
  int added = 0;
  final signatures = {
    for (final e in journal.entries)
      jsonEncode([
        e.area.name,
        e.time.millisecondsSinceEpoch,
        e.values,
        e.taken,
      ]),
  };
  for (final e in records) {
    if (signatures.add(
      jsonEncode([
        e.area.name,
        e.time.millisecondsSinceEpoch,
        e.values,
        e.taken,
      ]),
    )) {
      await journal.save(
        Entry(journal.newId(), e.area, e.time, e.values, taken: e.taken),
      );
      added++;
    }
  }
  final existing = {
    for (final r in await store.history()) (r['measured'], r['sys'], r['dia']),
  };
  for (final r in bp) {
    if (existing.add(r)) {
      await store.save(DateTime.fromMillisecondsSinceEpoch(r.$1), r.$2, r.$3);
      added++;
    }
  }
  await journal.setProfile({...profile, ...journal.profile});
  return added;
}

Future<void> report(Journal journal, ReadingStore store, String section) async {
  await Printing.sharePdf(
    bytes: await buildReport(journal, store, section),
    filename: 'WellHealth-$section.pdf',
  );
}

Future<Uint8List> buildReport(
  Journal journal,
  ReadingStore store,
  String section,
) async {
  final rows = <String>[];
  if (section == 'Blood pressure') {
    for (final r in await store.history()) {
      rows.add(
        "${DateTime.fromMillisecondsSinceEpoch(r['measured'] as int).toLocal()}   ${r['sys']}/${r['dia']} mmHg",
      );
    }
  } else {
    final area = Area.values.firstWhere((v) => v.title == section);
    for (final e in journal.inArea(area)) {
      rows.add('${dayKey(e.time)}   ${e.display}');
      rows.addAll(
        e.values.entries
            .where((v) => v.key != area.fields.first && v.value.isNotEmpty)
            .map((v) => '${v.key}: ${v.value}'),
      );
      if (e.taken.isNotEmpty) rows.add('Taken: ${e.taken.join(', ')}');
    }
  }
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      maxPages: 500,
      build: (_) => [
        pw.Header(text: 'WellHealth | $section'),
        pw.Text('Personal record - entered by the user'),
        pw.SizedBox(height: 12),
        for (final row in rows)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(row),
          ),
        if (rows.isEmpty) pw.Text('No entries.'),
      ],
    ),
  );
  return doc.save();
}
