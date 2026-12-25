// Lõi của app: dữ liệu buổi chơi + thuật toán chia trận.
// File này không phụ thuộc Flutter nên test được bằng `flutter test`.
// Định dạng JSON giữ đúng như bản web để hai bản dùng chung phòng Supabase.

import 'dart:math';

int nowMs() => DateTime.now().millisecondsSinceEpoch;

int? _i(Object? v) => v == null ? null : (v as num).toInt();
int _i0(Object? v) => v == null ? 0 : (v as num).toInt();
bool _b(Object? v, [bool d = false]) => v is bool ? v : d;
String _s(Object? v, [String d = '']) => v is String ? v : d;

/// Khóa cặp không phân biệt thứ tự: "a|b" với a < b.
String pk(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

final Random _rnd = Random.secure();
String uid([int n = 7]) {
  const a = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(n, (_) => a[_rnd.nextInt(a.length)]).join();
}

String pad2(int n) => n.toString().padLeft(2, '0');

// ---------------------------------------------------------------- Môn thể thao

class Sport {
  final String name;
  final int k; // số người mỗi đội
  final String unit; // "Sân" hoặc "Bàn"
  final int target; // điểm chạm, 0 = không có
  final bool draw; // cho phép hòa
  final int court, surround, ball; // màu ARGB
  final String style; // net | table | field
  const Sport(this.name, this.k, this.unit, this.target, this.draw, this.court,
      this.surround, this.ball, this.style);
}

const Map<String, Sport> sports = {
  'pickleball': Sport('Pickleball', 2, 'Sân', 11, false, 0xFF1D5C99, 0xFF2B7A5E, 0xFFF3D23B, 'net'),
  'badminton': Sport('Cầu lông', 2, 'Sân', 21, false, 0xFF2F7D55, 0xFF1C4A39, 0xFFF4F1E6, 'net'),
  'tennis': Sport('Tennis', 2, 'Sân', 6, false, 0xFF2A5FA3, 0xFF3F7F4F, 0xFFD9EC3A, 'net'),
  'pingpong': Sport('Bóng bàn', 1, 'Bàn', 11, false, 0xFF1F4F8F, 0xFF3A2A24, 0xFFF39A2B, 'table'),
  'volleyball': Sport('Bóng chuyền', 6, 'Sân', 25, false, 0xFFC9742A, 0xFF2A6FB0, 0xFFF6D24A, 'net'),
  'futsal': Sport('Bóng đá mini', 5, 'Sân', 0, true, 0xFF2E8B4E, 0xFF216A3A, 0xFFFFFFFF, 'field'),
  'khac': Sport('Môn khác', 2, 'Sân', 0, false, 0xFF4A4F8C, 0xFF2F3360, 0xFFF3D23B, 'net'),
};

// ---------------------------------------------------------------- Dữ liệu

class Player {
  String id, name, g, st; // g: M|F ; st: wait|in|rest|out
  int? arr, since, lastEnd;
  int acc, credit, played, w, l, d, pf, pa;
  int streak; // số trận liên tiếp đã đánh
  int sat; // số trận liên tiếp phải ngồi chờ
  int cap; // số trận tối đa riêng của người này, 0 = theo mức chung
  String? mid; // id thành viên phòng nếu người chơi được thêm từ danh sách người trong phòng
  Player({
    required this.id,
    required this.name,
    required this.g,
    this.st = 'wait',
    this.arr,
    this.since,
    this.lastEnd,
    this.acc = 0,
    this.credit = 0,
    this.played = 0,
    this.w = 0,
    this.l = 0,
    this.d = 0,
    this.pf = 0,
    this.pa = 0,
    this.streak = 0,
    this.sat = 0,
    this.cap = 0,
    this.mid,
  });

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: _s(j['id']),
        name: _s(j['name']),
        g: _s(j['g'], 'M'),
        st: _s(j['st'], 'wait'),
        arr: _i(j['arr']),
        since: _i(j['since']),
        lastEnd: _i(j['lastEnd']),
        acc: _i0(j['acc']),
        credit: _i0(j['credit']),
        played: _i0(j['played']),
        w: _i0(j['w']),
        l: _i0(j['l']),
        d: _i0(j['d']),
        pf: _i0(j['pf']),
        pa: _i0(j['pa']),
        streak: _i0(j['streak']),
        sat: _i0(j['sat']),
        cap: _i0(j['cap']),
        mid: j['mid'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'g': g, 'st': st, 'arr': arr, 'acc': acc,
        'since': since, 'credit': credit, 'played': played, 'w': w, 'l': l,
        'd': d, 'pf': pf, 'pa': pa, 'lastEnd': lastEnd, 'streak': streak, 'sat': sat, 'cap': cap,
        if (mid != null) 'mid': mid,
      };
}

class Rule {
  String id, a, b, type; // type: team (không cùng đội) | opp (không đối đầu)
  bool hard;
  Rule({required this.id, required this.a, required this.b, required this.type, required this.hard});
  factory Rule.fromJson(Map<String, dynamic> j) =>
      Rule(id: _s(j['id']), a: _s(j['a']), b: _s(j['b']), type: _s(j['type'], 'team'), hard: _b(j['hard'], true));
  Map<String, dynamic> toJson() => {'id': id, 'a': a, 'b': b, 'type': type, 'hard': hard};
}

List<List<String>>? _teams(Object? v) =>
    v is List ? v.map((t) => (t as List).map((e) => e as String).toList()).toList() : null;

class CourtState {
  String st; // idle | prop | play
  List<List<String>>? t; // [[id đội Xanh], [id đội Đỏ]]
  List<String> skip;
  int? startAt;
  int no;
  String msg;
  String? key;
  bool relax;
  bool manual; // người điều hành tự chọn: giữ nguyên khi app lập lại đề xuất
  Map<String, List<int>>? snap; // streak/sat trước khi bắt đầu, để hủy trận
  CourtState({this.st = 'idle', this.t, List<String>? skip, this.startAt, this.no = 0, this.msg = '', this.key, this.relax = false, this.manual = false, this.snap})
      : skip = skip ?? [];

  factory CourtState.fromJson(Map<String, dynamic> j) => CourtState(
        st: _s(j['st'], 'idle'),
        t: _teams(j['t']),
        skip: (j['skip'] as List?)?.map((e) => e as String).toList(),
        startAt: _i(j['startAt']),
        no: _i0(j['no']),
        msg: _s(j['msg']),
        key: j['key'] as String?,
        relax: _b(j['relax']),
        manual: _b(j['manual']),
        snap: (j['snap'] as Map?)?.map((k, v) => MapEntry(k as String, (v as List).map((e) => (e as num).toInt()).toList())),
      );

  Map<String, dynamic> toJson() => {
        'st': st, 't': t, 'skip': skip, 'startAt': startAt, 'no': no, 'msg': msg,
        'key': key, 'relax': relax, 'manual': manual, 'snap': snap,
      };
}

class HistoryEntry {
  int no, court, end;
  List<List<String>> t, n; // id và tên hai đội
  List<int> s; // điểm [Xanh, Đỏ]
  Map<String, int?> prev; // lastEnd trước trận, để hoàn tác
  HistoryEntry({required this.no, required this.court, required this.end, required this.t, required this.n, required this.s, required this.prev});

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        no: _i0(j['no']),
        court: _i0(j['court']),
        end: _i0(j['end']),
        t: _teams(j['t']) ?? [[], []],
        n: _teams(j['n']) ?? [[], []],
        s: (j['s'] as List).map((e) => (e as num).toInt()).toList(),
        prev: (j['prev'] as Map? ?? {}).map((k, v) => MapEntry(k as String, _i(v))),
      );
  Map<String, dynamic> toJson() => {'no': no, 'court': court, 't': t, 'n': n, 's': s, 'end': end, 'prev': prev};
}

class SessionState {
  int? startAt;
  int courts, grace, no, k, target, maxRest, maxStreak, maxMatches;
  Map<String, bool> fmt;
  List<Player> players;
  List<Rule> rules;
  List<CourtState> court;
  List<HistoryEntry> hist;
  Map<String, int> pc, oc; // số lần chung đội / đối đầu theo cặp
  bool sample, draw;
  bool autoAdd; // ai vào phòng thì tự thêm vào danh sách chơi
  List<String> seen; // thành viên phòng đã được tự thêm (xóa khỏi buổi thì không thêm lại)
  String sport, unit, sname;
  String? by;
  String? pushId; // đánh dấu bản lưu của máy nào, để bỏ qua tin realtime của chính mình

  SessionState({
    this.startAt,
    this.courts = 1,
    this.grace = 15,
    this.no = 0,
    this.k = 2,
    this.target = 11,
    this.maxRest = -1,
    this.maxStreak = 2,
    this.maxMatches = 0,
    Map<String, bool>? fmt,
    List<Player>? players,
    List<Rule>? rules,
    List<CourtState>? court,
    List<HistoryEntry>? hist,
    Map<String, int>? pc,
    Map<String, int>? oc,
    this.sample = false,
    this.draw = false,
    this.autoAdd = true,
    List<String>? seen,
    this.sport = 'pickleball',
    this.unit = 'Sân',
    this.sname = 'Pickleball',
    this.by,
    this.pushId,
  })  : fmt = fmt ?? {'MM': true, 'FF': true, 'MX': true, 'L3M': true, 'L3F': true, 'BAL': true},
        players = players ?? [],
        rules = rules ?? [],
        court = court ?? [],
        hist = hist ?? [],
        pc = pc ?? {},
        oc = oc ?? {},
        seen = seen ?? [];

  Sport get sportInfo => sports[sport] ?? sports['pickleball']!;
  String get sportName => sname.isNotEmpty ? sname : sportInfo.name;

  void applySport(String key) {
    final x = sports[key] ?? sports['pickleball']!;
    sport = sports.containsKey(key) ? key : 'pickleball';
    k = x.k;
    unit = x.unit;
    target = x.target;
    draw = x.draw;
    if (key != 'khac') sname = x.name;
  }

  /// Dữ liệu mẫu giống bản web.
  factory SessionState.sample(int now) {
    final s = SessionState(sample: true);
    const list = [['Béo', 'M'], ['Vương', 'M'], ['Lucky', 'M'], ['Bốp', 'M'], ['Bích', 'F'], ['Linh', 'F'], ['Vy', 'F'], ['Hiền', 'F']];
    for (var i = 0; i < list.length; i++) {
      final p = Player(id: uid(), name: list[i][0], g: list[i][1]);
      if (i < 6) {
        p.st = 'in';
        p.arr = now - (20 - i) * 60000;
        p.since = p.arr;
      }
      s.players.add(p);
    }
    s.rules.add(Rule(id: uid(), a: 'Vương', b: 'Linh', type: 'team', hard: true));
    s.rules.add(Rule(id: uid(), a: 'Béo', b: 'Bốp', type: 'team', hard: true));
    return s;
  }

  factory SessionState.fromJson(Map<String, dynamic> j) {
    // LECH (cũ, chung) → hai công tắc riêng L3M (3 nam 1 nữ) và L3F (3 nữ 1 nam)
    final lech = _b((j['fmt'] as Map?)?['LECH'], true);
    final fmt = <String, bool>{'MM': true, 'FF': true, 'MX': true, 'L3M': lech, 'L3F': lech, 'BAL': true};
    (j['fmt'] as Map? ?? {}).forEach((k, v) => fmt[k as String] = _b(v, true));
    Map<String, int> counts(Object? v) => (v as Map? ?? {}).map((k, x) => MapEntry(k as String, _i0(x)));
    final s = SessionState(
      startAt: _i(j['startAt']),
      courts: j['courts'] == null ? 1 : _i0(j['courts']),
      grace: j['grace'] == null ? 15 : _i0(j['grace']),
      no: _i0(j['no']),
      // Bản cũ mặc định nghỉ tối đa 3 (đếm kiểu cũ): chuyển sang Tự động
      maxRest: j['maxRest'] == null || (j['restV2'] != true && _i0(j['maxRest']) == 3) ? -1 : _i0(j['maxRest']),
      maxStreak: j['maxStreak'] == null ? 2 : _i0(j['maxStreak']),
      maxMatches: _i0(j['maxMatches']),
      fmt: fmt,
      players: (j['players'] as List? ?? []).map((e) => Player.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      rules: (j['rules'] as List? ?? []).map((e) => Rule.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      court: (j['court'] as List? ?? []).map((e) => CourtState.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      hist: (j['hist'] as List? ?? []).map((e) => HistoryEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      pc: counts(j['pc']),
      oc: counts(j['oc']),
      sample: _b(j['sample']),
      autoAdd: _b(j['autoAdd'], true),
      seen: (j['seen'] as List? ?? []).map((e) => e.toString()).toList(),
      by: j['by'] as String?,
      pushId: j['pushId'] as String?,
    );
    if (j['sport'] == null) {
      s.applySport('pickleball');
    } else {
      s.sport = _s(j['sport'], 'pickleball');
      s.k = j['k'] == null ? s.sportInfo.k : _i0(j['k']);
      s.unit = _s(j['unit'], s.sportInfo.unit);
      s.target = _i0(j['target']);
      s.draw = _b(j['draw']);
      s.sname = _s(j['sname'], s.sportInfo.name);
    }
    return s;
  }

  Map<String, dynamic> toJson() => {
        'startAt': startAt, 'courts': courts, 'grace': grace,
        'fmt': fmt, 'players': players.map((p) => p.toJson()).toList(),
        'rules': rules.map((r) => r.toJson()).toList(),
        'court': court.map((c) => c.toJson()).toList(),
        'hist': hist.map((h) => h.toJson()).toList(),
        'pc': pc, 'oc': oc, 'no': no, 'sample': sample,
        'sport': sport, 'k': k, 'unit': unit, 'target': target, 'draw': draw, 'sname': sname,
        'maxRest': maxRest, 'restV2': true, 'maxStreak': maxStreak, 'maxMatches': maxMatches, 'by': by, 'pushId': pushId,
        'autoAdd': autoAdd, 'seen': seen,
      };
}

class Metric {
  final double time; // thời gian có mặt (ms)
  double exp = 0; // số trận mục tiêu
  double def = 0; // thiếu bao nhiêu trận so với mục tiêu
  double wait = 0; // phút đang chờ
  Metric(this.time);
}

class _Best {
  final double s;
  final String key;
  final List<List<String>> t;
  _Best(this.s, this.key, this.t);
}

// ---------------------------------------------------------------- Thuật toán

class Engine {
  SessionState s;
  final int Function() now;
  Engine(this.s, {int Function()? clock}) : now = clock ?? nowMs;

  Player? player(String id) {
    for (final p in s.players) {
      if (p.id == id) return p;
    }
    return null;
  }

  void ensureCourts() {
    while (s.court.length < s.courts) {
      s.court.add(CourtState());
    }
  }

  double _presence(Player p, int t) =>
      (p.acc + (p.st == 'in' && p.since != null ? t - p.since! : 0) + p.credit).toDouble();

  Map<String, Metric> metrics() {
    final t = now();
    final m = <String, Metric>{};
    double sT = 0, sP = 0;
    for (final p in s.players) {
      final x = _presence(p, t);
      m[p.id] = Metric(x);
      if (x > 0) {
        sT += x;
        sP += p.played;
      }
    }
    final rate = sT > 0 ? sP / sT : 0.0;
    for (final p in s.players) {
      final mm = m[p.id]!;
      mm.exp = rate * mm.time;
      mm.def = s.startAt != null ? mm.exp - p.played : 0.0;
      final from = max(p.lastEnd ?? 0, p.since ?? t);
      mm.wait = p.st == 'in' ? (t - from) / 60000 : 0.0;
    }
    return m;
  }

  // Nghỉ tối đa: đếm số trận đã bắt đầu kể từ lần cuối người đó vào sân (tính cả trận ở sân khác).
  // Tự động (-1): n người có thể xếp, mỗi trận g = 2k người -> trung bình chờ n/g − 1 trận.
  // Mức thấp nhất làm được là ⌈n/g⌉ − 1 nhưng khi đó cùng một nhóm phải gặp nhau liên tục;
  // Tự động chọn ⌈n/g⌉: chờ ít nhất mà vẫn đổi được đồng đội, đối thủ.
  int get eligibleCount => s.players.where((p) => p.st == 'in' && !capped(p)).length;
  int get restMin => max(0, (eligibleCount / (2 * s.k)).ceil() - 1);
  int get restAuto => max(1, (eligibleCount / (2 * s.k)).ceil());
  int get restLimit => s.maxRest < 0 ? restAuto : s.maxRest;
  bool mustPlay(Player p) {
    final r = restLimit;
    return r > 0 && p.sat >= r;
  }
  bool tired(Player p) => s.maxStreak > 0 && p.streak >= s.maxStreak;

  /// Số trận tối đa của một người: mức riêng nếu có, không thì mức chung; 0 = không giới hạn.
  int capOf(Player p) => p.cap > 0 ? p.cap : s.maxMatches;
  bool capped(Player p) => capOf(p) > 0 && p.played >= capOf(p);

  double prio(Map<String, Metric> m, Player p) {
    final x = m[p.id]!;
    return x.def * 100 + min(x.wait, 45.0) * 3 + (mustPlay(p) ? 5000 : 0);
  }

  /// id người đang ở sân/bàn khác (đề xuất hoặc đang đánh) -> chỉ số sân.
  Map<String, int> busy(int except) {
    final b = <String, int>{};
    for (var i = 0; i < s.court.length; i++) {
      final c = s.court[i];
      if (i != except && c.t != null && c.st != 'idle') {
        for (final tm in c.t!) {
          for (final id in tm) {
            b[id] = i;
          }
        }
      }
    }
    return b;
  }

  int onCourt(String id) {
    for (var i = 0; i < s.court.length; i++) {
      final c = s.court[i];
      if (c.st == 'play' && c.t != null && c.t!.any((tm) => tm.contains(id))) return i;
    }
    return -1;
  }

  int nF(List<Player> tm) => tm.where((p) => p.g == 'F').length;

  String mtype(List<Player> a, List<Player> b) {
    final x = nF(a), y = nF(b);
    if (s.k == 1) return x != y ? 'MX' : (x > 0 ? 'FF' : 'MM');
    if (x == y) return x == 0 ? 'MM' : (x == 2 ? 'FF' : 'MX');
    return x + y == 1 ? 'L3M' : (x + y == 3 ? 'L3F' : 'L22');
  }

  /// Trừ điểm trận 3–1 (dù đang bật) để chỉ dùng khi phương án cân kém hơn hẳn.
  static const double lopsided = 150;

  /// Điểm của một phương án; null = vi phạm điều kiện bắt buộc.
  double? score(List<Player> a, List<Player> b, Map<String, Metric> m, bool strict) {
    double sc = 0;
    final k = a.length;
    for (final p in a) {
      sc += prio(m, p);
    }
    for (final p in b) {
      sc += prio(m, p);
    }
    bool inA(String n) => a.any((p) => p.name == n);
    bool inB(String n) => b.any((p) => p.name == n);
    for (final r in s.rules) {
      final same = (inA(r.a) && inA(r.b)) || (inB(r.a) && inB(r.b));
      final vs = (inA(r.a) && inB(r.b)) || (inB(r.a) && inA(r.b));
      if (r.type == 'team' ? same : vs) {
        if (r.hard) return null;
        sc -= 250;
      }
    }
    for (final p in [...a, ...b]) {
      if (tired(p)) sc -= 800.0 * (p.streak - s.maxStreak + 1);
    }
    if (k <= 2) {
      final y = mtype(a, b);
      // L22 (2 nam gặp 2 nữ) không có công tắc: chỉ dùng khi hết phương án, vì luôn chia được thành đôi hỗn hợp.
      if (!(s.fmt[y] ?? y != 'L22')) {
        if (strict) return null;
        sc -= 300;
      } else if (y == 'L3M' || y == 'L3F') {
        sc -= lopsided;
      }
    } else if (s.fmt['BAL'] ?? true) {
      final d = (nF(a) - nF(b)).abs();
      if (d > 1) {
        if (strict) return null;
        sc -= 150.0 * d;
      } else {
        sc -= 40.0 * d;
      }
    }
    for (final tm in [a, b]) {
      for (var i = 0; i < k; i++) {
        for (var j = i + 1; j < k; j++) {
          final c = s.pc[pk(tm[i].id, tm[j].id)] ?? 0;
          sc -= 40.0 * c * (c + 1) / 2 / (k - 1);
        }
      }
    }
    for (final x in a) {
      for (final y in b) {
        sc -= 12.0 * (s.oc[pk(x.id, y.id)] ?? 0) / k;
      }
    }
    return sc;
  }

  String tkey(List<Player> a, List<Player> b) {
    String j(List<Player> t) => (t.map((p) => p.id).toList()..sort()).join('+');
    return ([j(a), j(b)]..sort()).join('/');
  }

  /// Duyệt mọi tổ hợp r phần tử trong 0..n-1.
  void combos(int n, int r, void Function(List<int>) fn, [int start = 0, List<int>? acc]) {
    final cur = acc ?? <int>[];
    if (cur.length == r) {
      fn(List<int>.from(cur));
      return;
    }
    for (var i = start; i <= n - (r - cur.length); i++) {
      cur.add(i);
      combos(n, r, fn, i + 1, cur);
      cur.removeLast();
    }
  }

  /// Chia 2k người thành hai đội tốt nhất.
  _Best? bestSplit(List<Player> q, Map<String, Metric> m, bool strict, List<String> skip) {
    final k = q.length ~/ 2;
    _Best? best;
    combos(q.length - 1, k - 1, (idx) {
      final inA = <int>{0, ...idx.map((i) => i + 1)};
      final a = <Player>[], b = <Player>[];
      for (var i = 0; i < q.length; i++) {
        (inA.contains(i) ? a : b).add(q[i]);
      }
      final key = tkey(a, b);
      if (skip.contains(key)) return;
      final sc = score(a, b, m, strict);
      if (sc != null && (best == null || sc > best!.s)) {
        best = _Best(sc, key, [a.map((p) => p.id).toList(), b.map((p) => p.id).toList()]);
      }
    });
    return best;
  }

  _Best? search(List<Player> pool, Map<String, Metric> m, bool strict, List<String> skip, int lim) {
    final n2 = 2 * s.k;
    _Best? best;
    if (s.k <= 2) {
      // Đội nhỏ: duyệt hết mọi nhóm trong lim người ưu tiên nhất.
      final sub = pool.take(lim).toList();
      combos(sub.length, n2, (idx) {
        final r = bestSplit(idx.map((i) => sub[i]).toList(), m, strict, skip);
        if (r != null && (best == null || r.s > best!.s)) best = r;
      });
      return best;
    }
    // Đội đông: chọn người ưu tiên nhất rồi leo đồi bằng cách đổi với hàng chờ.
    var sel = pool.take(n2).toList();
    final bench = pool.skip(n2).take(10).toList();
    best = bestSplit(sel, m, strict, skip);
    for (var round = 0; round < 4; round++) {
      var moved = false;
      for (var i = 0; i < sel.length; i++) {
        for (var j = 0; j < bench.length; j++) {
          final trial = List<Player>.from(sel);
          trial[i] = bench[j];
          final r = bestSplit(trial, m, strict, skip);
          if (r != null && (best == null || r.s > best!.s + .01)) {
            best = r;
            final out = sel[i];
            sel = trial;
            bench[j] = out;
            moved = true;
          }
        }
      }
      if (!moved) break;
    }
    return best;
  }

  void propose(int ci) {
    final c = s.court[ci];
    c.t = null;
    c.st = 'idle';
    c.msg = '';
    c.relax = false;
    c.manual = false;
    final m = metrics();
    final b = busy(ci);
    final need = 2 * s.k;
    final pool = s.players.where((p) => p.st == 'in' && !b.containsKey(p.id) && !capped(p)).toList()
      ..sort((x, y) => prio(m, y).compareTo(prio(m, x)));
    if (pool.length < need) {
      final full = s.players.where((p) => p.st == 'in' && !b.containsKey(p.id) && capped(p)).length;
      c.msg = pool.isEmpty && full > 0
          ? 'Mọi người rảnh đã đủ số trận tối đa'
          : pool.isNotEmpty
              ? 'Cần thêm ${need - pool.length} người rảnh để lập trận ${s.k} đấu ${s.k}'
              : 'Chưa có người rảnh';
      return;
    }
    final lims = s.k == 1 ? [30] : [12, 20];
    for (var pass = 0; pass < 2; pass++) {
      for (final strict in [true, false]) {
        // Lượt chặt: loại người đã đánh liền đủ số trận tối đa.
        final p2 = strict ? pool.where((p) => !tired(p)).toList() : pool;
        if (p2.length < need) continue;
        for (final lim in lims) {
          final best = search(p2, m, strict, c.skip, lim);
          if (best != null) {
            c.t = best.t;
            c.key = best.key;
            c.st = 'prop';
            c.relax = !strict;
            return;
          }
          if (s.k > 2 || p2.length <= lim) break;
        }
      }
      if (c.skip.isEmpty) break;
      c.skip = [];
    }
    c.msg = 'Không có cách ghép nào thỏa điều kiện bắt buộc — xem tab Điều kiện';
  }

  /// Lập lại đề xuất cho sân có người vừa đổi trạng thái, và cho các sân trống.
  void refresh(List<String> ids) {
    for (var i = 0; i < s.court.length; i++) {
      final c = s.court[i];
      if (c.st == 'prop' && c.t != null && c.t!.any((tm) => tm.any(ids.contains))) propose(i);
    }
    for (var i = 0; i < s.court.length; i++) {
      if (s.court[i].st == 'idle') propose(i);
    }
  }

  void reproposeAll() {
    for (final c in s.court) {
      if (c.st == 'prop' && !(c.manual && c.t!.every((tm) => tm.length == s.k))) {
        c.st = 'idle';
        c.t = null;
      }
    }
    refresh([]);
  }

  /// Tự chọn: đổi [outId] ở sân [ci] lấy [inId] — người đang chờ, đối thủ trong cùng trận,
  /// hoặc người ở đề xuất của sân khác (hai người đổi chỗ).
  String? replaceIfCurrent(int ci, String? key, String outId, String inId) {
    const changed = 'Trận này vừa đổi ở máy khác — chạm lại vào tên để đổi người';
    if (ci >= s.court.length) return changed;
    final c = s.court[ci];
    if (c.st != 'prop' || c.key != key || outId == inId || !c.t!.any((tm) => tm.contains(outId))) return changed;
    final q = player(inId);
    if (q == null || q.st != 'in' || onCourt(inId) >= 0) return changed;
    final j = s.court.indexWhere((d) => !identical(d, c) && d.st == 'prop' && d.t != null && d.t!.any((tm) => tm.contains(inId)));
    _put(c, {outId: inId, inId: outId});
    if (j >= 0) _put(s.court[j], {inId: outId});
    refresh([]);
    return null;
  }

  void _put(CourtState d, Map<String, String> change) {
    d.t = [for (final tm in d.t!) [for (final id in tm) change[id] ?? id]];
    final sides = [for (final tm in d.t!) ([...tm]..sort()).join('+')]..sort();
    d.key = sides.join('/');
    d.manual = true;
    d.relax = false;
  }

  /// Điều cần lưu ý ở trận tự chọn: app không chặn, chỉ nhắc.
  List<String> manualNotes(CourtState c) {
    final r = <String>[];
    final a = c.t![0].map((id) => player(id)?.name).toList(), b = c.t![1].map((id) => player(id)?.name).toList();
    for (final x in s.rules) {
      final same = (a.contains(x.a) && a.contains(x.b)) || (b.contains(x.a) && b.contains(x.b));
      final vs = (a.contains(x.a) && b.contains(x.b)) || (b.contains(x.a) && a.contains(x.b));
      if (x.type == 'team' ? same : vs) r.add('${x.a} và ${x.b} có điều kiện ${x.type == 'team' ? 'không cùng đội' : 'không đối đầu'}');
    }
    for (final id in c.t!.expand((tm) => tm)) {
      final p = player(id);
      if (p == null) continue;
      if (capped(p)) {
        r.add('${p.name} đã đủ ${p.played} trận');
      } else if (tired(p)) {
        r.add('${p.name} vừa đánh ${p.streak} trận liền');
      }
    }
    return r;
  }

  // Các thao tác kèm điều kiện "vẫn là thứ người dùng đang thấy": khi máy khác vừa lưu trước,
  // app làm lại thao tác trên dữ liệu mới nhất, và bỏ qua nếu sân đã đổi.
  String? startIfCurrent(int ci, String? key) {
    if (ci >= s.court.length) return null;
    final c = s.court[ci];
    if (c.st != 'prop' || c.key != key) return 'Đề xuất ở ${s.unit} ${ci + 1} vừa đổi ở máy khác — xem lại rồi bấm Bắt đầu';
    startMatch(ci);
    return null;
  }

  String? swapIfCurrent(int ci, String? key) {
    if (ci >= s.court.length) return null;
    final c = s.court[ci];
    if (c.st == 'prop' && c.key == key) swap(ci);
    return null;
  }

  String? cancelIfCurrent(int ci, int no) {
    if (ci >= s.court.length) return null;
    final c = s.court[ci];
    if (c.st == 'play' && c.no == no) cancelMatch(ci);
    return null;
  }

  void swap(int ci) {
    final c = s.court[ci];
    if (c.key != null) c.skip.add(c.key!);
    propose(ci);
  }

  // ------------------------------------------------------------ Thao tác

  String? setStatus(String id, String st) {
    final p = player(id);
    if (p == null || p.st == st) return null;
    final t = now();
    final oc = onCourt(id);
    if (oc >= 0 && st != 'in') return '${p.name} đang thi đấu ở ${s.unit} ${oc + 1}';
    if (p.st == 'in' && p.since != null) {
      p.acc += t - p.since!;
      p.since = null;
    }
    if (st == 'in') {
      p.since = t;
      p.sat = 0;
      p.streak = 0;
      if (p.arr == null) {
        p.arr = t;
        if (s.startAt != null) {
          final late = t - s.startAt!;
          p.credit = late <= s.grace * 60000 ? late : 0;
        }
      }
    }
    p.st = st;
    refresh([id]);
    return null;
  }

  String? addPlayer(String name, String g) {
    name = name.trim();
    if (name.length > 24) name = name.substring(0, 24);
    if (name.isEmpty) return 'Nhập tên người chơi';
    if (s.players.any((p) => p.name.toLowerCase() == name.toLowerCase())) return '$name đã có trong buổi';
    final p = Player(id: uid(), name: name, g: g);
    s.players.add(p);
    setStatus(p.id, 'in');
    return null;
  }

  /// Thêm một thành viên phòng vào danh sách chơi (mỗi người một lần). Trả về tên đã thêm, hoặc null nếu không thêm.
  String? addMember(String mid, String name, String? g) {
    if (!s.seen.contains(mid)) s.seen.add(mid);
    if (s.players.any((p) => p.mid == mid)) return null;
    for (final p in s.players) {
      if (p.mid == null && p.name.toLowerCase() == name.toLowerCase()) {
        p.mid = mid;
        return null;
      }
    }
    var nm = name;
    var i = 2;
    while (s.players.any((p) => p.name.toLowerCase() == nm.toLowerCase())) {
      nm = '${name.length > 21 ? name.substring(0, 21) : name} ${i++}';
    }
    if (addPlayer(nm, g == 'F' ? 'F' : 'M') != null) return null;
    s.players.last.mid = mid;
    return nm;
  }

  void setGender(String id, String g) {
    final p = player(id);
    if (p == null || p.g == g) return;
    p.g = g;
    reproposeAll();
  }

  String? deletePlayer(String id) {
    if (onCourt(id) >= 0) return 'Người này đang thi đấu';
    s.players.removeWhere((p) => p.id == id);
    refresh([id]);
    return null;
  }

  void startMatch(int ci) {
    final c = s.court[ci];
    if (c.st != 'prop' || c.t == null) return;
    final t = now();
    if (s.startAt == null) {
      s.startAt = t;
      for (final p in s.players) {
        p.acc = 0;
        p.credit = 0;
        if (p.st == 'in') p.since = t;
      }
    }
    final ids = c.t!.expand((tm) => tm).toSet();
    final snap = <String, List<int>>{};
    for (final p in s.players) {
      if (ids.contains(p.id)) {
        snap[p.id] = [p.streak, p.sat];
        p.streak++;
        p.sat = 0;
      } else if (p.st == 'in' && !capped(p)) {
        snap[p.id] = [p.streak, p.sat];
        p.sat++;
        if (onCourt(p.id) < 0) p.streak = 0;
      }
    }
    c.snap = snap;
    c.st = 'play';
    c.startAt = t;
    c.no = ++s.no;
    c.skip = [];
    for (var i = 0; i < s.court.length; i++) {
      if (s.court[i].st == 'idle') propose(i);
    }
  }

  void cancelMatch(int ci) {
    final c = s.court[ci];
    final snap = c.snap;
    if (snap != null) {
      snap.forEach((id, v) {
        final p = player(id);
        if (p != null) {
          p.streak = v[0];
          p.sat = v[1];
        }
      });
    }
    c.snap = null;
    c.st = 'idle';
    c.t = null;
    refresh([]);
  }

  String? finish(int ci, int sa, int sb, {int? no}) {
    if (ci >= s.court.length) return 'Trận này không còn diễn ra';
    final c = s.court[ci];
    if (c.st != 'play' || c.t == null) return 'Trận này không còn diễn ra';
    if (no != null && c.no != no) return 'Trận này đã được nhập điểm ở máy khác';
    if (sa == sb && !s.draw) return 'Điểm không được hòa';
    final t = now();
    final a = c.t![0], b = c.t![1];
    String nm(String id) => player(id)?.name ?? '?';
    final h = HistoryEntry(
      no: c.no, court: ci + 1, end: t,
      t: [List.of(a), List.of(b)],
      n: [a.map(nm).toList(), b.map(nm).toList()],
      s: [sa, sb], prev: {},
    );
    for (final id in [...a, ...b]) {
      final p = player(id);
      if (p == null) continue;
      final inA = a.contains(id);
      final own = inA ? sa : sb, oth = inA ? sb : sa;
      h.prev[id] = p.lastEnd;
      p.played++;
      if (own > oth) {
        p.w++;
      } else if (own < oth) {
        p.l++;
      } else {
        p.d++;
      }
      p.pf += own;
      p.pa += oth;
      p.lastEnd = t;
    }
    for (final tm in [a, b]) {
      for (var i = 0; i < tm.length; i++) {
        for (var j = i + 1; j < tm.length; j++) {
          final key = pk(tm[i], tm[j]);
          s.pc[key] = (s.pc[key] ?? 0) + 1;
        }
      }
    }
    for (final x in a) {
      for (final y in b) {
        final key = pk(x, y);
        s.oc[key] = (s.oc[key] ?? 0) + 1;
      }
    }
    s.hist.insert(0, h);
    c.st = 'idle';
    c.t = null;
    c.skip = [];
    c.snap = null;
    propose(ci);
    refresh([]);
    return null;
  }

  String? undo() {
    if (s.hist.isEmpty) return null;
    final h = s.hist.removeAt(0);
    final a = h.t[0], b = h.t[1];
    void dec(Map<String, int> m, String k) => m[k] = max(0, (m[k] ?? 0) - 1);
    for (final id in [...a, ...b]) {
      final p = player(id);
      if (p == null) continue;
      final inA = a.contains(id);
      final own = inA ? h.s[0] : h.s[1], oth = inA ? h.s[1] : h.s[0];
      p.played--;
      if (own > oth) {
        p.w--;
      } else if (own < oth) {
        p.l--;
      } else {
        p.d--;
      }
      p.pf -= own;
      p.pa -= oth;
      p.lastEnd = h.prev[id];
    }
    for (final tm in [a, b]) {
      for (var i = 0; i < tm.length; i++) {
        for (var j = i + 1; j < tm.length; j++) {
          dec(s.pc, pk(tm[i], tm[j]));
        }
      }
    }
    for (final x in a) {
      for (final y in b) {
        dec(s.oc, pk(x, y));
      }
    }
    return null;
  }

  String? changeCourts(int d) {
    final n = (s.courts + d).clamp(1, 4);
    if (n == s.courts) return null;
    if (n < s.courts) {
      if (s.court.length >= s.courts && s.court[s.courts - 1].st == 'play') return '${s.unit} ${s.courts} đang thi đấu';
      if (s.court.length > n) s.court.removeRange(n, s.court.length);
    }
    s.courts = n;
    ensureCourts();
    reproposeAll();
    return null;
  }

  String? addRule(String a, String b, String type, bool hard) {
    if (a.isEmpty || b.isEmpty || a == b) return 'Chọn hai người khác nhau';
    if (s.rules.any((r) => r.type == type && pk(r.a, r.b) == pk(a, b))) return 'Điều kiện này đã có';
    s.rules.add(Rule(id: uid(), a: a, b: b, type: type, hard: hard));
    reproposeAll();
    return null;
  }

  void removeRule(String id) {
    s.rules.removeWhere((r) => r.id == id);
    reproposeAll();
  }

  bool get anyPlaying => s.court.any((c) => c.st == 'play');

  String? setSport(String key) {
    if (anyPlaying) return 'Đang có trận — đổi môn sau khi các trận kết thúc';
    s.applySport(key);
    reproposeAll();
    return null;
  }

  String? setTeamSize(int k) {
    if (anyPlaying) return 'Đang có trận — đổi số người sau khi các trận kết thúc';
    s.k = k.clamp(1, 6);
    reproposeAll();
    return null;
  }

  void setFormat(String key, bool on) {
    s.fmt[key] = on;
    reproposeAll();
  }

  void setMaxMatches(int n) {
    s.maxMatches = n.clamp(0, 99);
    reproposeAll();
  }

  void setCap(String id, int n) {
    final p = player(id);
    if (p == null) return;
    p.cap = n.clamp(0, 99);
    refresh([id]);
  }

  void setRotation({int? maxRest, int? maxStreak}) {
    if (maxRest != null) s.maxRest = maxRest.clamp(-1, 9);
    if (maxStreak != null) s.maxStreak = maxStreak.clamp(0, 9);
    reproposeAll();
  }

  /// Buổi mới: xóa người chơi, trận, thống kê; giữ điều kiện và cài đặt.
  void newSession() {
    final o = s;
    s = SessionState(
      courts: o.courts, grace: o.grace, fmt: Map.of(o.fmt), rules: o.rules,
      sport: o.sport, k: o.k, unit: o.unit, target: o.target, draw: o.draw, sname: o.sname,
      maxRest: o.maxRest, maxStreak: o.maxStreak, maxMatches: o.maxMatches,
    );
    ensureCourts();
  }

  List<Player> ranked() {
    final r = s.players.where((p) => p.played > 0 || p.st != 'wait').toList();
    r.sort((a, b) {
      final pa = 3 * a.w + a.d, pb = 3 * b.w + b.d;
      if (pb != pa) return pb.compareTo(pa);
      final da = a.pf - a.pa, db = b.pf - b.pa;
      if (db != da) return db.compareTo(da);
      return b.played.compareTo(a.played);
    });
    return r;
  }

  /// Lý do đề xuất, hiện dưới sân.
  String reason(int ci, Map<String, Metric> m) {
    final c = s.court[ci];
    if (c.st != 'prop' || c.t == null) return '';
    final r = <String>[];
    for (final id in c.t!.expand((tm) => tm)) {
      final p = player(id);
      final x = m[id];
      if (p == null || x == null) continue;
      if (mustPlay(p)) {
        r.add('${p.name} đã nghỉ ${p.sat} trận');
      } else if (x.def >= .5) {
        r.add('${p.name} thiếu ${x.def.toStringAsFixed(1)} trận');
      } else if (x.wait >= 10) {
        r.add('${p.name} chờ ${x.wait.floor()}′');
      }
    }
    if (s.k == 2) {
      for (final tm in c.t!) {
        final n = s.pc[pk(tm[0], tm[1])] ?? 0;
        if (n > 0) r.add('${player(tm[0])?.name} + ${player(tm[1])?.name} đã chung đội $n lần');
      }
    }
    if (c.relax) r.add('đã nới điều kiện thể thức hoặc số trận liên tiếp vì không còn phương án');
    return r.isEmpty ? '' : 'Ưu tiên: ${r.join(' · ')}';
  }
}
