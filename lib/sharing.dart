import 'journal_style.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'journal.dart';
import 'store.dart';
import 'records.dart';

// Enable only for a project whose owner/helper rules have been deployed.
const localSharing = bool.fromEnvironment('WELLHEALTH_LOCAL_FIREBASE');
const sharingEnabled =
    localSharing || bool.fromEnvironment('WELLHEALTH_LIVE_SHARING');
final sectionNames = {
  'bp': 'Blood pressure',
  for (final a in Area.values) a.name: a.title,
};

class Sharing extends ChangeNotifier {
  final Journal j;
  final ReadingStore store;
  Sharing(this.j, this.store);
  bool ready = false, enabled = false, running = false;
  String status = 'Stored on this phone';
  Timer? timer;
  late FirebaseApp app;
  FirebaseFirestore get db => FirebaseFirestore.instanceFor(app: app);
  FirebaseAuth get auth => FirebaseAuth.instanceFor(app: app);
  Future<void> init() async {
    if (!sharingEnabled) return;
    app = localSharing
        ? await Firebase.initializeApp(
            name: 'WellHealthLocal',
            options: const FirebaseOptions(
              apiKey: 'demo-key',
              appId: '1:123456789:android:1234567890abcdef',
              messagingSenderId: '123456789',
              projectId: 'demo-wellhealth',
            ),
          )
        : await Firebase.initializeApp();
    if (localSharing) {
      await auth.useAuthEmulator('10.0.2.2', 9099);
      db.settings = const Settings(
        host: '10.0.2.2:8080',
        sslEnabled: false,
        persistenceEnabled: false,
      );
    }
    if (!localSharing) {
      db.settings = const Settings(persistenceEnabled: false);
    }
    ready = true;
    enabled =
        await j.storage.read(key: 'syncOwner') == auth.currentUser?.uid &&
        auth.currentUser != null;
    j.addListener(queue);
    store.addListener(queue);
    timer = Timer.periodic(const Duration(minutes: 2), (_) => queue());
    queue();
  }

  void queue() {
    if (ready && enabled && !running) unawaited(sync());
  }

  Future<void> enable(bool yes) async {
    final id = auth.currentUser!.uid;
    final bound = await j.storage.read(key: 'boundOwner');
    if (yes && bound != null && bound != id) {
      throw StateError('These records belong to another account.');
    }
    if (yes) await j.storage.write(key: 'boundOwner', value: id);
    await j.storage.write(key: 'syncOwner', value: yes ? id : null);
    enabled = yes;
    status = yes ? 'Waiting to sync' : 'Sync paused';
    notifyListeners();
    queue();
  }

  Future<void> sync() async {
    final uid = auth.currentUser?.uid;
    if (uid == null || running || !enabled) return;
    running = true;
    status = 'Syncing';
    notifyListeners();
    try {
      final root = db.collection('wellhealth').doc(uid).collection('sections');
      for (final k in sectionNames.keys) {
        if (!enabled || auth.currentUser?.uid != uid) break;
        final local = k == 'bp'
            ? await store.history()
            : j.inArea(Area.values.byName(k)).map((e) => e.toJson()).toList();
        final payload = jsonEncode(local);
        final key = 'base.$uid.$k';
        final base = await j.storage.read(key: key);
        final ref = root.doc(k);
        final merged = await db.runTransaction<String>((tx) async {
          final old = (await tx.get(ref)).data()?['payload'] as String?;
          if (old == null || old == base || old == payload) {
            if (old != payload) tx.set(ref, {'payload': payload});
            return payload;
          }
          if (base == payload || base == null && local.isEmpty) return old;
          throw StateError(
            'Conflicting changes in ${sectionNames[k]}. Both copies were kept.',
          );
        });
        if (merged != payload) {
          // Recheck before applying changes fetched over a slow network.
          final current = k == 'bp'
              ? await store.history()
              : j.inArea(Area.values.byName(k)).map((e) => e.toJson()).toList();
          if (jsonEncode(current) != payload) {
            throw StateError('Records changed during sync. Retry.');
          }
          final incoming = jsonDecode(merged) as List;
          if (k == 'bp') {
            await store.db.transaction((tx) async {
              await tx.delete('readings');
              for (final row in incoming) {
                await tx.insert('readings', Map<String, Object?>.from(row));
              }
            });
          } else {
            final area = Area.values.byName(k);
            final entries = incoming.map((r) => Entry.fromJson(r)).toList();
            if (entries.any((e) => e.area != area)) {
              throw const FormatException();
            }
            for (final e in entries) {
              if (j.entries.any((o) => o.id == e.id && o.area != area)) {
                throw StateError('Record identifier conflict');
              }
              await j.save(e);
            }
            final ids = entries.map((e) => e.id).toSet();
            for (final e in j.inArea(area).where((e) => !ids.contains(e.id))) {
              await j.remove(e);
            }
          }
        }
        await j.storage.write(key: key, value: merged);
      }
      status =
          'Last synced ${DateTime.now().toLocal().toString().substring(0, 16)}';
    } on StateError catch (e) {
      status = e.message;
    } catch (_) {
      status = 'Sync pending. Check your connection and project access.';
    } finally {
      running = false;
      notifyListeners();
    }
  }
}

class SharingPage extends StatefulWidget {
  final Sharing sharing;
  const SharingPage(this.sharing, {super.key});
  @override
  State<SharingPage> createState() => _SharingState();
}

class _SharingState extends State<SharingPage> {
  final email = TextEditingController(),
      password = TextEditingController(),
      helper = TextEditingController(),
      owner = TextEditingController();
  final sections = <String>{};
  bool busy = false;
  @override
  void dispose() {
    for (final v in [email, password, helper, owner]) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } on FirebaseException catch (e) {
      if (mounted) message(context, 'Firebase: ${e.code}');
    } catch (_) {
      if (mounted) {
        message(
          context,
          'Could not complete the request. Check the account and access settings.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.sharing;
    return Scaffold(
      appBar: journalBar(c),
      body: !s.ready
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Live sharing is unavailable in this build. Your records stay on this phone.',
              ),
            )
          : ListenableBuilder(
              listenable: s,
              builder: (c, _) {
                final u = s.auth.currentUser;
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const JournalHeading(
                      'Trusted helpers',
                      Icons.people_outline,
                    ),
                    if (localSharing)
                      const ListTile(
                        leading: Icon(Icons.computer),
                        title: Text('Local sharing test'),
                        subtitle: Text(
                          'Use made-up accounts and sample records. This test service runs on your PC.',
                        ),
                      ),
                    if (u == null) ...[
                      TextField(
                        controller: email,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      TextField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                        ),
                      ),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                await s.auth.signInWithEmailAndPassword(
                                  email: email.text.trim(),
                                  password: password.text,
                                );
                                password.clear();
                              }),
                        child: const Text('Sign in'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                await s.auth.createUserWithEmailAndPassword(
                                  email: email.text.trim(),
                                  password: password.text,
                                );
                                password.clear();
                              }),
                        child: const Text('Create account'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                await s.auth.sendPasswordResetEmail(
                                  email: email.text.trim(),
                                );
                                if (c.mounted) {
                                  message(
                                    c,
                                    'Check your email for recovery instructions.',
                                  );
                                }
                              }),
                        child: const Text('Reset password'),
                      ),
                    ] else ...[
                      Text(u.email ?? ''),
                      const Text('Your sharing ID'),
                      SelectableText(u.uid),
                      SwitchListTile(
                        title: const Text('Sync my health records'),
                        subtitle: Text(s.status),
                        value: s.enabled,
                        onChanged: busy || s.running
                            ? null
                            : (v) => run(() async {
                                if (v &&
                                    !await confirm(
                                      c,
                                      'Upload your tracker records to your private account?',
                                      'Enable sync',
                                    )) {
                                  return;
                                }
                                await s.enable(v);
                              }),
                      ),
                      if (s.enabled) ...[
                        const Divider(),
                        const Text(
                          'Give a trusted person read access. Ask them for their sharing ID and select the records they may see.',
                        ),
                        TextField(
                          controller: helper,
                          decoration: const InputDecoration(
                            labelText: 'Helper sharing ID',
                          ),
                        ),
                        for (final entry in sectionNames.entries)
                          CheckboxListTile(
                            title: Text(entry.value),
                            value: sections.contains(entry.key),
                            onChanged: (v) => setState(
                              () => v == true
                                  ? sections.add(entry.key)
                                  : sections.remove(entry.key),
                            ),
                          ),
                        FilledButton(
                          onPressed: busy || sections.isEmpty
                              ? null
                              : () => run(() async {
                                  final id = helper.text.trim();
                                  if (id.isEmpty ||
                                      id == u.uid ||
                                      id.contains('/')) {
                                    throw const FormatException();
                                  }
                                  await s.db
                                      .doc('wellhealth/${u.uid}/helpers/$id')
                                      .set({'sections': sections.toList()});
                                  if (c.mounted) {
                                    message(
                                      c,
                                      'Permissions saved. Give your sharing ID to your helper.',
                                    );
                                  }
                                }),
                          child: const Text('Save helper permissions'),
                        ),
                      ],
                      StreamBuilder(
                        stream: s.db
                            .collection('wellhealth/${u.uid}/helpers')
                            .snapshots(),
                        builder: (c, snap) => Column(
                          children: [
                            for (final grant
                                in snap.data?.docs ??
                                    <
                                      QueryDocumentSnapshot<
                                        Map<String, dynamic>
                                      >
                                    >[])
                              ListTile(
                                title: Text(grant.id),
                                subtitle: Text(
                                  (grant.data()['sections'] as List)
                                      .map((v) => sectionNames[v])
                                      .join(', '),
                                ),
                                trailing: TextButton(
                                  onPressed: () =>
                                      run(() => grant.reference.delete()),
                                  child: const Text('Revoke'),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Divider(),
                      TextField(
                        controller: owner,
                        decoration: const InputDecoration(
                          labelText: 'Record owner’s sharing ID',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                final id = owner.text.trim();
                                if (id.isEmpty || id.contains('/')) return;
                                final grant = await s.db
                                    .doc('wellhealth/$id/helpers/${u.uid}')
                                    .get(
                                      const GetOptions(source: Source.server),
                                    );
                                if (!grant.exists) {
                                  throw StateError('No access');
                                }
                                final permitted = List<String>.from(
                                  grant.data()!['sections'],
                                );
                                if (!c.mounted) return;
                                await Navigator.push(
                                  c,
                                  MaterialPageRoute(
                                    builder: (ctx) => Scaffold(
                                      appBar: AppBar(
                                        title: const Text('Shared records'),
                                      ),
                                      body: ListView(
                                        children: [
                                          for (final key in permitted)
                                            ExpansionTile(
                                              title: Text(
                                                sectionNames[key] ?? key,
                                              ),
                                              children: [
                                                StreamBuilder(
                                                  stream: s.db
                                                      .doc(
                                                        'wellhealth/$id/sections/$key',
                                                      )
                                                      .snapshots(),
                                                  builder: (c, snap) {
                                                    if (snap.hasError) {
                                                      return const ListTile(
                                                        title: Text(
                                                          'Access unavailable',
                                                        ),
                                                      );
                                                    }
                                                    if (!snap.hasData ||
                                                        snap
                                                            .data!
                                                            .metadata
                                                            .isFromCache) {
                                                      return const ListTile(
                                                        title: Text(
                                                          'Checking access online…',
                                                        ),
                                                      );
                                                    }
                                                    final rows = jsonDecode(
                                                      snap.data!
                                                              .data()?['payload'] ??
                                                          '[]',
                                                    ) as List;
                                                    return Column(
                                                      children: [
                                                        if (rows.isEmpty)
                                                          const ListTile(
                                                            title: Text(
                                                              'No entries',
                                                            ),
                                                          ),
                                                        for (final r in rows)
                                                          ListTile(
                                                            title: Text(
                                                              key == 'bp'
                                                                  ? "${r['sys']}/${r['dia']} mmHg"
                                                                  : Entry.fromJson(
                                                                      r,
                                                                    ).display,
                                                            ),
                                                            subtitle: Text(
                                                              key == 'bp'
                                                                  ? moment(
                                                                      c,
                                                                      DateTime.fromMillisecondsSinceEpoch(
                                                                        r['measured'],
                                                                      ),
                                                                    )
                                                                  : Entry.fromJson(
                                                                          r,
                                                                        )
                                                                        .values
                                                                        .entries
                                                                        .map(
                                                                          (e) =>
                                                                              '${e.key}: ${e.value}',
                                                                        )
                                                                        .join(
                                                                          '\n',
                                                                        ),
                                                            ),
                                                          ),
                                                      ],
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                        child: const Text('View records shared with me'),
                      ),
                      TextButton(
                        onPressed: busy || s.running
                            ? null
                            : () => run(() async {
                                await s.enable(false);
                                await s.auth.signOut();
                              }),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }
}
