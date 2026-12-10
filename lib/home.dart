import 'journal_style.dart';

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
      void area(Area a) => open(RecordsPage(j, a));
      void emergency() => open(EmergencyPage(j, widget.store));
      Widget row(
        IconData icon,
        String title,
        String subtitle,
        VoidCallback tap,
      ) => _HealthRow(icon, title, subtitle, tap);
      return Scaffold(
        backgroundColor: Colors.white,
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xff193738)),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (final item in [
                  (Icons.wb_sunny_outlined, 'Today'),
                  (Icons.layers_outlined, 'Records'),
                  (Icons.person_outline_rounded, 'You'),
                ].indexed)
                  Expanded(
                    child: Semantics(
                      selected: index == item.$1,
                      button: true,
                      child: InkWell(
                        onTap: () => setState(() => index = item.$1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                item.$2.$1,
                                size: 23,
                                color: index == item.$1
                                    ? const Color(0xffffd3cb)
                                    : Colors.white70,
                              ),
                              Text(
                                item.$2.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: index == item.$1
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: index == item.$1
                                      ? const Color(0xffffd3cb)
                                      : Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xfffff4e6), Color(0xfff5eef8), Color(0xfff6faf7)],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: ListView(
              key: PageStorageKey(index),
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              children: [
                Row(
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        color: clinicalRed,
                        borderRadius: BorderRadius.all(Radius.circular(9)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.monitor_heart_outlined,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'WellHealth',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.9,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Emergency card',
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xffffebed),
                        foregroundColor: clinicalRed,
                      ),
                      icon: const Icon(
                        Icons.medical_services_outlined,
                        size: 20,
                      ),
                      onPressed: emergency,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (index == 0)
                  Text(
                    MaterialLocalizations.of(c).formatFullDate(now),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  [
                    _greeting(now, j.profile['Preferred name']),
                    'Health records',
                    'Your space',
                  ][index],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontWeight: FontWeight.w600,
                    fontSize: 35,
                    height: 1.14,
                    letterSpacing: -1.4,
                    color: journalInk,
                  ),
                ),
                const SizedBox(height: 22),
                if (index == 0) ...[
                  FutureBuilder(
                    future: bp,
                    builder: (c, s) {
                      final r = s.data?.firstOrNull;
                      return _PressureHero(r, () => open(widget.pressure()));
                    },
                  ),
                  const _Section('Quick actions'),
                  LayoutBuilder(
                    builder: (c, box) {
                      final columns =
                          MediaQuery.textScalerOf(c).scale(14) > 22 ||
                              box.maxWidth < 290
                          ? 1
                          : 3;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in [
                            (
                              Area.weight,
                              'Log weight',
                              const Color(0xffe7e0fa),
                            ),
                            (Area.meals, 'Log meal', const Color(0xffe1efdf)),
                            (
                              Area.recovery,
                              'Add note',
                              const Color(0xffffe5cd),
                            ),
                          ])
                            SizedBox(
                              width:
                                  (box.maxWidth - (columns - 1) * 8) / columns,
                              child: Material(
                                color: item.$3,
                                borderRadius: BorderRadius.circular(19),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(19),
                                  onTap: () => open(RecordForm(j, item.$1)),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 14,
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          item.$1.icon,
                                          color: journalInk,
                                          size: 24,
                                        ),
                                        const SizedBox(height: 7),
                                        Text(
                                          item.$2,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const _Section('Daily care'),
                  row(
                    Icons.medication_outlined,
                    'Medications',
                    meds.isEmpty
                        ? 'No active courses'
                        : meds.map((e) => e.title).join(' · '),
                    () => area(Area.medicines),
                  ),
                  row(
                    Icons.event_available_outlined,
                    'Next appointment',
                    upcoming == null
                        ? 'No appointments scheduled'
                        : '${upcoming.title} · ${moment(c, upcoming.time)}',
                    () => area(Area.appointments),
                  ),
                  row(
                    Area.weight.icon,
                    'Weight',
                    weight?.display ?? 'Log your weight',
                    () => area(Area.weight),
                  ),
                  if (recovery != null)
                    row(
                      Area.recovery.icon,
                      'Latest recovery note',
                      recovery.title,
                      () => area(Area.recovery),
                    ),
                ] else if (index == 1) ...[
                  for (final group in [
                    (
                      'Measurements & meals',
                      [Area.weight, Area.meals, Area.foods],
                    ),
                    (
                      'Care & recovery',
                      [
                        Area.medicines,
                        Area.appointments,
                        Area.recovery,
                        Area.visits,
                      ],
                    ),
                    (
                      'Medical history',
                      [Area.hospital, Area.vaccines, Area.contacts],
                    ),
                  ]) ...[
                    _Section(group.$1),
                    if (group.$2.first == Area.weight)
                      row(
                        Icons.monitor_heart_outlined,
                        'Blood pressure',
                        '',
                        () => open(widget.pressure()),
                      ),
                    for (final a in group.$2)
                      row(a.icon, a.title, '', () => area(a)),
                  ],
                ] else ...[
                  row(
                    Icons.badge_outlined,
                    'Health profile',
                    j.profile['Preferred name'] ??
                        'Personal details and card visibility',
                    () => open(ProfilePage(j, widget.store)),
                  ),
                  row(
                    Icons.people_outline,
                    'Trusted helpers',
                    'Manage shared records',
                    () => open(widget.sharing()),
                  ),
                  row(
                    Icons.lock_outline,
                    'Privacy & exports',
                    'App PIN, reports and backups',
                    () => open(ToolsPage(j, widget.store)),
                  ),
                  row(
                    Icons.help_outline,
                    'Getting started',
                    'Replay your introduction',
                    () => open(Intro(j, replay: true)),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

String _greeting(DateTime now, String? name) {
  final greeting = now.hour < 12
      ? 'Good morning'
      : now.hour < 18
      ? 'Good afternoon'
      : 'Good evening';
  return name == null || name.trim().isEmpty
      ? greeting
      : '$greeting, ${name.trim()}';
}

const _muted = Color(0xff536673);

class _Section extends StatelessWidget {
  final String label;
  const _Section(this.label);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -.8,
      ),
    ),
  );
}

class _HealthRow extends StatelessWidget {
  final IconData icon;
  final String label, detail;
  final VoidCallback tap;
  const _HealthRow(this.icon, this.label, this.detail, this.tap);
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: tap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xffe1e8eb))),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xffeef3f5),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: const Color(0xff3d6272), size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                    letterSpacing: -.4,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: const TextStyle(fontSize: 14, color: _muted),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 20, color: _muted),
        ],
      ),
    ),
  );
}

class _PressureHero extends StatelessWidget {
  final Map<String, Object?>? reading;
  final VoidCallback tap;
  const _PressureHero(this.reading, this.tap);
  @override
  Widget build(BuildContext c) {
    final r = reading;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xffe8e3eb)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.all(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.monitor_heart_outlined,
                      color: clinicalRed,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Blood pressure',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: journalInk,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: _muted),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 24,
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
                              color: _muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            r?[entry.key]?.toString() ?? '—',
                            style: const TextStyle(
                              fontSize: 40,
                              height: 1.15,
                              letterSpacing: -1.6,
                              fontWeight: FontWeight.w600,
                              color: journalInk,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xffd7e2e6)),
                const SizedBox(height: 11),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 15, color: _muted),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        r == null
                            ? 'Add your first reading'
                            : '${moment(c, DateTime.fromMillisecondsSinceEpoch(r['measured'] as int))}  ·  mmHg',
                        style: const TextStyle(color: _muted, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
