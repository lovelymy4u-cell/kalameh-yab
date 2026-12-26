import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'words.dart';

void main() => runApp(const KalamehApp());

class KalamehApp extends StatelessWidget {
  const KalamehApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'کلمه‌یاب',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFF121213),
        ),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const GamePage(),
      );
}

enum S { absent, present, correct }

List<S> evaluate(String guess, String answer) {
  final g = guess.split('');
  final a = answer.split('');
  final res = List<S>.filled(g.length, S.absent);
  final used = List<bool>.filled(a.length, false);
  for (var i = 0; i < g.length; i++) {
    if (g[i] == a[i]) {
      res[i] = S.correct;
      used[i] = true;
    }
  }
  for (var i = 0; i < g.length; i++) {
    if (res[i] == S.correct) continue;
    for (var j = 0; j < a.length; j++) {
      if (!used[j] && g[i] == a[j]) {
        res[i] = S.present;
        used[j] = true;
        break;
      }
    }
  }
  return res;
}

int todayNumber() {
  final n = DateTime.now();
  return DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(2026, 1, 1))
      .inDays;
}

String wordForDay(int day) => answers[(day * 7919) % answers.length];

Color colorOf(S? s) {
  switch (s) {
    case S.correct:
      return const Color(0xFF538D4E);
    case S.present:
      return const Color(0xFFB59F3B);
    case S.absent:
      return const Color(0xFF3A3A3C);
    default:
      return const Color(0xFF818384);
  }
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  static const maxTries = 6;
  static const len = 5;
  static const rows = [
    'ضصثقفغعهخحجچ',
    'شسیبلاتنمکگ',
    'ظطزرذدپوژآئ',
  ];

  late final int day = todayNumber();
  late final String answer = wordForDay(day);
  List<String> guesses = [];
  String current = '';
  bool won = false;
  int played = 0, wins = 0, streak = 0, lastWin = -10;
  String? message;
  SharedPreferences? prefs;

  bool get over => won || guesses.length >= maxTries;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    prefs = p;
    setState(() {
      played = p.getInt('played') ?? 0;
      wins = p.getInt('wins') ?? 0;
      streak = p.getInt('streak') ?? 0;
      lastWin = p.getInt('lastWin') ?? -10;
      if (p.getInt('day') == day) {
        guesses = p.getStringList('guesses') ?? [];
        won = guesses.contains(answer);
      }
    });
  }

  Future<void> _save() async {
    final p = prefs;
    if (p == null) return;
    await p.setInt('day', day);
    await p.setStringList('guesses', guesses);
    await p.setInt('played', played);
    await p.setInt('wins', wins);
    await p.setInt('streak', streak);
    await p.setInt('lastWin', lastWin);
  }

  void _toast(String m) {
    setState(() => message = m);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && message == m) setState(() => message = null);
    });
  }

  void _type(String k) {
    if (over || current.length >= len) return;
    setState(() => current += k);
  }

  void _back() {
    if (over || current.isEmpty) return;
    setState(() => current = current.substring(0, current.length - 1));
  }

  void _enter() {
    if (over) return;
    if (current.length < len) {
      _toast('کلمه کامل نیست');
      return;
    }
    if (!validWords.contains(current)) {
      _toast('این کلمه در فهرست نیست');
      return;
    }
    setState(() {
      guesses.add(current);
      won = current == answer;
      current = '';
      if (over) {
        played++;
        if (won) {
          wins++;
          streak = (lastWin == day - 1) ? streak + 1 : 1;
          lastWin = day;
        } else {
          streak = 0;
        }
      }
    });
    _save();
    if (over) Future.delayed(const Duration(milliseconds: 400), _showStats);
  }

  Map<String, S> _keyStates() {
    final m = <String, S>{};
    for (final g in guesses) {
      final ev = evaluate(g, answer);
      for (var i = 0; i < g.length; i++) {
        final old = m[g[i]];
        if (old == null || ev[i].index > old.index) m[g[i]] = ev[i];
      }
    }
    return m;
  }

  String _shareText() {
    final b = StringBuffer(
        'کلمه‌یاب ${day + 1} ${won ? guesses.length : 'X'}/$maxTries\n');
    for (final g in guesses) {
      for (final s in evaluate(g, answer)) {
        b.write(s == S.correct ? '🟩' : s == S.present ? '🟨' : '⬛');
      }
      b.write('\n');
    }
    return b.toString();
  }

  void _showStats() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('آمار'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('بازی: $played   برد: $wins   رکورد پیاپی: $streak'),
            if (over) ...[
              const SizedBox(height: 12),
              Text(won ? 'آفرین!' : 'کلمه امروز: $answer'),
            ],
          ],
        ),
        actions: [
          if (over)
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _shareText()));
                Navigator.pop(ctx);
                _toast('نتیجه کپی شد، حالا بفرست!');
              },
              child: const Text('کپی نتیجه'),
            ),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
        ],
      ),
    );
  }

  Widget _tile(String letter, S? s, double size) => Container(
        width: size,
        height: size,
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: s == null ? Colors.transparent : colorOf(s),
          border: s == null
              ? Border.all(
                  color: letter.isEmpty
                      ? const Color(0xFF3A3A3C)
                      : const Color(0xFF565758),
                  width: 2)
              : null,
        ),
        child: Text(letter,
            style: TextStyle(
                fontSize: size * 0.55, fontWeight: FontWeight.bold)),
      );

  Widget _grid(double size) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(maxTries, (r) {
        final submitted = r < guesses.length;
        final ev = submitted ? evaluate(guesses[r], answer) : null;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(len, (c) {
            String l = '';
            if (submitted) {
              l = guesses[r][c];
            } else if (r == guesses.length && c < current.length) {
              l = current[c];
            }
            return _tile(l, ev?[c], size);
          }),
        );
      }),
    );
  }

  Widget _key(String label, VoidCallback onTap,
      {S? state, double flex = 1, Widget? child}) {
    return Expanded(
      flex: (flex * 10).round(),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: SizedBox(
          height: 50,
          child: Material(
            color: state == null ? const Color(0xFF818384) : colorOf(state),
            borderRadius: BorderRadius.circular(4),
            child: InkWell(
              onTap: onTap,
              child: Center(
                  child: child ??
                      Text(label,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold))),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keyboard() {
    final ks = _keyStates();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Column(
        children: [
          for (final r in rows)
            Row(children: [
              for (final ch in r.split(''))
                _key(ch, () => _type(ch), state: ks[ch]),
            ]),
          Row(children: [
            _key('ثبت', _enter, flex: 2),
            _key('', _back, flex: 2, child: const Icon(Icons.backspace_outlined)),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('کلمه‌یاب',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
              onPressed: _showStats, icon: const Icon(Icons.bar_chart_rounded)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 28,
              child: Center(child: Text(message ?? '')),
            ),
            Expanded(
              child: LayoutBuilder(builder: (ctx, box) {
                final byW = (box.maxWidth - 40) / len - 6;
                final byH = (box.maxHeight - 8) / maxTries - 6;
                final size = (byW < byH ? byW : byH).clamp(30.0, 62.0);
                return Center(child: _grid(size));
              }),
            ),
            _keyboard(),
          ],
        ),
      ),
    );
  }
}
