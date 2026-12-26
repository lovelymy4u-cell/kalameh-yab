import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'core.dart';
import 'words.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Store.init();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          fontFamily: 'Vazirmatn',
          scaffoldBackgroundColor: kBg,
          colorScheme: const ColorScheme.dark(primary: kGold, surface: kSurface),
        ),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Store.seenTutorial
            ? const HomePage()
            : const TutorialPage(firstRun: true),
      );
}

// ---------- small shared widgets ----------

Widget pill(String text, {Color color = kText}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 13, fontWeight: FontWeight.bold)),
    );

Widget demoTile(String l, Color? bg, {double size = 52}) => Container(
      width: size,
      height: size,
      margin: const EdgeInsets.all(3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg ?? Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: bg == null ? Border.all(color: kLine, width: 2) : null,
      ),
      child: Text(l,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    );

class Countdown extends StatefulWidget {
  final String prefix;
  final TextStyle? style;
  const Countdown({super.key, this.prefix = '', this.style});
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? timer;
  Duration left = untilMidnight();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => left = untilMidnight());
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  String two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final t = '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Text('${widget.prefix}${fa(t)}', style: widget.style);
  }
}

// ---------- tile with flip animation ----------

class FlipTile extends StatefulWidget {
  final String letter;
  final S? state;
  final double size;
  final int delayMs;
  const FlipTile({
    super.key,
    required this.letter,
    required this.state,
    required this.size,
    required this.delayMs,
  });
  @override
  State<FlipTile> createState() => _FlipTileState();
}

class _FlipTileState extends State<FlipTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 550));

  @override
  void initState() {
    super.initState();
    if (widget.state != null) c.value = 1;
  }

  @override
  void didUpdateWidget(FlipTile old) {
    super.didUpdateWidget(old);
    if (old.state == null && widget.state != null) {
      Future.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) c.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final t = c.value;
        final back = t >= 0.5 && widget.state != null;
        final angle = t < 0.5 ? t * math.pi : (t - 1) * math.pi;
        final hasLetter = widget.letter.isNotEmpty;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateX(angle),
          child: AnimatedScale(
            scale: (hasLetter && widget.state == null) ? 1.07 : 1.0,
            duration: const Duration(milliseconds: 90),
            child: Container(
              width: widget.size,
              height: widget.size,
              margin: const EdgeInsets.all(3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: back ? colorOf(widget.state) : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: back
                    ? null
                    : Border.all(
                        color: hasLetter ? const Color(0xFF5A5F73) : kLine,
                        width: 2),
              ),
              child: Text(widget.letter,
                  style: TextStyle(
                      fontSize: widget.size * 0.5,
                      fontWeight: FontWeight.bold,
                      color: kText)),
            ),
          ),
        );
      },
    );
  }
}

// ---------- home ----------

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  void _open(Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => page))
        .then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _iconBtn(IconData i, VoidCallback f) =>
      IconButton(icon: Icon(i, color: kMuted), onPressed: f);

  @override
  Widget build(BuildContext context) {
    final today = todayNumber();
    final saved = Store.dailyDay == today ? Store.dailyGuesses : <String>[];
    final done = saved.contains(wordForDay(today)) || saved.length >= kTries;
    final streak = Store.streakNow(today);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(children: [
                _iconBtn(Icons.menu_book_rounded, () => _open(const StoryPage())),
                _iconBtn(Icons.bar_chart_rounded, () => showStats(context)),
                _iconBtn(Icons.help_outline_rounded,
                    () => _open(const TutorialPage())),
                const Spacer(),
                pill('🪙 ${fa(Store.coins)}', color: kGold),
              ]),
              const Spacer(flex: 2),
              const Text(appName,
                  style: TextStyle(
                      fontSize: 48, fontWeight: FontWeight.bold, color: kGold)),
              const SizedBox(height: 6),
              const Text('هر روز یک راز، یک واژه',
                  style: TextStyle(color: kMuted, fontSize: 15)),
              const Spacer(),
              if (streak > 0) pill('🔥 ${fa(streak)} روز پیاپی'),
              const SizedBox(height: 16),
              _dailyCard(done, saved.length),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: kLine),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: () => _open(const GamePage(daily: false)),
                  child: const Text('بازی بی‌نهایت',
                      style: TextStyle(fontSize: 16, color: kText)),
                ),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dailyCard(bool done, int tries) {
    final started = !done && tries > 0;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _open(const GamePage(daily: true)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: done ? kGreen : kGoldSoft, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Text('کلمه‌ی امروز',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const Spacer(),
              if (done)
                const Icon(Icons.check_circle_rounded, color: kGreen)
              else
                const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 18, color: kGold),
            ]),
            const SizedBox(height: 8),
            if (done)
              const Countdown(
                  prefix: 'راز بعدی تا ',
                  style: TextStyle(color: kMuted, fontSize: 14))
            else
              Text(
                  started
                      ? 'ادامه بده — ${fa(tries)} از ${fa(kTries)} حدس'
                      : 'یک صفحه از کتاب گمشده منتظر توست',
                  style: const TextStyle(color: kMuted, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

Widget _stat(String label, String value) => Column(children: [
      Text(value,
          style: const TextStyle(
              fontSize: 22, fontWeight: FontWeight.bold, color: kGold)),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(color: kMuted, fontSize: 12)),
    ]);

Widget _dayDot(bool won, bool isToday) => Container(
      width: 30,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: won ? kGold : kLine,
        border: isToday ? Border.all(color: kText, width: 1.5) : null,
      ),
      child: won
          ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF1A1405))
          : null,
    );

void showStats(BuildContext context) {
  final today = todayNumber();
  final wonDays = Store.wonDays;
  final played = Store.played;
  final pct = played == 0 ? 0 : (Store.wins * 100 / played).round();
  showModalBottomSheet(
    context: context,
    backgroundColor: kSurface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('آمار تو',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _stat('بازی', fa(played)),
            _stat('برد', '${fa(pct)}٪'),
            _stat('پیاپی', fa(Store.streakNow(today))),
            _stat('بهترین', fa(Store.bestStreak)),
          ]),
          const SizedBox(height: 24),
          const Text('۷ روز اخیر', style: TextStyle(color: kMuted)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 6; i >= 0; i--)
              _dayDot(wonDays.contains(today - i), i == 0),
          ]),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

// ---------- tutorial ----------

class TutorialPage extends StatefulWidget {
  final bool firstRun;
  const TutorialPage({super.key, this.firstRun = false});
  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  final PageController pc = PageController();
  int page = 0;

  void _finish() {
    Store.seenTutorial = true;
    if (widget.firstRun) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomePage()));
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _page(Widget demo, String title, String body) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            demo,
            const SizedBox(height: 36),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: kGold)),
            const SizedBox(height: 12),
            Text(body,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 15, height: 1.9, color: kMuted)),
          ],
        ),
      );

  Widget _legend(Widget tile, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          tile,
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _finish,
                child: const Text('رد کردن', style: TextStyle(color: kMuted)),
              ),
            ),
            Expanded(
              child: PageView(
                controller: pc,
                onPageChanged: (i) => setState(() => page = i),
                children: [
                  _page(
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < 5; i++) demoTile('؟', null),
                    ]),
                    'یک کلمه‌ی پنج‌حرفی پنهان است',
                    'با ${fa(kTries)} حدس پیدا کنش. هر حدس باید یک کلمه‌ی معنی‌دار باشد.',
                  ),
                  _page(
                    Column(children: [
                      _legend(demoTile('ا', kGreen), 'حرف درست، در جای درست'),
                      _legend(demoTile('ر', kGold), 'حرف درست، ولی جای دیگری از کلمه'),
                      _legend(demoTile('د', kAbsent), 'این حرف در کلمه نیست'),
                    ]),
                    'رنگ‌ها به تو سرنخ می‌دهند',
                    'از روی رنگ‌ها حدس بعدی‌ات را هوشمندانه‌تر بزن.',
                  ),
                  _page(
                    const Text('📜', style: TextStyle(fontSize: 72)),
                    'هر روز، یک صفحه از یک راز',
                    'با حل کلمه‌ی روزانه، یک صفحه از «$bookTitle» باز می‌شود. هر روز برگرد و داستان را ادامه بده.',
                  ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.all(4),
                  width: page == i ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: page == i ? kGold : kLine,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kGold,
                    foregroundColor: const Color(0xFF1A1405),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: page == 2
                      ? _finish
                      : () => pc.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut),
                  child: Text(page == 2 ? 'شروع' : 'بعدی',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- story ----------

class StoryPage extends StatelessWidget {
  const StoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final open = Store.storyIdx;
    return Scaffold(
      appBar: AppBar(
        title: const Text(bookTitle),
        backgroundColor: kBg,
        elevation: 0,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: story.length,
        itemBuilder: (_, i) {
          final unlocked = i < open;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: unlocked ? kGoldSoft : kLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('صفحه‌ی ${fa(i + 1)}',
                    style: TextStyle(
                        color: unlocked ? kGold : kMuted,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  unlocked
                      ? story[i]
                      : '🔒 با حل کلمه‌ی روزانه باز می‌شود',
                  style: TextStyle(
                      height: 1.9,
                      color: unlocked ? kText : kMuted,
                      fontSize: 14),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------- game ----------

class GamePage extends StatefulWidget {
  final bool daily;
  const GamePage({super.key, required this.daily});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage>
    with SingleTickerProviderStateMixin {
  static const rows = ['ضصثقفغعهخحجچ', 'شسیبلاتنمکگ', 'ظطزرذدپوژآئ'];

  late final int day;
  late final String answer;
  late final AnimationController shake;
  List<String> guesses = [];
  String current = '';
  bool won = false;
  bool busy = false;
  int shownRows = 0;
  String? message;
  String? hintText;
  int gainedCoins = 0;
  int fragIdx = -1;

  bool get over => won || guesses.length >= kTries;

  @override
  void initState() {
    super.initState();
    shake = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 380));
    day = todayNumber();
    if (widget.daily) {
      answer = wordForDay(day);
      if (Store.dailyDay == day) {
        guesses = List<String>.from(Store.dailyGuesses);
        won = guesses.contains(answer);
        shownRows = guesses.length;
        if (over) {
          gainedCoins = Store.dailyReward;
          fragIdx = Store.dailyFrag;
          WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
        }
      }
    } else {
      answer = answers[math.Random().nextInt(answers.length)];
    }
  }

  @override
  void dispose() {
    shake.dispose();
    super.dispose();
  }

  void _toast(String m) {
    setState(() => message = m);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted && message == m) setState(() => message = null);
    });
  }

  void _bad(String m) {
    shake.forward(from: 0);
    HapticFeedback.vibrate();
    _toast(m);
  }

  void _type(String k) {
    if (over || busy || current.length >= kLen) return;
    setState(() => current += k);
  }

  void _back() {
    if (over || busy || current.isEmpty) return;
    setState(() => current = current.substring(0, current.length - 1));
  }

  void _enter() {
    if (over || busy) return;
    if (current.length < kLen) {
      _bad('کلمه کامل نیست');
      return;
    }
    if (!validWords.contains(current)) {
      _bad('این کلمه در فهرست نیست');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      guesses.add(current);
      won = current == answer;
      current = '';
      busy = true;
      hintText = null;
    });
    if (widget.daily) {
      Store.dailyDay = day;
      Store.dailyGuesses = guesses;
    }
    if (over) _applyResult();
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (!mounted) return;
      setState(() {
        busy = false;
        shownRows = guesses.length;
      });
      if (over) {
        HapticFeedback.heavyImpact();
        _showResult();
      }
    });
  }

  void _applyResult() {
    final tries = guesses.length;
    if (widget.daily) {
      Store.played = Store.played + 1;
      if (won) {
        Store.wins = Store.wins + 1;
        Store.streak = (Store.lastWin == day - 1) ? Store.streak + 1 : 1;
        if (Store.streak > Store.bestStreak) Store.bestStreak = Store.streak;
        Store.lastWin = day;
        Store.addWonDay(day);
        final s = Store.streak > 10 ? 10 : Store.streak;
        gainedCoins = 20 + (kTries - tries) * 5 + s * 2;
        if (Store.storyIdx < story.length) {
          fragIdx = Store.storyIdx;
          Store.storyIdx = fragIdx + 1;
        }
      } else {
        Store.streak = 0;
        gainedCoins = 3;
      }
      Store.dailyReward = gainedCoins;
      Store.dailyFrag = fragIdx;
    } else {
      gainedCoins = won ? 5 + (kTries - tries) * 2 : 0;
    }
    Store.coins = Store.coins + gainedCoins;
  }

  void _hint() {
    if (over || busy) return;
    if (Store.coins < hintCost) {
      _toast('سکه‌ات کافی نیست');
      return;
    }
    final known = <int>{};
    for (final g in guesses) {
      final ev = evaluate(g, answer);
      for (var i = 0; i < kLen; i++) {
        if (ev[i] == S.correct) known.add(i);
      }
    }
    final free = <int>[];
    for (var i = 0; i < kLen; i++) {
      if (!known.contains(i)) free.add(i);
    }
    if (free.isEmpty) return;
    free.shuffle();
    final p = free.first;
    Store.coins = Store.coins - hintCost;
    setState(() => hintText = 'حرف ${fa(p + 1)} این است:  ${answer[p]}');
  }

  void _showResult() {
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ResultSheet(
        won: won,
        daily: widget.daily,
        answer: answer,
        guesses: List<String>.from(guesses),
        coins: gainedCoins,
        fragIdx: fragIdx,
        day: day,
        onInfinite: () {
          Navigator.of(context).pop();
          Navigator.of(context).pushReplacement(MaterialPageRoute(
              builder: (_) => const GamePage(daily: false)));
        },
      ),
    );
  }

  Map<String, S> _keyStates() {
    final m = <String, S>{};
    for (var i = 0; i < shownRows && i < guesses.length; i++) {
      final g = guesses[i];
      final ev = evaluate(g, answer);
      for (var j = 0; j < g.length; j++) {
        final old = m[g[j]];
        if (old == null || ev[j].index > old.index) m[g[j]] = ev[j];
      }
    }
    return m;
  }

  Widget _grid(double size) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(kTries, (r) {
        final submitted = r < guesses.length;
        final ev = submitted ? evaluate(guesses[r], answer) : null;
        final row = Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(kLen, (c) {
            var l = '';
            if (submitted) {
              l = guesses[r][c];
            } else if (r == guesses.length && c < current.length) {
              l = current[c];
            }
            return FlipTile(
              key: ValueKey('t$r-$c'),
              letter: l,
              state: ev?[c],
              size: size,
              delayMs: c * 260,
            );
          }),
        );
        return AnimatedBuilder(
          animation: shake,
          child: row,
          builder: (_, child) {
            final active = r == guesses.length;
            final dx = active
                ? math.sin(shake.value * math.pi * 6) * 9 * (1 - shake.value)
                : 0.0;
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
        );
      }),
    );
  }

  Widget _key(Widget child, VoidCallback onTap,
      {Color bg = kKey, int flex = 10}) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: onTap,
            child: SizedBox(height: 52, child: Center(child: child)),
          ),
        ),
      ),
    );
  }

  Widget _letterKey(String ch, Map<String, S> ks) {
    final s = ks[ch];
    final bg = s == null
        ? kKey
        : (s == S.absent ? const Color(0xFF15161C) : colorOf(s));
    return _key(
      Text(ch,
          style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: s == S.absent ? kMuted : kText)),
      () {
        HapticFeedback.selectionClick();
        _type(ch);
      },
      bg: bg,
    );
  }

  Widget _keyboard() {
    final ks = _keyStates();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in rows)
            Row(children: [for (final ch in r.split('')) _letterKey(ch, ks)]),
          Row(children: [
            _key(
              const Text('ثبت',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1405))),
              _enter,
              bg: kGold,
              flex: 25,
            ),
            _key(const Icon(Icons.backspace_outlined, size: 22), _back,
                flex: 25),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 14, 0),
              child: Row(children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      widget.daily ? 'کلمه‌ی امروز' : 'بازی بی‌نهایت',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                pill('🪙 ${fa(Store.coins)}', color: kGold),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _hint,
                  child: pill('💡 ${fa(hintCost)}', color: kGold),
                ),
              ]),
            ),
            SizedBox(
              height: 30,
              child: Center(
                child: Text(
                  message ?? hintText ?? '',
                  style: TextStyle(
                      color: message != null ? kText : kGold, fontSize: 14),
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(builder: (ctx, box) {
                final byW = (box.maxWidth - 32) / kLen - 6;
                final byH = (box.maxHeight - 8) / kTries - 6;
                var size = math.min(math.min(byW, byH), 72.0);
                if (size < 30) size = 30;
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

// ---------- result sheet + share ----------

class ResultSheet extends StatefulWidget {
  final bool won, daily;
  final String answer;
  final List<String> guesses;
  final int coins, fragIdx, day;
  final VoidCallback onInfinite;
  const ResultSheet({
    super.key,
    required this.won,
    required this.daily,
    required this.answer,
    required this.guesses,
    required this.coins,
    required this.fragIdx,
    required this.day,
    required this.onInfinite,
  });
  @override
  State<ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<ResultSheet> {
  final GlobalKey cardKey = GlobalKey();
  bool sharing = false;

  String _caption() {
    final n = widget.guesses.length;
    final head = widget.won
        ? (widget.daily
            ? '«راز امروز را در ${fa(n)} حدس باز کردم 🗝️»'
            : '«یک راز را در ${fa(n)} حدس باز کردم 🗝️»')
        : '«این بار راز تسلیم نشد…»';
    return '$head\nتو هم می‌توانی؟ واژه‌ی پنهان را پیدا کن و صفحه‌های «$bookTitle» را باز کن.\n\nکافه‌بازار: $bazaarUrl\nمایکت: $myketUrl';
  }

  Future<void> _share() async {
    if (sharing) return;
    setState(() => sharing = true);
    try {
      final boundary = cardKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? bytes =
          await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(
          '${Directory.systemTemp.path}/hezarvazhe_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)], text: _caption());
    } catch (_) {
      await Share.share(_caption());
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final showFrag = w.daily && w.won && w.fragIdx >= 0;
    return Container(
      decoration: const BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(w.won ? 'آفرین! راز باز شد' : 'این بار نشد…',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: w.won ? kGold : kText)),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                  decoration: BoxDecoration(
                    color: w.won ? kGreen : kAbsent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(w.answer,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                ),
                if (w.coins > 0) ...[
                  const SizedBox(height: 16),
                  TweenAnimationBuilder<int>(
                    tween: IntTween(begin: 0, end: w.coins),
                    duration: const Duration(milliseconds: 900),
                    builder: (context, v, child) => Text('🪙 +${fa(v)}',
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: kGold)),
                  ),
                ],
                if (showFrag) ...[
                  const SizedBox(height: 16),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    builder: (context, v, child) =>
                        Opacity(opacity: v, child: child),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: kBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kGoldSoft),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('📜 صفحه‌ی ${fa(w.fragIdx + 1)} باز شد',
                              style: const TextStyle(
                                  color: kGold, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(story[w.fragIdx],
                              style: const TextStyle(height: 1.9, fontSize: 14)),
                        ],
                      ),
                    ),
                  ),
                ],
                if (!w.daily && w.won) ...[
                  const SizedBox(height: 12),
                  const Text('برای ادامه‌ی داستان، کلمه‌ی روزانه را حل کن',
                      style: TextStyle(color: kMuted, fontSize: 13)),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: kGold,
                      foregroundColor: const Color(0xFF1A1405),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _share,
                    icon: const Icon(Icons.ios_share_rounded),
                    label: Text(sharing ? 'چند لحظه…' : 'اشتراک‌گذاری نتیجه',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: kLine),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: w.onInfinite,
                    child: Text(w.daily ? 'بازی بی‌نهایت' : 'بازی بعدی',
                        style: const TextStyle(color: kText)),
                  ),
                ),
                if (w.daily) ...[
                  const SizedBox(height: 14),
                  const Countdown(
                    prefix: 'راز بعدی تا ',
                    style: TextStyle(color: kMuted, fontSize: 13),
                  ),
                ],
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('بستن', style: TextStyle(color: kMuted)),
                ),
              ],
            ),
          ),
          Positioned(
            left: -4000,
            top: 0,
            child: RepaintBoundary(
              key: cardKey,
              child: ShareCard(
                won: w.won,
                daily: w.daily,
                guesses: w.guesses,
                answer: w.answer,
                day: w.day,
                fragIdx: w.fragIdx,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ShareCard extends StatelessWidget {
  final bool won, daily;
  final List<String> guesses;
  final String answer;
  final int day, fragIdx;
  const ShareCard({
    super.key,
    required this.won,
    required this.daily,
    required this.guesses,
    required this.answer,
    required this.day,
    required this.fragIdx,
  });

  @override
  Widget build(BuildContext context) {
    final n = guesses.length;
    final streak = Store.streakNow(day);
    final headline = won
        ? (daily
            ? 'راز امروز را در ${fa(n)} حدس باز کردم'
            : 'یک راز را در ${fa(n)} حدس باز کردم')
        : 'این بار راز تسلیم نشد…';
    final teaser = (won && daily && fragIdx >= 0)
        ? 'صفحه‌ی ${fa(fragIdx + 1)} از «$bookTitle» باز شد…\nخط‌هایش را فقط کسی می‌خواند که هر روز برگردد.'
        : 'راز بعدی فردا پنهان می‌شود…\nپیدایش می‌کنی؟';
    return Material(
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          width: 360,
          height: 520,
          padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF10111A), Color(0xFF261B3F)],
            ),
          ),
          child: Column(
            children: [
              const Text(bookTitle,
                  style: TextStyle(color: kGold, fontSize: 13)),
              const SizedBox(height: 4),
              const Text(appName,
                  style: TextStyle(
                      color: kText, fontSize: 38, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              for (var r = 0; r < n; r++)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final s in evaluate(guesses[r], answer))
                      Container(
                        width: 28,
                        height: 28,
                        margin: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: colorOf(s),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 14),
              Text(headline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: kText, fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(teaser,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: kMuted, fontSize: 13, height: 1.7)),
              if (streak > 1) ...[
                const SizedBox(height: 8),
                Text('🔥 ${fa(streak)} روز پیاپی',
                    style: const TextStyle(color: kGold, fontSize: 13)),
              ],
              const Spacer(),
              Container(height: 1, color: kLine),
              const SizedBox(height: 12),
              const Text('تو هم می‌توانی بخوانی‌اش؟',
                  style: TextStyle(
                      color: kGold, fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('کافه‌بازار  •  مایکت  ←  «$appName»',
                  style: TextStyle(color: kMuted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
