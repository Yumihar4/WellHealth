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
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xffeee9e8))),
          ),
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
                                color: index == item.$1 ? _wine : _muted,
                              ),
                              Text(
                                item.$2.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: index == item.$1
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: index == item.$1 ? _wine : _muted,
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
        body: SafeArea(
          bottom: false,
          child: ListView(
            key: PageStorageKey(index),
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
            children: [
              Row(
                children: [
                  const Icon(Icons.favorite_rounded, size: 19, color: _wine),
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
                      backgroundColor: const Color(0xfffaf0ef),
                      foregroundColor: _wine,
                    ),
                    icon: const Icon(Icons.medical_services_outlined, size: 20),
                    onPressed: emergency,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (index == 0)
                Text(
                  MaterialLocalizations.of(c).formatFullDate(now),
                  style: const TextStyle(
                    color: _muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              Text(
                ['Today', 'Health records', 'Your space'][index],
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 46,
                  height: 1.13,
                  letterSpacing: -2,
                  color: Color(0xff271e22),
                ),
              ),
              const SizedBox(height: 18),
              if (index == 0) ...[
                FutureBuilder(
                  future: bp,
                  builder: (c, s) {
                    final r = s.data?.firstOrNull;
                    return _PressureHero(r, () => open(widget.pressure()));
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
      );
    },
  );
}

const _wine = Color(0xffa02346), _muted = Color(0xff695f63);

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
        border: Border(bottom: BorderSide(color: Color(0xffeee9e8))),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xfff6f0ee),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: const Color(0xff764759), size: 21),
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
  Widget build(BuildContext context) {
    final r = reading;
    return Semantics(
      button: true,
      child: Material(
        color: const Color(0xff851d42),
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Stack(
            children: [
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _HeartPrint()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(23, 20, 22, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Blood pressure',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      r == null ? 'Log a reading' : "${r['sys']} / ${r['dia']}",
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 35,
                        height: 1.1,
                        letterSpacing: -1.1,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r == null
                                ? 'Systolic and diastolic'
                                : 'mmHg · ${moment(context, DateTime.fromMillisecondsSinceEpoch(r['measured'] as int))}',
                            style: const TextStyle(
                              color: Color(0xffffe8ee),
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const CircleAvatar(
                          radius: 16,
                          backgroundColor: Colors.white,
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 17,
                            color: _wine,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeartPrint extends CustomPainter {
  const _HeartPrint();
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff641531), Color(0xffac3256)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(Offset.zero & s),
    );
    final center = Offset(s.width * .94, s.height * .38);
    for (var i = 0; i < 9; i++) {
      final k = 24.0 + i * 11;
      final p = Path()
        ..moveTo(center.dx, center.dy + k * .76)
        ..cubicTo(
          center.dx - k * 1.9,
          center.dy - k * .45,
          center.dx - k * .62,
          center.dy - k * 1.36,
          center.dx,
          center.dy - k * .54,
        )
        ..cubicTo(
          center.dx + k * .68,
          center.dy - k * 1.4,
          center.dx + k * 1.82,
          center.dy - k * .42,
          center.dx,
          center.dy + k * .76,
        );
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0x40ffe0df),
      );
    }
  }

  @override
  bool shouldRepaint(_HeartPrint oldDelegate) => false;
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
