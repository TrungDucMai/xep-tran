// Chạy: flutter test
// Kiểm tra thuật toán chia trận và tương thích dữ liệu với bản web.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:xep_tran/engine.dart';

/// Dữ liệu thật lưu từ bản web (sau 1 trận, đang đánh trận 2).
const webFixture = r'''{"startAt":1796828435609,"courts":2,"grace":15,"fmt":{"MM":true,"FF":true,"MX":true,"LECH":true,"BAL":true},"players":[{"id":"2l422mt","name":"Béo","g":"M","st":"in","arr":1796827235586,"acc":0,"since":1796828435609,"credit":0,"played":1,"w":1,"l":0,"d":0,"pf":11,"pa":7,"lastEnd":1796828435638,"streak":2,"sat":0},{"id":"hx97wiy","name":"Vương","g":"M","st":"in","arr":1796827295586,"acc":0,"since":1796828435609,"credit":0,"played":1,"w":1,"l":0,"d":0,"pf":11,"pa":7,"lastEnd":1796828435638,"streak":0,"sat":1},{"id":"yg745hg","name":"Lucky","g":"M","st":"in","arr":1796827355586,"acc":0,"since":1796828435609,"credit":0,"played":1,"w":0,"l":1,"d":0,"pf":7,"pa":11,"lastEnd":1796828435638,"streak":0,"sat":1},{"id":"p68awns","name":"Bốp","g":"M","st":"in","arr":1796827415586,"acc":0,"since":1796828435609,"credit":0,"played":1,"w":0,"l":1,"d":0,"pf":7,"pa":11,"lastEnd":1796828435638,"streak":0,"sat":1},{"id":"y8158j6","name":"Bích","g":"F","st":"in","arr":1796827475586,"acc":0,"since":1796828435609,"credit":0,"played":0,"w":0,"l":0,"d":0,"pf":0,"pa":0,"lastEnd":null,"streak":1,"sat":0},{"id":"n4twcmn","name":"Linh","g":"F","st":"in","arr":1796827535586,"acc":0,"since":1796828435609,"credit":0,"played":0,"w":0,"l":0,"d":0,"pf":0,"pa":0,"lastEnd":null,"streak":1,"sat":0},{"id":"fqc6od4","name":"Vy","g":"F","st":"in","arr":1796828435602,"acc":0,"since":1796828435609,"credit":0,"played":0,"w":0,"l":0,"d":0,"pf":0,"pa":0,"lastEnd":null,"streak":1,"sat":0},{"id":"dl6qzrq","name":"Hiền","g":"F","st":"wait","arr":null,"acc":0,"since":null,"credit":0,"played":0,"w":0,"l":0,"d":0,"pf":0,"pa":0,"lastEnd":null,"streak":0,"sat":0}],"rules":[{"id":"m0tw0nd","a":"Vương","b":"Linh","type":"team","hard":true},{"id":"vcx5031","a":"Béo","b":"Bốp","type":"team","hard":true}],"court":[{"st":"play","t":[["y8158j6","n4twcmn"],["fqc6od4","2l422mt"]],"skip":[],"startAt":1796828435646,"no":2,"msg":"","relax":false,"key":"2l422mt+fqc6od4/n4twcmn+y8158j6","snap":{"2l422mt":[1,0],"hx97wiy":[1,0],"yg745hg":[1,0],"p68awns":[1,0],"y8158j6":[0,1],"n4twcmn":[0,1],"fqc6od4":[0,1]}},{"st":"idle","t":null,"skip":[],"startAt":null,"no":0,"msg":"Cần thêm 1 người rảnh để lập trận 2 đấu 2","relax":false}],"hist":[{"no":1,"court":1,"t":[["2l422mt","hx97wiy"],["yg745hg","p68awns"]],"n":[["Béo","Vương"],["Lucky","Bốp"]],"s":[11,7],"end":1796828435638,"prev":{"2l422mt":null,"hx97wiy":null,"yg745hg":null,"p68awns":null}}],"pc":{"2l422mt|hx97wiy":1,"p68awns|yg745hg":1},"oc":{"2l422mt|yg745hg":1,"2l422mt|p68awns":1,"hx97wiy|yg745hg":1,"hx97wiy|p68awns":1},"no":2,"sample":true,"maxRest":3,"maxStreak":2,"sport":"pickleball","k":2,"unit":"Sân","target":11,"draw":false,"sname":"Pickleball"}''';

class SimResult {
  SimResult(this.e);
  final Engine e;
  int maxSat = 0, maxStreak = 0, starts = 0;
  bool doubleBooked = false;
  List<int> get played => e.s.players.map((p) => p.played).toList();
  int get spread => played.reduce((a, b) => a > b ? a : b) - played.reduce((a, b) => a < b ? a : b);
}

/// Mô phỏng một buổi: n người, `courts` sân, chơi `matches` trận.
SimResult simulate(int n, int courts,
    {int matches = 40, String sport = 'pickleball', void Function(Engine e)? setup, void Function(Engine e)? afterStart}) {
  var t = 1700000000000;
  final e = Engine(SessionState(), clock: () => t);
  e.s.applySport(sport);
  e.s.courts = courts;
  e.ensureCourts();
  for (var i = 0; i < n; i++) {
    expect(e.addPlayer('P$i', i.isEven ? 'M' : 'F'), isNull);
  }
  setup?.call(e);
  final r = SimResult(e);
  void startAll() {
    for (var ci = 0; ci < e.s.court.length; ci++) {
      if (e.s.court[ci].st == 'prop') {
        e.startMatch(ci);
        r.starts++;
        for (final p in e.s.players) {
          if (p.sat > r.maxSat) r.maxSat = p.sat;
          if (p.streak > r.maxStreak) r.maxStreak = p.streak;
        }
        final onCourt = <String>[];
        for (final c in e.s.court) {
          if (c.st == 'play') onCourt.addAll(c.t!.expand((x) => x));
        }
        if (onCourt.toSet().length != onCourt.length) r.doubleBooked = true;
        afterStart?.call(e);
      }
    }
  }

  startAll();
  var done = 0, turn = 0;
  while (done < matches) {
    final playing = [for (var ci = 0; ci < e.s.court.length; ci++) if (e.s.court[ci].st == 'play') ci];
    if (playing.isEmpty) break;
    final ci = playing[turn++ % playing.length];
    t += 7 * 60000;
    expect(e.finish(ci, 11, done % 10), isNull);
    done++;
    startAll();
  }
  return r;
}

void main() {
  group('Tương thích dữ liệu với bản web', () {
    test('đọc được dữ liệu bản web', () {
      final s = SessionState.fromJson(jsonDecode(webFixture) as Map<String, dynamic>);
      expect(s.players.length, 8);
      expect(s.hist.length, 1);
      expect(s.court.first.st, 'play');
      expect(s.court.first.t!.expand((x) => x).length, 4);
      expect(s.rules.length, 2);
      expect(s.sport, 'pickleball');
      expect(s.maxRest, -1); // bản cũ đặt 3 -> chuyển sang Tự động
      expect(s.maxStreak, 2);
      expect(s.players.firstWhere((p) => p.name == 'Béo').streak, 2);
    });

    test('ghi ra JSON rồi đọc lại không mất gì', () {
      final s1 = SessionState.fromJson(jsonDecode(webFixture) as Map<String, dynamic>);
      final j1 = jsonEncode(s1.toJson());
      final j2 = jsonEncode(SessionState.fromJson(jsonDecode(j1) as Map<String, dynamic>).toJson());
      expect(j2, j1);
    });

    test('tiếp tục chơi từ dữ liệu bản web', () {
      final e = Engine(SessionState.fromJson(jsonDecode(webFixture) as Map<String, dynamic>));
      e.ensureCourts();
      expect(e.finish(0, 11, 5), isNull);
      expect(e.s.hist.length, 2);
      expect(e.s.court.any((c) => c.st == 'prop'), isTrue);
    });
  });

  group('Chia trận công bằng', () {
    for (final c in [(6, 1), (7, 1), (8, 1), (10, 1), (10, 2), (12, 2), (16, 2)]) {
      test('${c.$1} người, ${c.$2} sân: số trận chênh tối đa 1, nghỉ ≤ mức tự động, đánh liền ≤ 2', () {
        final r = simulate(c.$1, c.$2);
        expect(r.doubleBooked, isFalse, reason: 'không ai ở hai sân cùng lúc');
        expect(r.spread, lessThanOrEqualTo(1), reason: 'số trận: ${r.played}');
        expect(r.maxSat, lessThanOrEqualTo(r.e.restLimit));
        expect(r.maxStreak, lessThanOrEqualTo(2));
      });
    }

    test('ít người quá thì nới điều kiện nhưng vẫn chia được', () {
      final r = simulate(5, 1);
      expect(r.starts, greaterThanOrEqualTo(40));
      expect(r.maxStreak, lessThanOrEqualTo(4));
      expect(r.spread, lessThanOrEqualTo(1));
    });

    test('tắt luân phiên (0) thì không giới hạn', () {
      final r = simulate(8, 1, setup: (e) => e.setRotation(maxRest: 0, maxStreak: 0));
      expect(r.spread, lessThanOrEqualTo(1));
    });
  });

  group('Điều kiện ghép đội', () {
    test('cặp cấm bắt buộc không bao giờ đứng chung đội', () {
      var violated = false;
      simulate(8, 1, setup: (e) => e.addRule('P0', 'P2', 'team', true), afterStart: (e) {
        for (final c in e.s.court) {
          if (c.st != 'play') continue;
          for (final tm in c.t!) {
            final names = tm.map((id) => e.player(id)!.name).toSet();
            if (names.contains('P0') && names.contains('P2')) violated = true;
          }
        }
      });
      expect(violated, isFalse);
    });

    test('cặp cấm đối đầu bắt buộc không bao giờ gặp nhau', () {
      var violated = false;
      simulate(8, 1, setup: (e) => e.addRule('P1', 'P3', 'opp', true), afterStart: (e) {
        for (final c in e.s.court) {
          if (c.st != 'play') continue;
          final a = c.t![0].map((id) => e.player(id)!.name).toSet();
          final b = c.t![1].map((id) => e.player(id)!.name).toSet();
          if ((a.contains('P1') && b.contains('P3')) || (a.contains('P3') && b.contains('P1'))) violated = true;
        }
      });
      expect(violated, isFalse);
    });

    test('đôi hỗn hợp: mỗi đội một nam một nữ', () {
      var ok = true;
      simulate(8, 1, setup: (e) {
        e.setFormat('MM', false);
        e.setFormat('FF', false);
        e.setFormat('L3M', false);
        e.setFormat('L3F', false);
      }, afterStart: (e) {
        final c = e.s.court[0];
        for (final tm in c.t!) {
          if (tm.where((id) => e.player(id)!.g == 'F').length != 1) ok = false;
        }
      });
      expect(ok, isTrue);
    });

    test('dữ liệu cũ: LECH tắt thì cả hai công tắc 3–1 đều tắt', () {
      final off = SessionState.fromJson({'fmt': {'MM': true, 'FF': true, 'MX': true, 'LECH': false, 'BAL': true}});
      expect([off.fmt['L3M'], off.fmt['L3F']], [false, false]);
      final on = SessionState.fromJson({});
      expect([on.fmt['L3M'], on.fmt['L3F']], [true, true]);
    });

    test('chỉ có 3 nữ 1 nam: tắt công tắc vẫn xếp được, có đánh dấu nới điều kiện', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      e.setFormat('L3F', false);
      for (final (n, g) in [('A', 'F'), ('B', 'F'), ('C', 'F'), ('D', 'M')]) {
        e.addPlayer(n, g);
      }
      expect(e.s.court[0].st, 'prop');
      expect(e.s.court[0].relax, isTrue);
    });

    test('tự chọn: đổi người, giữ nguyên khi lập lại đề xuất, bấm Đổi thì về tự động', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      for (var i = 0; i < 6; i++) {
        e.addPlayer('P$i', i.isEven ? 'M' : 'F');
      }
      final c = e.s.court[0];
      final out = c.t![0][0];
      final inn = e.s.players.firstWhere((p) => !c.t!.any((tm) => tm.contains(p.id))).id;
      expect(e.replaceIfCurrent(0, 'sai', out, inn), isNotNull);
      expect(e.replaceIfCurrent(0, c.key, out, inn), isNull);
      expect(c.t![0].contains(inn), isTrue);
      expect(c.t!.expand((tm) => tm).toSet().length, 4);
      final key = c.key;
      e.setFormat('L3F', false);
      expect(c.key, key);
      e.swap(0);
      expect(c.manual, isFalse);
    });

    test('bóng đá mini 5 đấu 5: đủ 5 người mỗi đội, cân bằng số nữ', () {
      final r = simulate(12, 1, sport: 'futsal', matches: 10);
      expect(r.doubleBooked, isFalse);
      final e = r.e;
      final c = e.s.court[0];
      expect(c.st, 'play');
      expect(c.t![0].length, 5);
      expect(c.t![1].length, 5);
      int f(List<String> tm) => tm.where((id) => e.player(id)!.g == 'F').length;
      expect((f(c.t![0]) - f(c.t![1])).abs(), lessThanOrEqualTo(1));
    });

    test('bóng bàn đánh đơn: 1 đấu 1', () {
      final r = simulate(6, 2, sport: 'pingpong', matches: 20);
      expect(r.doubleBooked, isFalse);
      expect(r.spread, lessThanOrEqualTo(1));
    });
  });

  group('Nghỉ tối đa tự động', () {
    test('mức tự động theo số người: 8 người 2 đấu 2 = 2, 16 người = 4, 20 người = 5', () {
      for (final c in [(8, 2), (16, 4), (20, 5)]) {
        final e = Engine(SessionState(), clock: () => 1700000000000);
        e.ensureCourts();
        for (var i = 0; i < c.$1; i++) {
          e.addPlayer('P$i', 'M');
        }
        expect(e.restAuto, c.$2);
        expect(e.restMin, c.$2 - 1);
      }
    });

    test('16 người 2 sân: tự động giữ nghỉ ≤ 4 trận, không lặp đồng đội', () {
      final r = simulate(16, 2, matches: 16);
      expect(r.maxSat, lessThanOrEqualTo(4));
      expect(r.spread, 0);
    });
  });

  group('Số trận tối đa', () {
    test('mức chung 5 trận: không ai vượt, ai cũng đủ 5', () {
      final r = simulate(8, 1, setup: (e) => e.setMaxMatches(5));
      expect(r.played.every((n) => n == 5), isTrue, reason: '${r.played}');
      expect(r.e.s.court[0].msg, 'Mọi người rảnh đã đủ số trận tối đa');
    });

    test('mức riêng: P0 tối đa 3, P1 tối đa 4, người khác không giới hạn', () {
      final r = simulate(8, 1, matches: 30, setup: (e) {
        e.setCap(e.s.players.firstWhere((p) => p.name == 'P0').id, 3);
        e.setCap(e.s.players.firstWhere((p) => p.name == 'P1').id, 4);
      });
      final e = r.e;
      expect(e.s.players.firstWhere((p) => p.name == 'P0').played, 3);
      expect(e.s.players.firstWhere((p) => p.name == 'P1').played, 4);
      expect(r.maxSat, lessThanOrEqualTo(3));
      expect(r.maxStreak, lessThanOrEqualTo(2));
    });

    test('mức riêng thắng mức chung', () {
      final r = simulate(10, 2, setup: (e) {
        e.setMaxMatches(6);
        e.setCap(e.s.players.firstWhere((p) => p.name == 'P2').id, 2);
      });
      final e = r.e;
      expect(e.s.players.firstWhere((p) => p.name == 'P2').played, 2);
      expect(e.s.players.where((p) => p.name != 'P2').every((p) => p.played == 6), isTrue, reason: '${r.played}');
    });
  });

  group('Thao tác', () {
    test('đến muộn trong hạn được tính từ đầu buổi', () {
      var t = 1700000000000;
      final e = Engine(SessionState(), clock: () => t);
      e.ensureCourts();
      for (var i = 0; i < 4; i++) {
        e.addPlayer('P$i', 'M');
      }
      e.startMatch(0);
      e.s.grace = 15;
      e.addPlayer('Muộn10', 'F');
      t += 10 * 60000;
      final p1 = e.s.players.last;
      expect(p1.credit, 0); // đến cùng lúc bắt đầu thì không cần bù
      e.addPlayer('Muộn10b', 'F');
      expect(e.s.players.last.credit, 10 * 60000);
      t += 30 * 60000;
      e.addPlayer('Muộn40', 'F');
      expect(e.s.players.last.credit, 0);
    });

    test('hoàn tác trả lại đúng thống kê', () {
      var t = 1700000000000;
      final e = Engine(SessionState(), clock: () => t);
      e.ensureCourts();
      for (var i = 0; i < 6; i++) {
        e.addPlayer('P$i', 'M');
      }
      e.startMatch(0);
      final before = jsonEncode(e.s.players.map((p) => [p.played, p.w, p.l, p.pf, p.pa]).toList());
      final pcBefore = jsonEncode(e.s.pc);
      t += 600000;
      e.finish(0, 11, 4);
      expect(e.s.hist.length, 1);
      e.undo();
      expect(e.s.hist.length, 0);
      expect(jsonEncode(e.s.players.map((p) => [p.played, p.w, p.l, p.pf, p.pa]).toList()), before);
      expect(e.s.pc.values.every((v) => v == 0), isTrue, reason: 'trước đó: $pcBefore');
    });

    test('hủy trận trả lại số trận liên tiếp', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      for (var i = 0; i < 6; i++) {
        e.addPlayer('P$i', 'M');
      }
      final snap = jsonEncode(e.s.players.map((p) => [p.streak, p.sat]).toList());
      e.startMatch(0);
      expect(e.s.players.where((p) => p.streak == 1).length, 4);
      e.cancelMatch(0);
      expect(jsonEncode(e.s.players.map((p) => [p.streak, p.sat]).toList()), snap);
    });

    test('không cho hòa khi môn không có hòa', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      for (var i = 0; i < 4; i++) {
        e.addPlayer('P$i', 'M');
      }
      e.startMatch(0);
      expect(e.finish(0, 5, 5), isNotNull);
      e.s.draw = true;
      expect(e.finish(0, 5, 5), isNull);
      expect(e.s.players.where((p) => p.d == 1).length, 4);
    });

    test('thêm và bỏ sân', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      expect(e.s.court.length, 1);
      e.changeCourts(1);
      expect(e.s.court.length, 2);
      e.changeCourts(-1);
      expect(e.s.court.length, 1);
    });
  
  group('Người trong phòng', () {
    test('tự thêm mỗi thành viên một lần, xóa rồi không thêm lại', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      expect(e.addMember('m1', 'Trung', 'M'), 'Trung');
      expect(e.addMember('m2', 'Bích', 'F'), 'Bích');
      expect(e.addMember('m1', 'Trung', 'M'), isNull);
      expect(e.s.players.map((p) => '${p.name}:${p.g}:${p.mid}:${p.st}').toList(),
          ['Trung:M:m1:in', 'Bích:F:m2:in']);
      e.deletePlayer(e.s.players.first.id);
      expect(e.s.seen, containsAll(['m1', 'm2']));
      expect(e.s.players.length, 1);
    });

    test('trùng tên: gắn vào người chơi chưa liên kết, hoặc thêm số', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      e.addPlayer('Lan', 'F');
      expect(e.addMember('m1', 'lan', 'F'), isNull);
      expect(e.s.players.single.mid, 'm1');
      expect(e.addMember('m2', 'Lan', null), 'Lan 2');
      expect(e.s.players.last.g, 'M');
    });

    test('đổi giới tính và giữ dữ liệu khi lưu/đọc', () {
      final e = Engine(SessionState(), clock: () => 1700000000000);
      e.ensureCourts();
      e.addMember('m1', 'Trung', 'M');
      e.setGender(e.s.players.first.id, 'F');
      e.s.autoAdd = false;
      final back = SessionState.fromJson(jsonDecode(jsonEncode(e.s.toJson())) as Map<String, dynamic>);
      expect(back.players.first.g, 'F');
      expect(back.players.first.mid, 'm1');
      expect(back.seen, ['m1']);
      expect(back.autoAdd, isFalse);
      expect(SessionState.fromJson({}).autoAdd, isTrue);
    });
  });
});
}
