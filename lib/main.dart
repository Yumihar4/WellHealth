import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'store.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final store = await ReadingStore.open(
      databaseFactory,
      '${await getDatabasesPath()}/wellhealth.db',
    );
    runApp(Tracker(store));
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

class Tracker extends StatelessWidget {
  final ReadingStore store;
  const Tracker(this.store, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'WellHealth',
    theme: ThemeData(colorSchemeSeed: const Color(0xff12665b)),
    home: History(store),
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
    final result = await Navigator.push<(DateTime, int, int)>(
      context,
      MaterialPageRoute(builder: (_) => Editor(row)),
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
    appBar: AppBar(title: const Text('Blood pressure')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: edit,
      icon: const Icon(Icons.add),
      label: const Text('Add reading'),
    ),
    body: FutureBuilder(
      future: rows,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load your readings.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Center(
            child: Text('Add your first blood pressure reading.'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: items.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) return Trend(items.take(10).toList().reversed.toList());
            final row = items[i - 1];
            return Card(
              child: ListTile(
                onTap: () => edit(row),
                title: Text("${row['sys']} / ${row['dia']} mmHg"),
                subtitle: Text(
                  stamp(
                    context,
                    DateTime.fromMillisecondsSinceEpoch(row['measured'] as int),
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
  );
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
    decoration: InputDecoration(labelText: label, suffixText: 'mmHg'),
    keyboardType: TextInputType.number,
    validator: (v) => RegExp(r'^[1-9][0-9]{0,2}$').hasMatch(v?.trim() ?? '')
        ? null
        : 'Enter a positive whole number up to 999.',
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.row == null ? 'Add reading' : 'Edit reading'),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          field('Systolic', sys),
          field('Diastolic', dia),
          const SizedBox(height: 20),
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
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, (
                  date,
                  int.parse(sys.text.trim()),
                  int.parse(dia.text.trim()),
                ));
              }
            },
            child: const Text('Save reading'),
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
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent readings',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text('Systolic (teal) · Diastolic (purple) · mmHg'),
          SizedBox(
            height: 100,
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
        ..color = key == 'sys' ? Colors.teal : Colors.deepPurple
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
