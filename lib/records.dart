import 'journal_style.dart';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'journal.dart';
import 'alerts.dart';

const choices = <String, List<String>>{
  'Unit': ['kg', 'lb'],
  'Meal status': ['Eaten', 'Planned'],
  'Reminder pattern': ['Once', 'Daily'],
  'Course status': ['Active', 'Completed', 'Discontinued'],
  'Entry type': ['Milestone', 'Symptom', 'Observation', 'Follow-up'],
  'Preference': ['Include', 'Avoid', 'Discuss with clinician'],
};
const dateFields = {
  'End date',
  'Refill date',
  'Recovery start',
  'Follow-up date',
};
Future<DateTime?> pickMoment(BuildContext c, DateTime start) async {
  final day = await showDatePicker(
    context: c,
    initialDate: start,
    firstDate: DateTime(1900),
    lastDate: DateTime(2150),
  );
  if (day == null || !c.mounted) return null;
  final time = await showTimePicker(
    context: c,
    initialTime: TimeOfDay.fromDateTime(start),
  );
  return time == null
      ? null
      : DateTime(day.year, day.month, day.day, time.hour, time.minute);
}

String moment(BuildContext c, DateTime d) =>
    '${MaterialLocalizations.of(c).formatMediumDate(d)} · ${TimeOfDay.fromDateTime(d).format(c)}';
void message(BuildContext c, String text) {
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));
  }
}

Future<bool> confirm(BuildContext c, String title, String action) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
Future<void> dial(BuildContext c, String number) async {
  final trimmed = number.replaceAll(RegExp(r'[ ()-]'), '');
  if (!RegExp(r'^\+?[0-9]{3,18}$').hasMatch(trimmed)) {
    message(c, 'Check the phone number.');
    return;
  }
  if (await confirm(c, 'Open the dialer for $number?', 'Open dialer')) {
    try {
      if (!await launchUrl(Uri(scheme: 'tel', path: trimmed))) {
        throw StateError('Unavailable');
      }
    } catch (_) {
      if (c.mounted) message(c, 'No dialer is available on this device.');
    }
  }
}

class RecordsPage extends StatefulWidget {
  final Journal journal;
  final Area area;
  const RecordsPage(this.journal, this.area, {super.key});
  @override
  State<RecordsPage> createState() => _RecordsState();
}

class _RecordsState extends State<RecordsPage> {
  String search = '';
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.journal,
    builder: (c, _) {
      final all = widget.journal.inArea(widget.area);
      final records = all
          .where(
            (e) => e.values.values
                .join(' ')
                .toLowerCase()
                .contains(search.toLowerCase()),
          )
          .toList();
      void edit([Entry? e]) {
        Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) =>
                RecordForm(widget.journal, widget.area, existing: e),
          ),
        );
      }

      return Scaffold(
        appBar: journalBar(c, action: 'Add entry', onAction: edit),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 40),
          children: [
            JournalHeading(widget.area.title, widget.area.icon),
            if (all.isNotEmpty)
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search entries',
                ),
                onChanged: (s) => setState(() => search = s),
              ),
            if (widget.area == Area.weight && all.length > 1) WeightTrend(all),
            if (widget.area == Area.meals)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Logged today · ${all.where((e) => dayKey(e.time) == dayKey(DateTime.now()) && e.values['Meal status'] != 'Planned').fold<double>(0, (t, e) => t + (e.calories ?? 0)).round()} estimated kcal',
                ),
              ),
            if (records.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: journalPaper,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      all.isEmpty ? 'No entries yet' : 'No matches',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      all.isEmpty
                          ? 'Use Add entry to start your history.'
                          : 'Try another search.',
                    ),
                  ],
                ),
              ),
            for (final e in records)
              Card(
                elevation: 0,
                margin: const EdgeInsets.only(top: 10),
                color: journalPaper,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  shape: const Border(),
                  collapsedShape: const Border(),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 5,
                  ),
                  title: Text(
                    e.display,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(moment(c, e.time)),
                  childrenPadding: const EdgeInsets.all(14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final v in e.values.entries.where(
                      (p) => p.key != e.area.fields.first && p.value.isNotEmpty,
                    ))
                      Text('${v.key} · ${v.value}'),
                    for (final nutrient in ['Sodium', 'Phosphorus'])
                      if ((double.tryParse(
                                e.values['$nutrient %DV per label serving'] ??
                                    '',
                              ) ??
                              0) >=
                          20)
                        Text(
                          '$nutrient is high per labeled serving (FDA 20% DV guide). Review your personal plan with your clinician.',
                        ),
                    if (e.calories != null)
                      Text('Estimated energy · ${e.calories!.round()} kcal'),
                    if (e.remind)
                      const Text('Reminder requested for the recorded time'),
                    if (e.taken.isNotEmpty)
                      Text('Taken · ${e.taken.join(', ')}'),
                    Wrap(
                      children: [
                        if (e.area == Area.contacts)
                          TextButton(
                            onPressed: () =>
                                dial(c, e.values['Phone number'] ?? ''),
                            child: const Text('Open dialer'),
                          ),
                        if (e.area == Area.medicines &&
                            e.values['Course status'] == 'Active')
                          TextButton(
                            onPressed: () async {
                              final now = DateTime.now();
                              final label = now
                                  .toIso8601String()
                                  .substring(0, 16)
                                  .replaceAll('T', ' ');
                              if (e.taken.contains(label)) return;
                              await widget.journal.save(
                                Entry(
                                  e.id,
                                  e.area,
                                  e.time,
                                  e.values,
                                  remind: e.remind,
                                  taken: [...e.taken, label],
                                ),
                              );
                            },
                            child: const Text('Mark dose taken'),
                          ),
                        TextButton(
                          onPressed: () => edit(e),
                          child: const Text('Edit'),
                        ),
                        TextButton(
                          onPressed: () async {
                            if (await confirm(
                              c,
                              'Delete this entry?',
                              'Delete',
                            )) {
                              await Alerts.cancel(e);
                              await widget.journal.remove(e);
                            }
                          },
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

class WeightTrend extends StatelessWidget {
  final List<Entry> entries;
  const WeightTrend(this.entries, {super.key});
  @override
  Widget build(BuildContext c) {
    final unit = entries.first.values['Unit'];
    final series = entries.take(8).toList().reversed.map((e) {
      final n = double.tryParse(e.title) ?? 0;
      return e.values['Unit'] == unit
          ? n
          : unit == 'kg'
          ? n * .45359237
          : n / .45359237;
    }).toList();
    final lo = series.reduce((a, b) => a < b ? a : b),
        hi = series.reduce((a, b) => a > b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Weight trend · $unit'),
            Text(
              '${series.first.toStringAsFixed(1)} → ${series.last.toStringAsFixed(1)}',
            ),
            SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final n in series)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height: hi == lo ? 24 : 8 + 44 * (n - lo) / (hi - lo),
                        decoration: BoxDecoration(
                          color: Theme.of(c).colorScheme.primary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Text('Oldest to newest'),
          ],
        ),
      ),
    );
  }
}

class RecordForm extends StatefulWidget {
  final Journal journal;
  final Area area;
  final Entry? existing;
  const RecordForm(this.journal, this.area, {this.existing, super.key});
  @override
  State<RecordForm> createState() => _RecordFormState();
}

class _RecordFormState extends State<RecordForm> {
  final form = GlobalKey<FormState>();
  late DateTime time = widget.existing?.time ?? DateTime.now();
  late final fields = {
    for (final f in widget.area.fields)
      f: TextEditingController(
        text: widget.existing?.values[f] ?? choices[f]?.first ?? '',
      ),
  };
  late bool remind = widget.existing?.remind ?? false;
  bool busy = false;
  @override
  void dispose() {
    for (final v in fields.values) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || busy) return;
    if (remind &&
        fields['Reminder pattern']?.text != 'Daily' &&
        !time.isAfter(DateTime.now())) {
      message(context, 'Choose a future date and time for this reminder.');
      return;
    }
    final values = {for (final f in fields.entries) f.key: f.value.text.trim()};
    if (values['End date'] case final String end
        when end.isNotEmpty && end.compareTo(dayKey(time)) < 0) {
      message(context, 'Course end must be on or after the start.');
      return;
    }
    setState(() => busy = true);
    try {
      if (remind && !await Alerts.allow()) {
        if (mounted) {
          message(
            context,
            'Notifications are off. Enable them or turn off the reminder to save.',
          );
        }
        return;
      }
      final e = Entry(
        widget.existing?.id ?? widget.journal.newId(),
        widget.area,
        time,
        values,
        remind: remind,
        taken: widget.existing?.taken ?? [],
      );
      await widget.journal.save(e);
      try {
        await Alerts.update(e);
      } catch (_) {
        if (mounted) {
          message(
            context,
            'Entry saved. Android could not schedule the reminder.',
          );
        }
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        message(context, 'Could not save this entry. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: journalBar(
      c,
      action: 'Save entry',
      onAction: busy ? null : save,
      close: true,
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 40),
        children: [
          JournalHeading(
            widget.existing == null
                ? 'Add ${_entryName(widget.area)}'
                : 'Edit ${_entryName(widget.area)}',
            widget.area.icon,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            tileColor: journalPaper,
            leading: const Icon(Icons.event_outlined, color: clinicalRed),
            title: Text(moment(c, time)),
            trailing: const Icon(Icons.edit_calendar_outlined),
            onTap: () async {
              final t = await pickMoment(c, time);
              if (t != null) setState(() => time = t);
            },
          ),
          const SizedBox(height: 18),
          for (final f in widget.area.fields.where(
            (f) =>
                f != "Daily times" ||
                fields["Reminder pattern"]?.text == "Daily",
          )) ...[
            if (_sectionStarts[f] != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
                child: Text(
                  _sectionStarts[f]!,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -.5,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: choices.containsKey(f)
                  ? DropdownButtonFormField<String>(
                      initialValue: fields[f]!.text,
                      decoration: InputDecoration(labelText: f),
                      items: [
                        for (final v in choices[f]!)
                          DropdownMenuItem(value: v, child: Text(v)),
                      ],
                      onChanged: (v) => setState(() {
                        fields[f]!.text = v!;
                      }),
                    )
                  : TextFormField(
                      keyboardType: f == 'Phone number'
                          ? TextInputType.phone
                          : [
                                  'Weight',
                                  'Portion in grams',
                                  'Calories per 100 g',
                                ].contains(f) ||
                                f.contains('%DV')
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : null,
                      maxLines:
                          f.toLowerCase().contains('notes') ||
                              f.contains('instructions')
                          ? 3
                          : 1,
                      controller: fields[f],
                      readOnly: dateFields.contains(f),
                      onTap: !dateFields.contains(f)
                          ? null
                          : () async {
                              final d = await showDatePicker(
                                context: c,
                                initialDate:
                                    DateTime.tryParse(fields[f]!.text) ?? time,
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2150),
                              );
                              if (d != null) fields[f]!.text = dayKey(d);
                            },
                      decoration: InputDecoration(
                        labelText: f,
                        helperText: f == 'Daily times'
                            ? '24-hour times, for example 08:00, 20:00'
                            : null,
                        suffixIcon: dateFields.contains(f)
                            ? IconButton(
                                tooltip: 'Clear date',
                                icon: const Icon(Icons.clear),
                                onPressed: fields[f]!.clear,
                              )
                            : null,
                      ),
                      validator: (v) {
                        final text = v?.trim() ?? '';
                        if (text.isEmpty &&
                            (f == widget.area.fields.first ||
                                [
                                  'Phone number',
                                  'Prescribed dose',
                                  'Prescribed frequency',
                                  'Portion in grams',
                                  'Calories per 100 g',
                                  'Nutrition source',
                                ].contains(f))) {
                          return 'Enter ${f.toLowerCase()}.';
                        }
                        if ([
                          'Weight',
                          'Portion in grams',
                          'Calories per 100 g',
                        ].contains(f)) {
                          final n = double.tryParse(text);
                          if (n == null ||
                              !n.isFinite ||
                              n < 0 ||
                              (n == 0 && f != 'Calories per 100 g') ||
                              n > 100000) {
                            return 'Enter a valid amount.';
                          }
                        }
                        if (f.contains('%DV') &&
                            text.isNotEmpty &&
                            (double.tryParse(text) == null ||
                                !double.parse(text).isFinite ||
                                double.parse(text) < 0)) {
                          return 'Enter the percentage from the label.';
                        }
                        if (f == 'Daily times' &&
                            fields['Reminder pattern']?.text == 'Daily' &&
                            !RegExp(
                              r'^(?:[01][0-9]|2[0-3]):[0-5][0-9](?:,\s*(?:[01][0-9]|2[0-3]):[0-5][0-9]){0,7}$',
                            ).hasMatch(text)) {
                          return 'Enter up to eight times as HH:mm.';
                        }
                        if (f == 'Phone number' &&
                            !RegExp(r'^\+?[0-9]{3,18}$').hasMatch(
                              text.replaceAll(RegExp(r'[ ()-]'), ''),
                            )) {
                          return 'Enter a valid phone number.';
                        }
                        return null;
                      },
                    ),
            ),
          ],
          if (widget.area == Area.meals)
            const Text(
              'Use a food label or a named nutrition reference for calories per 100 g. For kidney-related restrictions, record sodium or phosphorus information from that source and follow your clinician’s individual advice.',
            ),
          if ([Area.appointments, Area.medicines].contains(widget.area))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Remind me at the selected time'),
              subtitle: const Text(
                'Daily courses with an end date schedule up to 30 days ahead. Reopen the app to refresh. Android may delay delivery.',
              ),
              value: remind,
              onChanged: (v) => setState(() => remind = v),
            ),
        ],
      ),
    ),
  );
}

String _entryName(Area area) => switch (area) {
  Area.weight => 'weight',
  Area.medicines => 'medication',
  Area.appointments => 'appointment',
  Area.meals => 'meal',
  Area.foods => 'food preference',
  Area.recovery => 'recovery note',
  Area.visits => 'visit',
  Area.vaccines => 'vaccination',
  Area.hospital => 'hospital stay',
  Area.contacts => 'contact',
};

const _sectionStarts = {
  'Reminder pattern': 'Schedule',
  'Pharmacy': 'Refills',
  'Meal status': 'Meal details',
  'Sodium %DV per label serving': 'Nutrition label',
  'Restrictions or instructions': 'Care plan',
  'Clinician instructions': 'Care plan',
};
