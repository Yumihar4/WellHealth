import 'journal_style.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'journal.dart';
import 'home.dart';
import 'sharing.dart';
import 'alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'store.dart';
import 'pressure_guide.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final store = await ReadingStore.open(
      databaseFactory,
      '${await getDatabasesPath()}/wellhealth.db',
    );
    final journal = Journal(const FlutterSecureStorage());
    await journal.load();
    try {
      await Alerts.init();
      for (final entry in journal.entries.where((e) => e.remind)) {
        await Alerts.update(entry);
      }
    } catch (_) {
      /* Records remain available when Android notifications are unavailable. */
    }
    final sharing = Sharing(journal, store);
    try {
      await sharing.init();
    } catch (_) {
      /* Offline records can open without Firebase. */
    }
    runApp(Tracker(store, journal, sharing));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Could not open your readings. Please restart WellHealth.',
            ),
          ),
        ),
      ),
    );
  }
}

const accent = clinicalRed;
const ink = journalInk;
const soft = journalPaper;
const heading = TextStyle(
  color: ink,
  fontWeight: FontWeight.w700,
  letterSpacing: -1.2,
  fontSize: 32,
);

class Tracker extends StatelessWidget {
  final ReadingStore store;
  final Journal journal;
  final Sharing sharing;
  const Tracker(this.store, this.journal, this.sharing, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'WellHealth',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: accent)
          .copyWith(primary: accent, surface: Colors.white, onSurface: ink),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 24,
          color: journalInk,
        ),
        iconTheme: IconThemeData(color: clinicalRed),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: clinicalRed, width: 1.5),
        ),
        filled: true,
        fillColor: soft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    builder: (c, child) => PinGate(journal, child!),
    home: Home(
      journal,
      store,
      pressure: () => History(store),
      sharing: () => SharingPage(sharing),
    ),
  );
}

class History extends StatefulWidget {
  final ReadingStore store;
  const History(this.store, {super.key});
  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  late Future<List<Map<String, Object?>>> rows = widget.store.history();
  Future<void> change(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) {
        setState(() {
          rows = widget.store.history();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the change. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> edit([Map<String, Object?>? row]) async {
    final result = await showModalBottomSheet<(DateTime, int, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (_) =>
          FractionallySizedBox(heightFactor: .91, child: Editor(row)),
    );
    if (result != null) {
      await change(
        () => widget.store.save(
          result.$1,
          result.$2,
          result.$3,
          id: row?['id'] as int?,
        ),
      );
    }
  }

  Future<void> remove(int id) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this reading?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) await change(() => widget.store.remove(id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff4f7f8),
    body: SafeArea(
      child: FutureBuilder(
        future: rows,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load your readings.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            itemCount: items.isEmpty ? 1 : items.length,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const BackButton(),
                        const Expanded(
                          child: Text(
                            'WellHealth',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.5,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: edit,
                          icon: const Icon(Icons.add, size: 19),
                          label: const Text('Add reading'),
                          style: TextButton.styleFrom(
                            foregroundColor: accent,
                            backgroundColor: Colors.white,
                            minimumSize: const Size(48, 48),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    const JournalHeading(
                      'Blood pressure',
                      Icons.monitor_heart_outlined,
                    ),
                    ReadingSummary(
                      items.firstOrNull,
                      onEdit: items.isEmpty ? null : () => edit(items.first),
                      onDelete: items.isEmpty
                          ? null
                          : () => remove(items.first['id'] as int),
                    ),
                    PressureGuide(items.firstOrNull),
                    if (items.length > 1) ...[
                      const SizedBox(height: 12),
                      Trend(items.take(10).toList().reversed.toList()),
                      const Text(
                        'Earlier readings',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.7,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              }
              final row = items[i];
              return Material(
                color: Colors.white,
                shape: const Border(
                  bottom: BorderSide(color: Color(0xffe7e5e5)),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 16,
                  ),
                  titleTextStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                  onTap: () => edit(row),
                  title: Text("${row['sys']} / ${row['dia']} mmHg"),
                  subtitle: Text(
                    stamp(
                      context,
                      DateTime.fromMillisecondsSinceEpoch(
                        row['measured'] as int,
                      ),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete reading',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => remove(row['id'] as int),
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

class ReadingSummary extends StatelessWidget {
  final Map<String, Object?>? row;
  final VoidCallback? onEdit, onDelete;
  const ReadingSummary(this.row, {this.onEdit, this.onDelete, super.key});
  @override
  Widget build(BuildContext context) {
    final reading = row;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.monitor_heart_outlined, color: accent, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Latest reading',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
                ),
              ),
              if (reading != null)
                PopupMenuButton<String>(
                  tooltip: 'Reading options',
                  icon: const Icon(Icons.more_horiz),
                  onSelected: (v) {
                    if (v == 'edit') {
                      onEdit?.call();
                    } else {
                      onDelete?.call();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit reading')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete reading'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 26),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              for (final entry in const {
                'sys': 'Systolic',
                'dia': 'Diastolic',
              }.entries)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.value,
                      style: const TextStyle(
                        color: Color(0xff65636b),
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      reading?[entry.key]?.toString() ?? '—',
                      style: TextStyle(
                        fontSize: 46,
                        height: 1.15,
                        letterSpacing: -2.5,
                        fontWeight: FontWeight.w600,
                        color: reading == null ? const Color(0xff88848c) : ink,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text('mmHg', style: TextStyle(color: Color(0xff65636b))),
          const SizedBox(height: 20),
          const Divider(height: 1, color: Color(0xffebe9ee)),
          const SizedBox(height: 14),
          Text(
            reading == null
                ? 'Add your first reading to start your history.'
                : stamp(
                    context,
                    DateTime.fromMillisecondsSinceEpoch(
                      reading['measured'] as int,
                    ),
                  ),
            style: const TextStyle(color: Color(0xff57545c)),
          ),
        ],
      ),
    );
  }
}

String stamp(BuildContext context, DateTime date) =>
    '${MaterialLocalizations.of(context).formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';

class Editor extends StatefulWidget {
  final Map<String, Object?>? row;
  const Editor(this.row, {super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  late DateTime date = widget.row == null
      ? DateTime.now()
      : DateTime.fromMillisecondsSinceEpoch(widget.row!['measured'] as int);
  late final sys = TextEditingController(text: widget.row?['sys']?.toString());
  late final dia = TextEditingController(text: widget.row?['dia']?.toString());
  @override
  void dispose() {
    sys.dispose();
    dia.dispose();
    super.dispose();
  }

  Widget field(String label, TextEditingController controller) => TextFormField(
    controller: controller,
    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
    decoration: InputDecoration(labelText: label, suffixText: 'mmHg'),
    keyboardType: TextInputType.number,
    validator: (v) => RegExp(r'^[1-9][0-9]{0,2}$').hasMatch(v?.trim() ?? '')
        ? null
        : 'Enter a positive whole number up to 999.',
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: journalBar(
      context,
      close: true,
      action: 'Save reading',
      onAction: () {
        if (form.currentState!.validate()) {
          Navigator.pop(context, (
            date,
            int.parse(sys.text.trim()),
            int.parse(dia.text.trim()),
          ));
        }
      },
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 40),
        children: [
          JournalHeading(
            widget.row == null ? 'Add reading' : 'Edit reading',
            Icons.monitor_heart_outlined,
          ),
          field('Systolic', sys),
          const SizedBox(height: 14),
          field('Diastolic', dia),
          const SizedBox(height: 20),
          const Text(
            'Measured on',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(stamp(context, date)),
          Wrap(
            children: [
              TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (d != null && mounted) {
                    setState(() {
                      date = DateTime(
                        d.year,
                        d.month,
                        d.day,
                        date.hour,
                        date.minute,
                      );
                    });
                  }
                },
                child: const Text('Change date'),
              ),
              TextButton(
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(date),
                  );
                  if (t != null && mounted) {
                    setState(() {
                      date = DateTime(
                        date.year,
                        date.month,
                        date.day,
                        t.hour,
                        t.minute,
                      );
                    });
                  }
                },
                child: const Text('Change time'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class Trend extends StatelessWidget {
  final List<Map<String, Object?>> readings;
  const Trend(this.readings, {super.key});
  @override
  Widget build(BuildContext context) {
    if (readings.length < 2) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pressure trend', style: Theme.of(context).textTheme.titleLarge),
          const Text('Systolic (red) · Diastolic (gray) · mmHg'),
          SizedBox(
            height: 76,
            width: double.infinity,
            child: CustomPaint(painter: Lines(readings)),
          ),
          const Text('Oldest to newest, by reading'),
        ],
      ),
    );
  }
}

class Lines extends CustomPainter {
  final List<Map<String, Object?>> rows;
  Lines(this.rows);
  @override
  void paint(Canvas canvas, Size size) {
    final values = [
      for (final row in rows) ...[row['sys'] as int, row['dia'] as int],
    ]..sort();
    for (final key in ['sys', 'dia']) {
      final pen = Paint()
        ..color = key == 'sys' ? accent : Colors.blueGrey.shade700
        ..strokeWidth = 2;
      Offset? previous;
      for (var i = 0; i < rows.length; i++) {
        final point = Offset(
          4 + i * (size.width - 8) / (rows.length - 1),
          size.height -
              8 -
              ((rows[i][key] as int) - values.first) *
                  (size.height - 16) /
                  (values.last - values.first == 0
                      ? 1
                      : values.last - values.first),
        );
        if (previous != null) canvas.drawLine(previous, point, pen);
        canvas.drawCircle(point, 3, pen);
        previous = point;
      }
    }
  }

  @override
  bool shouldRepaint(Lines oldDelegate) => oldDelegate.rows != rows;
}
