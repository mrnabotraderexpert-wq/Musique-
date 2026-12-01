import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ======== À MODIFIER ========
const supabaseUrl = 'https://acuidfcrvyqrnwsessvl.supabase.co';
const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFjdWlkZmNydnlxcm53c2Vzc3ZsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYxMzY5MjgsImV4cCI6MjExMTcxMjkyOH0.9vTQiFFcxjSK7-8xAhgmHpBfMNi3qfYV0BXyYteZt5Y'; // clé "anon", PAS la service_role
const payNumber = 'XX XX XX XX'; // numéro Orange Money / Moov Money
const whatsappNumber = '+223 XX XX XX XX';
// ============================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const MusiqueApp());
}

SupabaseClient get sb => Supabase.instance.client;
final credits = ValueNotifier<int?>(null);

Future<void> refreshCredits() async {
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return;
  try {
    final r =
        await sb.from('profiles').select('credits').eq('id', uid).maybeSingle();
    credits.value = r?['credits'] as int?;
  } catch (_) {}
}

void snack(BuildContext context, String msg) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

void showBuyDialog(BuildContext context) {
  final email = sb.auth.currentUser?.email ?? '';
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Acheter des crédits'),
      content: Text(
        '1. Envoie ton paiement par Orange Money ou Moov Money au $payNumber.\n\n'
        '2. Envoie la capture du paiement et ton email ($email) sur WhatsApp : $whatsappNumber.\n\n'
        '3. Tes crédits sont ajoutés après vérification.\n\n'
        '1 crédit = 1 chanson.',
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('OK'))
      ],
    ),
  );
}

class MusiqueApp extends StatelessWidget {
  const MusiqueApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Musique IA',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        home: StreamBuilder<AuthState>(
          stream: sb.auth.onAuthStateChange,
          builder: (context, snap) => sb.auth.currentSession == null
              ? const AuthPage()
              : const HomePage(),
        ),
      );
}

// ---------------- Connexion ----------------
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  Future<void> _go(bool signUp) async {
    setState(() => _busy = true);
    try {
      if (signUp) {
        await sb.auth.signUp(email: _email.text.trim(), password: _pass.text);
        if (sb.auth.currentSession == null) {
          snack(context, 'Compte créé. Vérifie ton email puis connecte-toi.');
        }
      } else {
        await sb.auth
            .signInWithPassword(email: _email.text.trim(), password: _pass.text);
      }
    } on AuthException catch (e) {
      snack(context, e.message);
    } catch (_) {
      snack(context, 'Erreur réseau. Réessaie.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.music_note, size: 64),
                  const SizedBox(height: 8),
                  const Text('Musique IA',
                      style:
                          TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'Email', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Mot de passe (6 caractères min.)',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : () => _go(false),
                      child: const Text('Se connecter'),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _go(true),
                    child: const Text('Créer un compte (2 crédits offerts)'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

// ---------------- Accueil ----------------
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    refreshCredits();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Musique IA'),
          actions: [
            ValueListenableBuilder<int?>(
              valueListenable: credits,
              builder: (_, v, __) => TextButton.icon(
                onPressed: () => showBuyDialog(context),
                icon: const Icon(Icons.bolt),
                label: Text('${v ?? '-'} crédits'),
              ),
            ),
            IconButton(
              onPressed: () => sb.auth.signOut(),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: IndexedStack(
          index: _tab,
          children: [
            CreatePage(onCreated: () => setState(() => _tab = 1)),
            const LibraryPage(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.music_note), label: 'Créer'),
            NavigationDestination(
                icon: Icon(Icons.library_music), label: 'Mes chansons'),
          ],
        ),
      );
}

// ---------------- Créer ----------------
class CreatePage extends StatefulWidget {
  final VoidCallback onCreated;
  const CreatePage({super.key, required this.onCreated});
  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  static const genres = {
    'Afro pop': 'afropop',
    'Afrobeat': 'afrobeat',
    'Hip-hop': 'hip hop',
    'Reggae': 'reggae',
    'Gospel': 'gospel',
    'Mandingue': 'mandingue, west african folk',
    'Pop': 'pop',
    'R&B': 'rnb',
  };
  static const moods = {
    'Joyeux': 'happy',
    'Triste': 'sad',
    'Énergique': 'energetic',
    'Calme': 'calm',
    'Romantique': 'romantic',
  };
  static const instruments = {
    'Kora': 'kora',
    'Djembé': 'djembe',
    'Balafon': 'balafon',
    'Ngoni': 'ngoni',
    'Guitare': 'guitar',
    'Piano': 'piano',
    'Flûte': 'flute',
    'Batterie': 'drums',
    'Basse': 'bass',
  };

  final _title = TextEditingController();
  final _lyrics = TextEditingController();
  String _genre = 'Afro pop';
  String _mood = 'Joyeux';
  final Set<String> _instr = {'Djembé'};
  String _voice = 'female voice';
  bool _busy = false;

  String _tags() => [
        genres[_genre],
        moods[_mood],
        ..._instr.map((i) => instruments[i]),
        _voice,
      ].where((t) => t != null && t.isNotEmpty).join(',');

  Future<void> _submit() async {
    final instrumental = _voice == 'instrumental';
    final lyrics = instrumental ? '[Instrumental]' : _lyrics.text.trim();
    if (_title.text.trim().isEmpty || lyrics.isEmpty) {
      snack(context, 'Ajoute un titre et des paroles.');
      return;
    }
    setState(() => _busy = true);
    try {
      await sb.rpc('request_song', params: {
        'p_title': _title.text.trim(),
        'p_lyrics': lyrics,
        'p_tags': _tags(),
      });
      await refreshCredits();
      _title.clear();
      _lyrics.clear();
      snack(context, 'Demande envoyée ! Ta chanson sera prête dans quelques minutes.');
      widget.onCreated();
    } on PostgrestException catch (e) {
      if (e.message.contains('credits_insuffisants')) {
        snack(context, 'Plus de crédits.');
        if (mounted) showBuyDialog(context);
      } else {
        snack(context, e.message);
      }
    } catch (_) {
      snack(context, 'Erreur réseau. Réessaie.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(
                labelText: 'Titre', border: OutlineInputBorder()),
          ),
          _label('Voix'),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'female voice', label: Text('Femme')),
              ButtonSegment(value: 'male voice', label: Text('Homme')),
              ButtonSegment(value: 'instrumental', label: Text('Sans voix')),
            ],
            selected: {_voice},
            onSelectionChanged: (s) => setState(() => _voice = s.first),
          ),
          if (_voice != 'instrumental') ...[
            _label('Paroles'),
            TextField(
              controller: _lyrics,
              minLines: 6,
              maxLines: 14,
              decoration: const InputDecoration(
                hintText: '[Verse]\nTes paroles ici...\n\n[Chorus]\nLe refrain...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          _label('Style'),
          Wrap(
            spacing: 8,
            children: genres.keys
                .map((g) => ChoiceChip(
                      label: Text(g),
                      selected: _genre == g,
                      onSelected: (_) => setState(() => _genre = g),
                    ))
                .toList(),
          ),
          _label('Ambiance'),
          Wrap(
            spacing: 8,
            children: moods.keys
                .map((m) => ChoiceChip(
                      label: Text(m),
                      selected: _mood == m,
                      onSelected: (_) => setState(() => _mood = m),
                    ))
                .toList(),
          ),
          _label('Instruments'),
          Wrap(
            spacing: 8,
            children: instruments.keys
                .map((i) => FilterChip(
                      label: Text(i),
                      selected: _instr.contains(i),
                      onSelected: (v) =>
                          setState(() => v ? _instr.add(i) : _instr.remove(i)),
                    ))
                .toList(),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _submit,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome),
            label: const Text('Générer (1 crédit)'),
          ),
        ],
      );
}

// ---------------- Mes chansons ----------------
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _player = AudioPlayer();
  String? _playingId;
  late final Stream<List<Map<String, dynamic>>> _stream;
  StreamSubscription? _sub1, _sub2;

  @override
  void initState() {
    super.initState();
    _stream = sb
        .from('song_jobs')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .asBroadcastStream();
    _sub1 = _stream.listen((_) => refreshCredits(), onError: (_) {});
    _sub2 = _player.playerStateStream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub1?.cancel();
    _sub2?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle(Map<String, dynamic> s) async {
    final id = s['id'] as String;
    if (_playingId == id && _player.playing) {
      await _player.pause();
      return;
    }
    try {
      if (_playingId != id) {
        final url = await sb.storage
            .from('songs')
            .createSignedUrl(s['audio_path'] as String, 3600);
        await _player.setUrl(url);
        _playingId = id;
      }
      _player.play();
    } catch (_) {
      if (mounted) snack(context, 'Impossible de lire la chanson.');
    }
  }

  (String, IconData) _status(String st) {
    switch (st) {
      case 'pending':
        return ('En attente...', Icons.hourglass_empty);
      case 'processing':
        return ('Création en cours...', Icons.autorenew);
      case 'failed':
        return ('Échec (crédit remboursé)', Icons.error_outline);
      default:
        return ('Prête', Icons.check_circle);
    }
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Erreur de chargement.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final songs = snap.data!;
          if (songs.isEmpty) {
            return const Center(child: Text('Aucune chanson pour le moment.'));
          }
          return ListView.separated(
            itemCount: songs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final s = songs[i];
              final st = s['status'] as String;
              final (label, icon) = _status(st);
              final done = st == 'done' && s['audio_path'] != null;
              final playing = _playingId == s['id'] && _player.playing;
              return ListTile(
                leading: Icon(icon),
                title: Text((s['title'] ?? 'Sans titre').toString()),
                subtitle: Text(label),
                trailing: done
                    ? IconButton(
                        iconSize: 36,
                        icon: Icon(playing
                            ? Icons.pause_circle
                            : Icons.play_circle),
                        onPressed: () => _toggle(s),
                      )
                    : null,
              );
            },
          );
        },
      );
}
