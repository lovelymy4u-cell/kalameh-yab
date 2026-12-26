import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'words.dart';

const String appName = 'هزارواژه';
const String bookTitle = 'کتاب گمشده‌ی واژه‌ها';
const String packageId = 'ir.hezarvazhe.hezarvazhe';
const String bazaarUrl = 'https://cafebazaar.ir/app/$packageId';
const String myketUrl = 'https://myket.ir/app/$packageId';

const int kTries = 6;
const int kLen = 5;
const int hintCost = 15;

const kBg = Color(0xFF0E0F14);
const kSurface = Color(0xFF181A22);
const kLine = Color(0xFF2A2D38);
const kText = Color(0xFFECE8DF);
const kMuted = Color(0xFF8C90A3);
const kGold = Color(0xFFE0B04A);
const kGoldSoft = Color(0x99E0B04A);
const kGreen = Color(0xFF3FA66B);
const kAbsent = Color(0xFF2B2E39);
const kKey = Color(0xFF242734);

enum S { absent, present, correct }

Color colorOf(S? s) {
  switch (s) {
    case S.correct:
      return kGreen;
    case S.present:
      return kGold;
    case S.absent:
      return kAbsent;
    default:
      return kKey;
  }
}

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

String fa(Object n) {
  const e = '0123456789';
  const f = '۰۱۲۳۴۵۶۷۸۹';
  var s = n.toString();
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(e[i], f[i]);
  }
  return s;
}

int todayNumber() {
  final n = DateTime.now();
  return DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(2026, 1, 1))
      .inDays;
}

String wordForDay(int day) => answers[(day * 7919) % answers.length];

Duration untilMidnight() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + 1).difference(n);
}

class Store {
  static late SharedPreferences _p;
  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
  }

  static int get coins => _p.getInt('coins') ?? 20;
  static set coins(int v) {
    _p.setInt('coins', v);
  }

  static int get streak => _p.getInt('streak') ?? 0;
  static set streak(int v) {
    _p.setInt('streak', v);
  }

  static int get bestStreak => _p.getInt('bestStreak') ?? 0;
  static set bestStreak(int v) {
    _p.setInt('bestStreak', v);
  }

  static int get lastWin => _p.getInt('lastWin') ?? -10;
  static set lastWin(int v) {
    _p.setInt('lastWin', v);
  }

  static int get played => _p.getInt('played') ?? 0;
  static set played(int v) {
    _p.setInt('played', v);
  }

  static int get wins => _p.getInt('wins') ?? 0;
  static set wins(int v) {
    _p.setInt('wins', v);
  }

  static int get storyIdx => _p.getInt('storyIdx') ?? 0;
  static set storyIdx(int v) {
    _p.setInt('storyIdx', v);
  }

  static int get dailyDay => _p.getInt('dailyDay') ?? -1;
  static set dailyDay(int v) {
    _p.setInt('dailyDay', v);
  }

  static int get dailyReward => _p.getInt('dailyReward') ?? 0;
  static set dailyReward(int v) {
    _p.setInt('dailyReward', v);
  }

  static int get dailyFrag => _p.getInt('dailyFrag') ?? -1;
  static set dailyFrag(int v) {
    _p.setInt('dailyFrag', v);
  }

  static bool get seenTutorial => _p.getBool('seenTutorial') ?? false;
  static set seenTutorial(bool v) {
    _p.setBool('seenTutorial', v);
  }

  static List<String> get dailyGuesses =>
      _p.getStringList('dailyGuesses') ?? <String>[];
  static set dailyGuesses(List<String> v) {
    _p.setStringList('dailyGuesses', v);
  }

  static Set<int> get wonDays =>
      (_p.getStringList('wonDays') ?? <String>[]).map(int.parse).toSet();
  static void addWonDay(int d) {
    final s = wonDays..add(d);
    _p.setStringList('wonDays', s.map((e) => e.toString()).toList());
  }

  static int streakNow(int today) => lastWin >= today - 1 ? streak : 0;
}

const List<String> story = [
  'شبی که کتابخانه‌ی قدیمی تعطیل شد، آخرین نگهبانش فقط یک جمله روی میز جا گذاشت: «واژه‌ها نمی‌میرند، فقط پنهان می‌شوند.»',
  'کنار آن جمله، کلیدی زنگ‌زده بود. هیچ دری در کتابخانه به آن کلید جواب نمی‌داد… جز دری که هنوز کسی ندیده بود.',
  'پشت قفسه‌ی آخر، پله‌هایی پیدا شد که هر شب یک پله پایین‌تر می‌رفت. انگار کتابخانه می‌خواست کسی را به عمق خودش ببرد.',
  'روی دیوار پایین پله‌ها نوشته بود: «هر واژه‌ای که پیدا کنی، یک صفحه از کتاب گمشده را برمی‌گرداند.»',
  'صفحه‌ی اول بوی باران می‌داد. خط‌هایش را هنوز نمی‌شد خواند، اما در حاشیه با دست‌خطی آشنا نوشته شده بود: «ادامه بده.»',
  'کسی پیش از تو همین راه را آمده بود. ردپایش روی گرد و غبار مانده بود و درست جلوی دری نیمه‌باز تمام می‌شد.',
  'پشت در، اتاقی پر از ساعت‌های ایستاده بود. همه روی یک لحظه متوقف بودند: لحظه‌ای که آخرین واژه گم شد.',
  'یکی از ساعت‌ها تیک‌تاک می‌کرد. فقط یکی. و صدایش هر روز کمی بلندتر می‌شد.',
  'روی میز وسط اتاق، نامه‌ای باز مانده بود: «اگر این را می‌خوانی، یعنی هنوز کسی هست که واژه‌ها را دوست دارد.»',
  'نامه امضا نداشت. اما پایینش لکه‌ی جوهری بود، به شکل همان کلیدی که در دست توست.',
  'کلید ناگهان گرم شد. دری که هیچ‌کس ندیده بود، آرام در دل دیوار پیدا شد.',
  'آن‌طرف در، زمزمه‌ی هزار نفر می‌آمد… همه یک کلمه را تکرار می‌کردند، اما آن‌قدر آهسته که نمی‌شد شنید.',
  'حالا می‌دانی چرا کتابخانه تو را انتخاب کرد: تو تنها کسی بودی که هر روز برگشتی.',
  'ادامه‌ی داستان هنوز نوشته نشده… و قلم در دست توست. (فصل بعدی به‌زودی)',
];
