import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine.dart';
import '../store.dart';
import 'common.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key, required this.ctrl});
  final AppController ctrl;
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final _code = TextEditingController();
  String? _ra, _rb;
  String _rt = 'team';
  bool _rh = true;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Widget _box(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ...children,
            ]),
          ),
        ),
      );

  Widget _hint(String t) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(t, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  // ------------------------------------------------------------ Phòng chung

  Widget _room() {
    final c = widget.ctrl;
    if (!c.syncEnabled) {
      return _box('Kết nối nhóm', [
        _hint('Bản này đang chạy riêng trên máy. Điền supabaseUrl và supabaseAnonKey trong lib/config.dart để bật phòng chung.'),
      ]);
    }
    final code = c.room;
    if (code == null) {
      return _box('Kết nối nhóm', [
        _hint('Tạo phòng để cả nhóm dùng chung một buổi. Người tạo là chủ phòng; ai có mã phòng đều vào được, không cần tài khoản.'),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            if (await ensureName(context, c)) await c.createRoom();
          },
          icon: const Icon(Icons.add),
          label: const Text('Tạo phòng'),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _code,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Mã phòng', counterText: ''),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final v = _code.text.trim().toUpperCase();
              if (v.isEmpty) return;
              if (await ensureName(context, c, code: v)) await c.joinRoom(v);
            },
            icon: const Icon(Icons.login),
            label: const Text('Vào phòng'),
          ),
        ]),
      ]);
    }
    final own = c.isOwner;
    String? nextName;
    for (final m in c.members) {
      if (m.id != c.myId) {
        nextName = m.name;
        break;
      }
    }
    return _box('Kết nối nhóm', [
      Row(children: [
        SelectableText(code, style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2)),
        const Spacer(),
        IconButton.filledTonal(
          tooltip: 'Sao chép mã / link mời',
          onPressed: () async {
            final link = kIsWeb ? '${Uri.base.removeFragment()}#$code' : code;
            await Clipboard.setData(ClipboardData(text: kIsWeb ? link : 'Vào phòng Xếp Trận, mã: $code'));
            c.toast('Đã sao chép ${kIsWeb ? 'link mời' : 'mã phòng'}');
          },
          icon: const Icon(Icons.copy),
        ),
      ]),
      _hint('Chủ phòng và quản lý điều hành buổi (bắt đầu trận, nhập điểm, sửa danh sách); thành viên xem trực tiếp. Số thứ tự là thứ tự vào phòng.'),
      const SizedBox(height: 8),
      for (var i = 0; i < c.members.length; i++) _member(c.members[i], i, own),
      if (own)
        _hint('Khi bạn rời phòng, quyền chủ phòng tự chuyển cho ${nextName != null ? '$nextName (người vào sớm nhất còn lại)' : 'người vào phòng tiếp theo'}.'),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          onPressed: () async {
            final n = await askName(context, initial: c.me, initialG: c.myG);
            if (n != null) await c.rename(n.$1, n.$2);
          },
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Đổi tên'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: () async {
            final ok = await confirm(
              context,
              'Rời phòng $code?',
              own && nextName != null ? 'Quyền chủ phòng sẽ chuyển cho $nextName.' : 'Bạn có thể vào lại bằng mã phòng.',
              ok: 'Rời phòng',
              danger: true,
            );
            if (ok) await c.leaveRoom();
          },
          icon: const Icon(Icons.logout),
          label: const Text('Rời phòng'),
        ),
      ]),
    ]);
  }

  Widget _member(Member m, int i, bool own) {
    final c = widget.ctrl;
    final cs = Theme.of(context).colorScheme;
    final self = m.id == c.myId;
    final on = c.online.contains(m.id);
    final roleColor = m.role == 'owner'
        ? const Color(0xFFFDECC8)
        : m.role == 'manager'
            ? const Color(0xFFDBEAFA)
            : cs.surfaceContainerHighest;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.circle, size: 12, color: on ? const Color(0xFF2FB36B) : cs.outlineVariant),
        title: Text('${m.name}${self ? ' (bạn)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('#${i + 1} · ${on ? 'đang online' : 'offline'}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: roleColor, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (m.role == 'owner') const Icon(Icons.workspace_premium, size: 14, color: Colors.black87),
              if (m.role == 'manager') const Icon(Icons.verified_user_outlined, size: 14, color: Colors.black87),
              const SizedBox(width: 3),
              Text(roleLabel[m.role] ?? '', style: const TextStyle(fontSize: 12, color: Colors.black87)),
            ]),
          ),
          if (own && !self)
            PopupMenuButton<String>(
              tooltip: 'Đổi quyền',
              onSelected: (v) async {
                if (v == 'owner') {
                  final ok = await confirm(context, 'Giao chủ phòng cho ${m.name}?', 'Bạn sẽ thành quản lý.', ok: 'Giao quyền');
                  if (!ok) return;
                }
                await c.setRole(m.id, v);
              },
              itemBuilder: (_) => [
                if (m.role != 'manager') const PopupMenuItem(value: 'manager', child: Text('Cho quản lý')),
                if (m.role == 'manager') const PopupMenuItem(value: 'viewer', child: Text('Bỏ quản lý')),
                const PopupMenuItem(value: 'owner', child: Text('Giao chủ phòng')),
              ],
            ),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------ Cài đặt buổi

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final s = c.s;
    final e = c.engine;
    final edit = c.canEdit;
    final locked = e.anyPlaying;
    final unit = s.unit.toLowerCase();
    final names = {...s.players.map((p) => p.name), ...c.roster.map((r) => r.n)}.toList()..sort();
    final fmts = s.k == 1
        ? [('MM', 'Nam gặp nam', ''), ('FF', 'Nữ gặp nữ', ''), ('MX', 'Nam gặp nữ', '')]
        : s.k == 2
            ? [
                ('MM', 'Đôi nam', 'nam + nam gặp nam + nam'),
                ('FF', 'Đôi nữ', 'nữ + nữ gặp nữ + nữ'),
                ('MX', 'Đôi hỗn hợp', 'mỗi đội một nam một nữ'),
                ('L3M', '3 nam 1 nữ', 'nam + nam gặp nam + nữ · chỉ xếp khi khó ghép cân'),
                ('L3F', '3 nữ 1 nam', 'nữ + nữ gặp nam + nữ · chỉ xếp khi khó ghép cân'),
              ]
            : [('BAL', 'Cân bằng giới tính', 'số nữ hai đội chênh nhau không quá 1')];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('Điều kiện & cài đặt', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text('Thay đổi có hiệu lực ngay với các $unit chưa bắt đầu.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 14),
        _room(),
        _box('Môn thể thao', [
          DropdownButtonFormField<String>(
            key: ValueKey('sport-${s.sport}'),
            initialValue: s.sport,
            decoration: const InputDecoration(labelText: 'Môn'),
            items: [
              for (final en in sports.entries)
                DropdownMenuItem(value: en.key, child: Text('${en.value.name} · ${en.value.k} đấu ${en.value.k}')),
            ],
            onChanged: edit && !locked
                ? (v) {
                    if (v != null) c.act((e) => e.setSport(v));
                  }
                : null,
          ),
          if (s.sport == 'khac') ...[
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('sname'),
              initialValue: s.sname,
              enabled: edit,
              maxLength: 24,
              decoration: const InputDecoration(labelText: 'Tên môn', counterText: ''),
              onFieldSubmitted: (v) => c.act((e) {
                e.s.sname = v.trim().isEmpty ? 'Môn khác' : v.trim();
                return null;
              }),
            ),
          ],
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Số người mỗi đội')),
            Stepper2(value: s.k, enabled: edit && !locked, onChanged: (d) => c.act((e) => e.setTeamSize(s.k + d))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Expanded(child: Text('Điểm chạm')),
            Stepper2(
              value: s.target,
              enabled: edit,
              zeroLabel: 'Không',
              onChanged: (d) {
                final v = (s.target + d).clamp(0, 99);
                c.act((e) {
                  e.s.target = v;
                  return null;
                });
              },
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Expanded(child: Text('Gọi là')),
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'Sân', label: Text('Sân')), ButtonSegment(value: 'Bàn', label: Text('Bàn'))],
              selected: {s.unit},
              showSelectedIcon: false,
              onSelectionChanged: edit
                  ? (v) => c.act((e) {
                        e.s.unit = v.first;
                        return null;
                      })
                  : null,
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cho phép hòa'),
            subtitle: const Text('Xếp hạng tính thắng 3, hòa 1'),
            value: s.draw,
            onChanged: edit
                ? (v) => c.act((e) {
                      e.s.draw = v;
                      return null;
                    })
                : null,
          ),
          if (locked) _hint('Đang có trận diễn ra — đổi môn và số người mỗi đội sau khi các trận kết thúc.'),
        ]),
        _box('Luân phiên', [
          Row(children: [
            const Expanded(child: Text('Nghỉ tối đa (trận liên tiếp)')),
            DropdownButton<int>(
              value: s.maxRest.clamp(-1, 9),
              items: [
                DropdownMenuItem(
                    value: -1, child: Text(e.eligibleCount >= 2 * s.k ? 'Tự động — ${e.restAuto} trận' : 'Tự động')),
                const DropdownMenuItem(value: 0, child: Text('Tắt')),
                for (var n = 1; n <= 9; n++) DropdownMenuItem(value: n, child: Text('$n trận')),
              ],
              onChanged: edit
                  ? (v) => c.act((e) {
                        e.setRotation(maxRest: v ?? -1);
                        return null;
                      })
                  : null,
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Expanded(child: Text('Đánh tối đa (trận liên tiếp)')),
            Stepper2(
              value: s.maxStreak,
              enabled: edit,
              zeroLabel: 'Tắt',
              onChanged: (d) {
                final v = s.maxStreak + d;
                c.act((e) {
                  e.setRotation(maxStreak: v);
                  return null;
                });
              },
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Expanded(child: Text('Số trận tối đa mỗi người')),
            Stepper2(
              value: s.maxMatches,
              enabled: edit,
              zeroLabel: 'Không',
              onChanged: (d) {
                final v = s.maxMatches + d;
                c.act((e) {
                  e.setMaxMatches(v);
                  return null;
                });
              },
            ),
          ]),
          _hint(e.eligibleCount >= 2 * s.k
              ? 'Với ${e.eligibleCount} người đang có mặt, mỗi trận ${2 * s.k} người, mỗi người phải chờ trung bình khoảng '
                  '${max(0.0, e.eligibleCount / (2 * s.k) - 1).toStringAsFixed(1)} trận. Mức thấp nhất làm được là ${e.restMin} trận, '
                  'nhưng khi đó cùng một nhóm phải gặp nhau liên tục. Tự động chọn ${e.restAuto} trận: chờ ít nhất mà vẫn đổi được đồng đội và đối thủ.'
                  '${s.maxRest > 0 && s.maxRest < e.restAuto ? ' Mức ${s.maxRest} đang thấp hơn Tự động — sẽ phải gặp lại đối thủ nhiều.' : ''}'
              : 'Chưa đủ người có mặt để tính mức nghỉ tự động.'),
          _hint('Ai đã ngồi chờ đủ số trận này sẽ được xếp vào trận kế tiếp; ai đã đánh đủ số trận liền sẽ được nghỉ ít nhất 1 trận. '
              'Khi không đủ người để giữ cả hai điều kiện, app nới điều kiện và ghi chú trên $unit. Chọn 0 để tắt. '
              'Ai đánh đủ số trận tối đa sẽ không được xếp thêm; có thể đặt riêng cho từng người ở tab Người chơi.'),
        ]),
        _box('Đến muộn trong hạn', [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final v in [0, 15, 30, 45, 60])
              ChoiceChip(
                label: Text(v == 0 ? 'Không' : '$v phút'),
                selected: s.grace == v,
                onSelected: edit
                    ? (_) => c.act((e) {
                          e.s.grace = v;
                          return null;
                        })
                    : null,
              ),
          ]),
          _hint('Đến muộn trong khoảng này được tính như có mặt từ đầu buổi, nên được ưu tiên bù trận. '
              'Muộn hơn thì mục tiêu tính theo thời gian thực có mặt. Người chưa đến hoặc đang nghỉ không bị tính thời gian.'),
        ]),
        _box('Thể thức', [
          for (final f in fmts)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(f.$2),
              subtitle: f.$3.isEmpty ? null : Text(f.$3),
              value: s.fmt[f.$1] ?? true,
              onChanged: edit
                  ? (v) => c.act((e) {
                        e.setFormat(f.$1, v ?? false);
                        return null;
                      })
                  : null,
            ),
          _hint('Nếu hết phương án đúng thể thức, app nới điều kiện này và ghi chú trên $unit.'),
        ]),
        _box('Ghép đội', [
          if (edit) ...[
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('ra-$_ra-${names.length}'),
                  initialValue: names.contains(_ra) ? _ra : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Người 1'),
                  items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
                  onChanged: (v) => setState(() => _ra = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('rb-$_rb-${names.length}'),
                  initialValue: names.contains(_rb) ? _rb : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Người 2'),
                  items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
                  onChanged: (v) => setState(() => _rb = v),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _rt,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Loại'),
                  items: const [
                    DropdownMenuItem(value: 'team', child: Text('Không cùng đội')),
                    DropdownMenuItem(value: 'opp', child: Text('Không đối đầu')),
                  ],
                  onChanged: (v) => setState(() => _rt = v ?? 'team'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<bool>(
                  initialValue: _rh,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Mức'),
                  items: const [
                    DropdownMenuItem(value: true, child: Text('Bắt buộc')),
                    DropdownMenuItem(value: false, child: Text('Ưu tiên')),
                  ],
                  onChanged: (v) => setState(() => _rh = v ?? true),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                if (c.act((e) => e.addRule(_ra ?? '', _rb ?? '', _rt, _rh)) == null) {
                  setState(() {
                    _ra = null;
                    _rb = null;
                  });
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Thêm điều kiện'),
            ),
          ],
          if (s.rules.isEmpty) _hint('Chưa có điều kiện nào.'),
          for (final r in s.rules)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${r.a} ${r.type == 'team' ? 'không cùng đội với' : 'không đối đầu với'} ${r.b}'),
              subtitle: Text(r.hard ? 'Bắt buộc' : 'Ưu tiên'),
              trailing: edit
                  ? IconButton(
                      tooltip: 'Xóa điều kiện',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => c.act((e) {
                        e.removeRule(r.id);
                        return null;
                      }),
                    )
                  : null,
            ),
          _hint('Bắt buộc: tuyệt đối không vi phạm. Ưu tiên: hạn chế tối đa nhưng được linh hoạt khi hết phương án, để app không bị bế tắc. '
              'Lặp đồng đội và lặp đối thủ luôn được hạn chế tự động.'),
        ]),
        _box('Cách app chọn trận', [
          const Text('1. Không vi phạm điều kiện bắt buộc, không xếp người đang ở sân khác.\n'
              '2. Luân phiên: ai nghỉ đủ số trận được vào, ai đánh liền đủ số trận được nghỉ.\n'
              '3. Cân bằng số trận so với mục tiêu tính theo thời gian có mặt.\n'
              '4. Cân bằng thời gian chờ: chờ lâu hơn được ưu tiên.\n'
              '5. Hạn chế lặp đồng đội, rồi lặp đối thủ.\n'
              '6. Thể thức và giới tính theo thiết lập ở trên.'),
          _hint(s.k <= 2
              ? 'Mỗi lần lập trận, app duyệt toàn bộ các nhóm ${2 * s.k} người trong nhóm ưu tiên và mọi cách chia đội, rồi chọn phương án điểm cao nhất. Không random.'
              : 'Với đội ${s.k} người, app chọn ${2 * s.k} người ưu tiên nhất, thử mọi cách chia hai đội, rồi đổi lần lượt với người ở hàng chờ cho tới khi không tìm được phương án tốt hơn. Không random.'),
        ]),
        if (edit)
          _box('Buổi mới', [
            _hint('Xóa người chơi, trận và thống kê của buổi này. Giữ danh sách quen, điều kiện và cài đặt.'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              onPressed: () async {
                final ok = await confirm(context, 'Bắt đầu buổi mới?', 'Người chơi, trận và thống kê của buổi này sẽ bị xóa.', ok: 'Buổi mới', danger: true);
                if (ok) {
                  c.act((e) {
                    e.newSession();
                    return null;
                  });
                  c.toast('Buổi mới đã sẵn sàng — thêm người chơi');
                }
              },
              icon: const Icon(Icons.restart_alt),
              label: const Text('Bắt đầu buổi mới'),
            ),
          ]),
      ],
    );
  }
}
