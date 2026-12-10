import 'package:material_ui/material_ui.dart';

import 'journal.dart';
import 'records.dart';
import 'store.dart';
import 'portability.dart';

Future<String?> secret(
  BuildContext c,
  String title, {
  int min = 6,
  bool numeric = false,
}) async {
  String input = '';
  return showDialog<String>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(title),
        content: TextField(
          autofocus: true,
          obscureText: true,
          keyboardType: numeric
              ? TextInputType.number
              : TextInputType.visiblePassword,
          onChanged: (s) => set(() => input = s),
          decoration: InputDecoration(
            helperText: numeric
                ? 'At least $min digits'
                : 'At least $min characters',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed:
                input.length >= min &&
                    (!numeric || RegExp(r'^\d+$').hasMatch(input))
                ? () => Navigator.pop(ctx, input)
                : null,
            child: const Text('Continue'),
          ),
        ],
      ),
    ),
  );
}

class ProfilePage extends StatefulWidget {
  final Journal journal;
  final ReadingStore store;
  const ProfilePage(this.journal, this.store, {super.key});
  @override
  State<ProfilePage> createState() => _ProfileState();
}

class _ProfileState extends State<ProfilePage> {
  static const labels = [
    'Name',
    'Preferred name',
    'Age',
    'Blood type (if known)',
    'Allergies',
    'Emergency contact',
    'Emergency phone',
  ];
  late final fields = {
    for (final key in labels)
      key: TextEditingController(text: widget.journal.profile[key]),
  };
  late final shown = {
    for (final key in [...labels, 'Latest blood pressure', 'Latest weight'])
      key: widget.journal.profile['show.$key'] == 'yes',
  };
  @override
  void dispose() {
    for (final v in fields.values) {
      v.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Health profile')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Choose which details appear on your emergency card. It opens inside WellHealth after any PIN lock.',
        ),
        for (final key in labels)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextField(
              controller: fields[key],
              decoration: InputDecoration(labelText: key),
            ),
          ),
        const SizedBox(height: 16),
        Text(
          'Emergency card visibility',
          style: Theme.of(c).textTheme.titleLarge,
        ),
        for (final key in shown.keys)
          SwitchListTile(
            title: Text(key),
            value: shown[key]!,
            onChanged: (v) => setState(() => shown[key] = v),
          ),
        FilledButton(
          onPressed: () async {
            final age = fields['Age']!.text.trim();
            if (age.isNotEmpty &&
                (int.tryParse(age) == null ||
                    int.parse(age) < 0 ||
                    int.parse(age) > 125)) {
              message(c, 'Enter an age from 0 to 125.');
              return;
            }
            await widget.journal.setProfile({
              ...widget.journal.profile,
              for (final e in fields.entries) e.key: e.value.text.trim(),
              for (final e in shown.entries)
                'show.${e.key}': e.value ? 'yes' : 'no',
            });
            if (c.mounted) Navigator.pop(c);
          },
          child: const Text('Save profile'),
        ),
      ],
    ),
  );
}

class EmergencyPage extends StatelessWidget {
  final Journal j;
  final ReadingStore store;
  const EmergencyPage(this.j, this.store, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Emergency card')),
    body: ListenableBuilder(
      listenable: j,
      builder: (c, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Personal medical card',
            style: Theme.of(c).textTheme.headlineMedium,
          ),
          const Text('User-entered details'),
          for (final e in j.profile.entries.where(
            (v) => j.profile['show.${v.key}'] == 'yes' && v.value.isNotEmpty,
          ))
            ListTile(
              title: Text(e.key),
              subtitle: Text(e.value),
              onTap: e.key == 'Emergency phone' ? () => dial(c, e.value) : null,
            ),
          if (j.profile['show.Latest weight'] == 'yes' &&
              j.inArea(Area.weight).isNotEmpty)
            ListTile(
              title: const Text('Latest weight'),
              subtitle: Text(j.inArea(Area.weight).first.display),
            ),
          if (j.profile['show.Latest blood pressure'] == 'yes')
            FutureBuilder(
              future: store.history(),
              builder: (c, s) {
                final r = s.data?.firstOrNull;
                return r == null
                    ? const SizedBox.shrink()
                    : ListTile(
                        title: const Text('Latest blood pressure'),
                        subtitle: Text("${r['sys']}/${r['dia']} mmHg"),
                      );
              },
            ),
          OutlinedButton(
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute(builder: (_) => ProfilePage(j, store)),
            ),
            child: const Text('Choose card details'),
          ),
          const Divider(),
          Text('Call directory', style: Theme.of(c).textTheme.titleLarge),
          for (final e in j.inArea(Area.contacts))
            ListTile(
              title: Text(e.title),
              subtitle: Text(e.values['Phone number'] ?? ''),
              trailing: const Icon(Icons.call_outlined),
              onTap: () => dial(c, e.values['Phone number'] ?? ''),
            ),
          TextButton(
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute(builder: (_) => RecordsPage(j, Area.contacts)),
            ),
            child: const Text('Manage contacts'),
          ),
        ],
      ),
    ),
  );
}

class ToolsPage extends StatefulWidget {
  final Journal j;
  final ReadingStore store;
  const ToolsPage(this.j, this.store, {super.key});
  @override
  State<ToolsPage> createState() => _ToolsState();
}

class _ToolsState extends State<ToolsPage> {
  String section = 'Blood pressure';
  bool busy = false;
  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        message(
          context,
          'Could not complete this action. Check the file and passphrase, then retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Privacy & exports')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SwitchListTile(
          title: const Text('App PIN'),
          subtitle: const Text('Locks WellHealth when you leave the app.'),
          value: widget.j.pin != null,
          onChanged: busy
              ? null
              : (on) => run(() async {
                  final p = await secret(
                    c,
                    on ? 'Choose a PIN' : 'Enter your current PIN',
                    numeric: true,
                  );
                  if (p == null || !c.mounted) return;
                  if (!on && p != widget.j.pin) {
                    message(c, 'Incorrect PIN.');
                    return;
                  }
                  if (on &&
                      await secret(c, 'Confirm PIN', numeric: true) != p) {
                    if (c.mounted) message(c, 'PINs did not match.');
                    return;
                  }
                  await widget.j.setPin(on ? p : null);
                }),
        ),
        const Divider(),
        Text('PDF report', style: Theme.of(c).textTheme.titleLarge),
        const Text('Choose the records to include before sharing.'),
        DropdownButton<String>(
          isExpanded: true,
          value: section,
          items: [
            for (final s in [
              'Blood pressure',
              ...Area.values.map((a) => a.title),
            ])
              DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: (s) => setState(() => section = s!),
        ),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => run(() => report(widget.j, widget.store, section)),
          child: const Text('Export selected report'),
        ),
        const Divider(),
        Text('Encrypted backup', style: Theme.of(c).textTheme.titleLarge),
        const Text(
          'Includes your profile and records. Keep the passphrase somewhere safe. Restoring adds missing entries; review reminders afterward.',
        ),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  final p = await secret(c, 'Backup passphrase', min: 12);
                  if (p == null || !c.mounted) return;
                  if (await secret(c, 'Confirm passphrase', min: 12) != p) {
                    if (c.mounted) message(c, 'Passphrases did not match.');
                    return;
                  }
                  if (await backup(widget.j, widget.store, p) && c.mounted) {
                    message(c, 'Backup saved.');
                  }
                }),
          child: const Text('Save encrypted backup'),
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  final p = await secret(c, 'Restore passphrase', min: 12);
                  if (p == null) return;
                  final n = await restore(widget.j, widget.store, p);
                  if (n != null && c.mounted) {
                    message(c, 'Restored $n entries.');
                  }
                }),
          child: const Text('Restore backup'),
        ),
      ],
    ),
  );
}
