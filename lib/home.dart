import 'package:material_ui/material_ui.dart';

import 'journal.dart';
import 'store.dart';
import 'records.dart';
import 'profile.dart';

class Home extends StatefulWidget {
  final Journal j;
  final ReadingStore store;
  final Widget Function() pressure, sharing;
  const Home(
    this.j,
    this.store, {
    required this.pressure,
    required this.sharing,
    super.key,
  });
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Future<List<Map<String, Object?>>> bp = widget.store.history();
  int index = 0;
  Future<void> open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) {
      setState(() {
        bp = widget.store.history();
      });
    }
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: widget.j,
    builder: (c, _) {
      final j = widget.j;
      if (!j.welcomed) return Intro(j);
      final now = DateTime.now();
      final meds = j
          .inArea(Area.medicines)
          .where(
            (e) =>
                e.values['Course status'] == 'Active' &&
                !e.time.isAfter(
                  DateTime(now.year, now.month, now.day, 23, 59, 59),
                ) &&
                ((e.values['End date'] ?? '').isEmpty ||
                    e.values['End date']!.compareTo(dayKey(now)) >= 0),
          );
      final upcoming = j
          .inArea(Area.appointments)
          .reversed
          .where((e) => !e.time.isBefore(now))
          .firstOrNull;
      final weight = j.inArea(Area.weight).firstOrNull;
      final recovery = j.inArea(Area.recovery).firstOrNull;
      Widget tile(
        IconData icon,
        String label,
        String detail,
        VoidCallback tap,
      ) => Card(
        elevation: 0,
        color: Colors.white,
        child: ListTile(
          leading: Icon(icon, color: Theme.of(c).colorScheme.primary),
          title: Text(label),
          subtitle: detail.isEmpty ? null : Text(detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: tap,
        ),
      );
      void area(Area a) => open(RecordsPage(j, a));
      return Scaffold(
        backgroundColor: const Color(0xfff6f5f7),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              label: 'Today',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              label: 'Records',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              label: 'You',
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
            children: [
              Row(
                children: [
                  const Icon(Icons.favorite_rounded, color: Color(0xffb52644)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'WellHealth',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Emergency card',
                    icon: const Icon(Icons.medical_information_outlined),
                    onPressed: () => open(EmergencyPage(j, widget.store)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                ['Today', 'Health records', 'Your WellHealth'][index],
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.5,
                ),
              ),
              const SizedBox(height: 14),
              if (index == 0) ...[
                Text(MaterialLocalizations.of(c).formatFullDate(now)),
                const SizedBox(height: 12),
                tile(
                  Icons.medication_outlined,
                  'Medications',
                  meds.isEmpty
                      ? 'No active courses today'
                      : meds.map((e) => e.title).join(' · '),
                  () => area(Area.medicines),
                ),
                tile(
                  Icons.calendar_today_outlined,
                  'Next appointment',
                  upcoming == null
                      ? 'No upcoming appointments'
                      : '${upcoming.title} · ${moment(c, upcoming.time)}',
                  () => area(Area.appointments),
                ),
                FutureBuilder(
                  future: bp,
                  builder: (c, s) {
                    final r = s.data?.firstOrNull;
                    return tile(
                      Icons.monitor_heart_outlined,
                      'Blood pressure',
                      r == null
                          ? 'Add a reading'
                          : "${r['sys']} / ${r['dia']} mmHg",
                      () => open(widget.pressure()),
                    );
                  },
                ),
                tile(
                  Area.weight.icon,
                  'Weight',
                  weight?.display ?? 'Log your weight',
                  () => area(Area.weight),
                ),
                if (recovery != null)
                  tile(
                    Area.recovery.icon,
                    'Latest recovery note',
                    recovery.title,
                    () => area(Area.recovery),
                  ),
                tile(
                  Icons.contact_emergency_outlined,
                  'Emergency card',
                  'Medical details and call directory',
                  () => open(EmergencyPage(j, widget.store)),
                ),
              ] else if (index == 1) ...[
                tile(
                  Icons.monitor_heart_outlined,
                  'Blood pressure',
                  '',
                  () => open(widget.pressure()),
                ),
                for (final a in Area.values)
                  tile(a.icon, a.title, '', () => area(a)),
              ] else ...[
                tile(
                  Icons.badge_outlined,
                  'Health profile',
                  j.profile['Preferred name'] ?? '',
                  () => open(ProfilePage(j, widget.store)),
                ),
                tile(
                  Icons.people_outline,
                  'Trusted helpers',
                  'Accounts and shared records',
                  () => open(widget.sharing()),
                ),
                tile(
                  Icons.lock_outline,
                  'Privacy & exports',
                  'App PIN, PDF reports and backups',
                  () => open(ToolsPage(j, widget.store)),
                ),
                tile(
                  Icons.help_outline,
                  'Getting started',
                  'Replay the introduction',
                  () => open(Intro(j, replay: true)),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class Intro extends StatefulWidget {
  final Journal j;
  final bool replay;
  const Intro(this.j, {this.replay = false, super.key});
  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  int step = 0;
  late String name = widget.j.profile['Preferred name'] ?? '',
      who = widget.j.profile['For'] ?? 'For myself';
  Future<void> finish(bool save) async {
    if (save) {
      await widget.j.setProfile({
        ...widget.j.profile,
        'Preferred name': name,
        'For': who,
      });
    }
    await widget.j.finishIntro();
    if (widget.replay && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(26),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => finish(false),
              child: const Text('Skip'),
            ),
          ),
          LinearProgressIndicator(value: (step + 1) / 2),
          const SizedBox(height: 40),
          Text(
            step == 0 ? 'Welcome to WellHealth' : 'Your daily routine',
            style: Theme.of(c).textTheme.headlineLarge,
          ),
          const SizedBox(height: 18),
          if (step == 0) ...[
            const Text(
              'Keep health records on this phone. Online sharing is optional and requires your permission.',
            ),
            const SizedBox(height: 18),
            TextFormField(
              initialValue: name,
              onChanged: (v) => name = v,
              decoration: const InputDecoration(
                labelText: 'Preferred name (optional)',
              ),
            ),
            DropdownButton<String>(
              value: who,
              items: [
                for (final v in ['For myself', 'For a loved one'])
                  DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: (v) => setState(() => who = v!),
            ),
          ] else
            const Text(
              'Today shows your next appointment and recent readings. Open Records to log a measurement or manage a course. Under You, choose what appears on the emergency card and export your records.',
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () =>
                step == 0 ? setState(() => step = 1) : finish(true),
            child: Text(step == 0 ? 'Continue' : 'Open WellHealth'),
          ),
        ],
      ),
    ),
  );
}

class PinGate extends StatefulWidget {
  final Journal journal;
  final Widget child;
  const PinGate(this.journal, this.child, {super.key});
  @override
  State<PinGate> createState() => _PinGateState();
}

class _PinGateState extends State<PinGate> with WidgetsBindingObserver {
  late bool locked = widget.journal.pin != null;
  String entered = '', error = '';
  int attempts = 0;
  DateTime? cooldown;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && widget.journal.pin != null) {
      setState(() {
        locked = true;
        entered = '';
      });
    }
  }

  @override
  Widget build(BuildContext c) => Stack(
    children: [
      Offstage(offstage: locked, child: widget.child),
      if (locked)
        Material(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 36),
                    const Text(
                      'Unlock WellHealth',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => entered = v,
                      decoration: InputDecoration(
                        labelText: 'App PIN',
                        errorText: error.isEmpty ? null : error,
                      ),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (cooldown?.isAfter(DateTime.now()) == true) {
                          setState(() => error = 'Try again in a minute.');
                          return;
                        }
                        if (entered == widget.journal.pin) {
                          setState(() {
                            locked = false;
                            attempts = 0;
                            error = '';
                            entered = '';
                          });
                        } else {
                          attempts++;
                          if (attempts % 5 == 0) {
                            cooldown = DateTime.now().add(
                              const Duration(minutes: 1),
                            );
                          }
                          setState(() => error = 'Incorrect PIN.');
                        }
                      },
                      child: const Text('Unlock'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
