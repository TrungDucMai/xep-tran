// Trạng thái của app: dữ liệu buổi, lưu trên máy, phòng chung qua Supabase.

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'engine.dart';

class Member {
  final String id, name, role; // role: owner | manager | viewer
  final String? g; // M | F
  Member(this.id, this.name, this.role, [this.g]);
  factory Member.fromJson(Map<String, dynamic> j) =>
      Member(j['id'] as String, (j['name'] ?? '') as String, (j['role'] ?? 'viewer') as String, j['g'] as String?);
}

class RosterEntry {
  final String n, g;
  RosterEntry(this.n, this.g);
  Map<String, dynamic> toJson() => {'n': n, 'g': g};
}

const roleLabel = {'owner': 'Chủ phòng', 'manager': 'Quản lý', 'viewer': 'Thành viên'};

class AppController extends ChangeNotifier {
  late SharedPreferences _prefs;
  late Engine engine;
  SessionState get s => engine.s;

  List<RosterEntry> roster = [];
  String me = '';
  String myG = ''; // giới tính của mình, để được tự thêm vào danh sách chơi đúng Nam/Nữ
  late String myId;
  late String mySecret;

  // Phòng chung
  SupabaseClient? sb;
  String? room;
  String? pendingCode; // mã phòng cần vào khi mở app (link web hoặc phòng đã lưu)
  int ver = 0;
  RealtimeChannel? _chan;
  String sync = 'off'; // off | ok | busy | err
  List<Member> members = [];
  Set<String> online = {};
  bool joining = false;
  bool _leaving = false;
  Future<void> _queue = Future.value();
  // Thao tác chưa lưu lên phòng: nếu máy khác lưu trước, làm lại chúng trên dữ liệu mới nhất
  final List<String? Function(Engine)> _pending = [];
  final Set<String> _myPushIds = {};
  bool _replaying = false;

  final _msg = StreamController<String>.broadcast();
  Stream<String> get messages => _msg.stream;
  void toast(String m) {
    if (!_replaying) _msg.add(m);
  }

  bool get syncEnabled => sb != null;
  String get myRole {
    for (final m in members) {
      if (m.id == myId) return m.role;
    }
    return 'viewer';
  }

  bool get canEdit => room == null || myRole != 'viewer';
  bool get isOwner => room != null && myRole == 'owner';

  // ------------------------------------------------------------ Khởi động

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString('xt-state');
    SessionState st;
    try {
      st = raw == null ? SessionState() : SessionState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      // Dữ liệu mẫu từ bản cũ: bỏ đi để bắt đầu trống
      if (st.sample) st = SessionState();
    } catch (_) {
      st = SessionState();
    }
    engine = Engine(st);
    engine.ensureCourts();
    engine.refresh([]);

    final r = _prefs.getString('xt-roster');
    if (r != null) {
      roster = (jsonDecode(r) as List).map((e) => RosterEntry(e['n'] as String, e['g'] as String)).toList();
    }
    me = _prefs.getString('xt-me') ?? '';
    myG = _prefs.getString('xt-g') ?? '';
    myId = _prefs.getString('xt-id') ?? _uuid();
    mySecret = _prefs.getString('xt-secret') ?? _key(32);
    await _prefs.setString('xt-id', myId);
    await _prefs.setString('xt-secret', mySecret);

    if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
      sb = Supabase.instance.client;
      // Bản web: mở link dạng .../#ABC123 thì vào thẳng phòng đó
      final frag = kIsWeb ? Uri.base.fragment.toUpperCase() : '';
      if (RegExp(r'^[A-Z0-9]{6}$').hasMatch(frag)) {
        pendingCode = frag;
      } else {
        pendingCode = _prefs.getString('xt-room');
      }
    }
    _saveLocal();
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  static String _key(int n) {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
    final r = Random.secure();
    return List.generate(n, (_) => a[r.nextInt(a.length)]).join();
  }

  static String _code() {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => a[r.nextInt(a.length)]).join();
  }

  void _saveLocal() {
    _prefs.setString('xt-state', jsonEncode(s.toJson()));
    _prefs.setString('xt-roster', jsonEncode(roster.map((e) => e.toJson()).toList()));
  }

  // ------------------------------------------------------------ Thao tác dữ liệu

  /// Chạy một thao tác sửa dữ liệu buổi. Trả về lỗi (nếu có) và tự báo lên màn hình.
  String? act(String? Function(Engine e) fn) {
    if (!canEdit) {
      const m = 'Chỉ người quản lý phòng mới thao tác được';
      toast(m);
      return m;
    }
    final err = fn(engine);
    if (err != null) toast(err);
    _saveLocal();
    if (room != null) {
      _pending.add(fn);
      _queue = _queue.then((_) => _push());
    }
    notifyListeners();
    return err;
  }

  String? addPlayer(String name, String g) {
    final err = act((e) => e.addPlayer(name, g));
    final n = name.trim();
    if (err == null && n.isNotEmpty && !roster.any((r) => r.n == n)) {
      roster.add(RosterEntry(n, g));
      _saveLocal();
    }
    return err;
  }

  void removeFromRoster(String n) {
    roster.removeWhere((r) => r.n == n);
    _saveLocal();
    notifyListeners();
  }

  void setMe(String name, [String? g]) {
    me = name.trim();
    if (me.length > 24) me = me.substring(0, 24);
    _prefs.setString('xt-me', me);
    if (g == 'M' || g == 'F') {
      myG = g!;
      _prefs.setString('xt-g', myG);
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ Người trong phòng → người chơi

  /// Thành viên phòng chưa có trong danh sách chơi.
  List<Member> get membersNotPlaying => members.where((m) => !s.players.any((p) => p.mid == m.id)).toList();

  void addMembers(List<Member> list) {
    final ms = [for (final m in list) (m.id, m.name, m.g)];
    if (ms.isEmpty) return;
    var added = <String>[];
    act((e) {
      final a = [for (final m in ms) e.addMember(m.$1, m.$2, m.$3)].whereType<String>().toList();
      if (!_replaying) added = a;
      return null;
    });
    if (added.isNotEmpty) toast('Đã thêm ${added.join(', ')} vào danh sách chơi');
  }

  /// Ai vào phòng thì tự được thêm vào danh sách chơi (chỉ máy của chủ phòng/quản lý làm việc này).
  void _autoAdd() {
    if (room == null || sync != 'ok' || joining || _leaving || !canEdit || !s.autoAdd) return;
    final ms = members.where((m) => !s.seen.contains(m.id)).toList();
    if (ms.isNotEmpty) addMembers(ms);
  }

  void setAutoAdd(bool v) {
    act((e) {
      e.s.autoAdd = v;
      return null;
    });
    if (v) _autoAdd();
  }

  /// Gọi định kỳ để cập nhật đồng hồ trận và thời gian chờ.
  void tick() => notifyListeners();

  // ------------------------------------------------------------ Phòng chung

  void _setMembers(Object? list) {
    final before = myRole;
    members = list is List ? list.map((e) => Member.fromJson(Map<String, dynamic>.from(e as Map))).toList() : [];
    final after = myRole;
    if (room != null && before != after && sync != 'off') {
      toast(before == 'owner' && after == 'manager'
          ? 'Đã giao quyền chủ phòng — bạn giờ là quản lý'
          : after == 'owner'
              ? 'Bạn vừa trở thành chủ phòng'
              : after == 'manager'
                  ? 'Bạn được cấp quyền quản lý'
                  : 'Bạn chuyển sang chế độ thành viên (chỉ xem)');
    }
  }

  void _applyRemote(Object? state, int v) {
    ver = v;
    engine.s = SessionState.fromJson(Map<String, dynamic>.from(state as Map));
    engine.ensureCourts();
    _saveLocal();
  }

  Future<bool> _pull(String code) async {
    final row = await sb!.from('sessions').select('state,version,members').eq('code', code).maybeSingle();
    if (row == null) return false;
    _setMembers(row['members']);
    _applyRemote(row['state'], (row['version'] as num).toInt());
    return true;
  }

  void _listen() {
    final client = sb!;
    final code = room!;
    final old = _chan;
    if (old != null) client.removeChannel(old);
    final ch = client.channel('room-$code', opts: RealtimeChannelConfig(key: myId));
    _chan = ch;
    ch
        .onPresenceSync((_) {
          online = ch.presenceState().map((p) => p.key).toSet();
          notifyListeners();
        })
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'sessions',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'code', value: code),
          callback: (payload) {
            if (_chan != ch || _leaving) return;
            final n = payload.newRecord;
            _setMembers(n['members']);
            final v = (n['version'] as num).toInt();
            final st = n['state'];
            if (st is Map && _myPushIds.contains(st['pushId'])) {
              ver = max(ver, v);
            } else if (v > ver) {
              _applyRemote(st, v);
              if (_pending.isNotEmpty) _replay();
            }
            if (!members.any((m) => m.id == myId)) {
              _leaveLocal();
              toast('Bạn không còn trong phòng');
              return;
            }
            sync = 'ok';
            notifyListeners();
            _autoAdd();
          },
        )
        .subscribe((status, error) async {
          if (status == RealtimeSubscribeStatus.subscribed) {
            sync = 'ok';
            notifyListeners();
            _autoAdd();
            await ch.track({'name': me});
          } else if (status == RealtimeSubscribeStatus.channelError || status == RealtimeSubscribeStatus.timedOut) {
            sync = 'err';
            notifyListeners();
          }
        });
  }

  void _replay() {
    _replaying = true;
    try {
      for (final f in _pending) {
        try {
          f(engine);
        } catch (_) {}
      }
    } finally {
      _replaying = false;
    }
    _saveLocal();
  }

  Future<void> _push() async {
    final client = sb;
    final code = room;
    if (client == null || code == null || !canEdit) return;
    for (var attempt = 0; attempt < 6; attempt++) {
      sync = 'busy';
      notifyListeners();
      s.by = me;
      final pid = uid(10);
      s.pushId = pid;
      _myPushIds.add(pid);
      final n = _pending.length;
      try {
        final res = await client.rpc('save_session', params: {
          'p_code': code,
          'p_member': myId,
          'p_secret': mySecret,
          'p_version': ver,
          'p_state': s.toJson(),
        });
        final v = (res as num).toInt();
        if (v == -1) {
          // Máy khác vừa lưu trước: tải bản mới nhất rồi làm lại các thao tác chưa lưu
          await _pull(code);
          _replay();
          notifyListeners();
          continue;
        }
        ver = max(ver, v);
        _pending.removeRange(0, min(n, _pending.length));
        sync = 'ok';
        notifyListeners();
        return;
      } on PostgrestException catch (e) {
        if (e.message.contains('not_allowed') || e.message.contains('not_member')) {
          _pending.clear();
          try {
            await _pull(code);
          } catch (_) {}
          sync = 'ok';
          toast('Bạn không còn quyền sửa — đã tải lại dữ liệu');
        } else {
          sync = 'err';
          toast('Không lưu lên nhóm được — kiểm tra mạng');
        }
        notifyListeners();
        return;
      } catch (_) {
        sync = 'err';
        toast('Không lưu lên nhóm được — kiểm tra mạng');
        notifyListeners();
        return;
      }
    }
    _pending.clear();
    try {
      await _pull(code);
    } catch (_) {}
    sync = 'ok';
    toast('Nhiều người đang sửa cùng lúc — chưa lưu được thao tác vừa rồi, hãy làm lại');
    notifyListeners();
  }

  Future<void> createRoom() async {
    final client = sb;
    if (client == null || me.isEmpty) return;
    final code = _code();
    sync = 'busy';
    notifyListeners();
    try {
      await client.rpc('create_room', params: {
        'p_code': code,
        'p_state': s.toJson(),
        'p_member': myId,
        'p_secret': mySecret,
        'p_name': me,
        'p_g': myG.isEmpty ? null : myG,
      });
      room = code;
      ver = 1;
      members = [Member(myId, me, 'owner', myG.isEmpty ? null : myG)];
      await _prefs.setString('xt-room', code);
      _listen();
      sync = 'ok';
      toast('Đã tạo phòng $code — bạn là chủ phòng');
    } catch (_) {
      sync = 'err';
      toast('Không tạo được phòng');
    }
    notifyListeners();
    _autoAdd();
  }

  Future<void> joinRoom(String input) async {
    final client = sb;
    final code = input.trim().toUpperCase();
    if (client == null || code.isEmpty || me.isEmpty) return;
    if (code == room && _chan != null) return;
    sync = 'busy';
    joining = true;
    notifyListeners();
    try {
      final role = await client.rpc('join_room', params: {
        'p_code': code,
        'p_member': myId,
        'p_secret': mySecret,
        'p_name': me,
        'p_g': myG.isEmpty ? null : myG,
      });
      final old = _chan;
      if (old != null) {
        client.removeChannel(old);
        _chan = null;
      }
      if (!await _pull(code)) throw Exception('pull');
      room = code;
      await _prefs.setString('xt-room', code);
      _listen();
      sync = 'ok';
      toast(role == 'owner'
          ? 'Đã vào phòng $code — bạn là chủ phòng'
          : role == 'manager'
              ? 'Đã vào phòng $code — quyền quản lý'
              : 'Đã vào phòng $code — chế độ xem');
    } on PostgrestException catch (e) {
      sync = room == null ? 'off' : 'ok';
      toast(e.message.contains('no_room') ? 'Không tìm thấy phòng $code' : 'Không vào được phòng');
    } catch (_) {
      sync = 'err';
      toast('Không kết nối được');
    }
    joining = false;
    notifyListeners();
    _autoAdd();
  }

  void _leaveLocal() {
    final old = _chan;
    if (old != null) sb?.removeChannel(old);
    _chan = null;
    online = {};
    members = [];
    room = null;
    ver = 0;
    sync = 'off';
    _prefs.remove('xt-room');
    notifyListeners();
  }

  Future<void> leaveRoom() async {
    final client = sb;
    final code = room;
    if (client == null || code == null) return;
    _leaving = true;
    try {
      await client.rpc('leave_room', params: {'p_code': code, 'p_member': myId, 'p_secret': mySecret});
    } catch (_) {
      _leaving = false;
      toast('Không rời phòng được — kiểm tra mạng');
      return;
    }
    _leaveLocal();
    _leaving = false;
    toast('Đã rời phòng $code');
  }

  Future<void> setRole(String target, String role) async {
    final client = sb;
    final code = room;
    if (client == null || code == null) return;
    final name = members.firstWhere((m) => m.id == target, orElse: () => Member(target, '', '')).name;
    try {
      await client.rpc('set_role', params: {
        'p_code': code,
        'p_member': myId,
        'p_secret': mySecret,
        'p_target': target,
        'p_role': role,
      });
      toast(role == 'owner'
          ? 'Đã chuyển quyền chủ phòng cho $name'
          : role == 'manager'
              ? '$name giờ là quản lý'
              : '$name giờ chỉ xem');
    } catch (e) {
      toast('Không đổi được quyền${e.toString().contains('not_owner') ? ' — bạn không còn là chủ phòng' : ''}');
    }
  }

  Future<void> rename(String name, [String? g]) async {
    setMe(name, g);
    final client = sb;
    final code = room;
    if (client != null && code != null) {
      try {
        await client.rpc('join_room', params: {'p_code': code, 'p_member': myId, 'p_secret': mySecret, 'p_name': me, 'p_g': myG.isEmpty ? null : myG});
        await _chan?.track({'name': me});
      } catch (_) {
        toast('Không đổi được tên');
      }
    }
  }

  String get syncLabel {
    if (room == null) return '';
    const st = {'ok': 'đã đồng bộ', 'busy': 'đang lưu…', 'err': 'mất kết nối', 'off': 'chưa kết nối'};
    final by = s.by;
    return 'Phòng $room · ${roleLabel[myRole]} · ${st[sync]}'
        '${online.isNotEmpty ? ' · ${online.length} online' : ''}'
        '${by != null && by.isNotEmpty && by != me ? ' · $by vừa cập nhật' : ''}';
  }

  @override
  void dispose() {
    _msg.close();
    super.dispose();
  }
}
