import 'package:flutter/material.dart';

import '../engine.dart';
import '../store.dart';
import 'common.dart';
import 'court_view.dart';
import 'score_sheet.dart';

class CourtsTab extends StatelessWidget {
  const CourtsTab({super.key, required this.ctrl, required this.goPlayers});
  final AppController ctrl;
  final VoidCallback goPlayers;

  @override
  Widget build(BuildContext context) {
    final s = ctrl.s;
    final e = ctrl.engine;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    if (ctrl.joining) {
      return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 12), Text('Đang vào phòng…')]));
    }
    final m = e.metrics();
    final busy = e.busy(-1);
    final present = s.players.where((p) => p.st == 'in').toList();
    final queue = present.where((p) => !busy.containsKey(p.id) && !e.capped(p)).toList()..sort((x, y) => e.prio(m, y).compareTo(e.prio(m, x)));
    final full = present.where((p) => !busy.containsKey(p.id) && e.capped(p)).toList();
    final waiting = s.players.where((p) => p.st == 'wait').toList();
    final resting = s.players.where((p) => p.st == 'rest').toList();
    final unit = s.unit.toLowerCase();

    String tag(Player p) {
      final x = m[p.id]!;
      final d = s.startAt == null
          ? 'sẵn sàng'
          : e.mustPlay(p)
              ? 'đã nghỉ ${p.sat} trận — vào trận tới'
              : e.tired(p)
                  ? 'đã đánh ${p.streak} trận liền — nghỉ 1 trận'
                  : x.def >= .5
                      ? 'thiếu ${x.def.toStringAsFixed(1)} trận'
                      : x.def <= -.5
                          ? 'dư ${(-x.def).toStringAsFixed(1)} trận'
                          : 'đủ trận';
      return '${p.played} trận · chờ ${x.wait.floor()}′ · $d';
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('Trận tiếp theo', style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text('${present.length} có mặt · ${queue.length} đang chờ · ${waiting.length} chưa đến',
            style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 14),
        if (s.sample)
          Card.filled(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Dữ liệu mẫu: 8 người, Vy và Hiền chưa đến, Vương–Linh và Béo–Bốp không đứng cùng đội. '
                  'Vào Điều kiện → Buổi mới để bắt đầu buổi thật.'),
            ),
          ),
        if (s.players.isEmpty)
          EmptyState(
            icon: Icons.sports_tennis,
            title: 'Chưa có người chơi',
            text: 'Thêm người có mặt, app sẽ tự đề xuất trận đầu tiên.',
            action: ctrl.canEdit
                ? FilledButton.icon(onPressed: goPlayers, icon: const Icon(Icons.person_add_alt), label: const Text('Thêm người chơi'))
                : null,
          )
        else ...[
          for (var i = 0; i < s.court.length; i++) ...[
            const SizedBox(height: 12),
            CourtCard(ctrl: ctrl, ci: i, m: m),
          ],
          if (ctrl.canEdit) ...[
            const SizedBox(height: 12),
            Row(children: [
              if (s.courts < 4)
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () {
                      final target = s.courts + 1; // số sân muốn có, để bấm cùng lúc ở hai máy không thành 2 sân thừa
                      ctrl.act((e) => e.changeCourts(target - e.s.courts));
                    },
                    icon: const Icon(Icons.add),
                    label: Text('Thêm $unit ${s.courts + 1}'),
                  ),
                ),
              if (s.courts > 1 && s.court.length >= s.courts && s.court[s.courts - 1].st != 'play')
                IconButton(
                  tooltip: 'Bỏ $unit ${s.courts}',
                  onPressed: () {
                    final target = s.courts - 1;
                    ctrl.act((e) => e.changeCourts(target - e.s.courts));
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
            ]),
          ],
          const SectionTitle('Hàng chờ'),
          if (queue.isEmpty)
            Text('Không ai phải chờ — mọi người có mặt đều đã có trận.', style: TextStyle(color: cs.onSurfaceVariant))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in queue)
                Card.outlined(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(tag(p), style: TextStyle(fontSize: 13, color: e.mustPlay(p) ? cs.error : cs.onSurfaceVariant)),
                    ]),
                  ),
                ),
            ]),
          if (full.isNotEmpty) ...[
            const SectionTitle('Đã đủ số trận'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in full) Chip(label: Text('${p.name} · ${p.played}/${e.capOf(p)} trận')),
            ]),
          ],
          if (waiting.isNotEmpty) ...[
            const SectionTitle('Chưa đến'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in waiting)
                ActionChip(
                  label: Text('${p.name} · đã đến'),
                  onPressed: ctrl.canEdit ? () => ctrl.act((e) => e.setStatus(p.id, 'in')) : null,
                ),
            ]),
          ],
          if (resting.isNotEmpty) ...[
            const SectionTitle('Đang nghỉ'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in resting)
                ActionChip(
                  label: Text('${p.name} · quay lại'),
                  onPressed: ctrl.canEdit ? () => ctrl.act((e) => e.setStatus(p.id, 'in')) : null,
                ),
            ]),
          ],
        ],
      ],
    );
  }
}

class CourtCard extends StatelessWidget {
  const CourtCard({super.key, required this.ctrl, required this.ci, required this.m});
  final AppController ctrl;
  final int ci;
  final Map<String, Metric> m;

  /// Chọn người vào thay [outId] ở trận sắp tới.
  Future<void> _pick(BuildContext context, String outId) async {
    final s = ctrl.s;
    final e = ctrl.engine;
    final c = s.court[ci];
    final key = c.key;
    final side = c.t![0].contains(outId) ? 0 : 1;
    final busy = e.busy(-1);
    final free = s.players.where((p) => p.st == 'in' && !busy.containsKey(p.id)).toList()
      ..sort((x, y) {
        final cx = e.capped(x) ? 1 : 0, cy = e.capped(y) ? 1 : 0;
        return cx != cy ? cx - cy : e.prio(m, y).compareTo(e.prio(m, x));
      });
    final inId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        ListTile row(Player p, String note) => ListTile(
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${p.g == 'M' ? 'Nam' : 'Nữ'} · ${p.played} trận'),
              trailing: Text(note),
              onTap: () => Navigator.pop(ctx, p.id),
            );
        String note(Player p) => e.capped(p)
            ? 'Đủ trận'
            : e.mustPlay(p)
                ? 'Tới lượt'
                : e.tired(p)
                    ? 'Vừa đánh'
                    : s.startAt == null
                        ? 'Sẵn sàng'
                        : 'Chờ ${p.sat} trận';
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          children: [
            ListTile(
              title: Text('Đổi ${e.player(outId)?.name ?? ''}', style: Theme.of(ctx).textTheme.titleLarge),
              subtitle: Text('${s.unit} ${ci + 1} · chọn người vào thay'),
            ),
            if (free.isEmpty) const ListTile(title: Text('Không có ai đang chờ.')),
            for (final p in free) row(p, note(p)),
            for (final id in c.t![1 - side])
              if (e.player(id) != null) row(e.player(id)!, 'Đối thủ'),
            for (final (i, d) in s.court.indexed)
              if (i != ci && d.st == 'prop' && d.t != null)
                for (final id in d.t!.expand((tm) => tm))
                  if (e.player(id) != null) row(e.player(id)!, '${s.unit} ${i + 1}'),
          ],
        );
      },
    );
    if (inId != null) ctrl.act((e) => e.replaceIfCurrent(ci, key, outId, inId));
  }

  @override
  Widget build(BuildContext context) {
    final s = ctrl.s;
    final e = ctrl.engine;
    final c = s.court[ci];
    final cs = Theme.of(context).colorScheme;
    final label = c.st == 'play' ? 'Đang thi đấu' : (c.st == 'prop' ? 'Chờ xác nhận' : 'Trống');
    final chipColor = c.st == 'play' ? Color(s.sportInfo.ball) : (c.st == 'prop' ? cs.primaryContainer : cs.surfaceContainerHighest);
    final names = c.t?.map((tm) => tm.map((id) => e.player(id)?.name ?? '?').toList()).toList();
    final why = c.st == 'prop' && c.manual ? ['Bạn tự chọn', ...e.manualNotes(c)].join(' · ') : e.reason(ci, m);

    final buttons = <Widget>[];
    if (ctrl.canEdit) {
      if (c.st == 'prop') {
        buttons.add(FilledButton.icon(
          onPressed: () {
            final key = c.key;
            ctrl.act((e) => e.startIfCurrent(ci, key));
          },
          icon: const Icon(Icons.play_arrow),
          label: const Text('Bắt đầu'),
        ));
        buttons.add(OutlinedButton.icon(
          onPressed: () {
            final key = c.key;
            ctrl.act((e) => e.swapIfCurrent(ci, key));
          },
          icon: const Icon(Icons.shuffle),
          label: const Text('Đổi đề xuất'),
        ));
      } else if (c.st == 'play') {
        buttons.add(FilledButton.tonalIcon(
          onPressed: () => showScoreSheet(context, ctrl, ci),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Kết thúc · nhập điểm'),
        ));
        buttons.add(TextButton.icon(
          onPressed: () async {
            final no = c.no;
            final ok = await confirm(context, 'Hủy trận?', 'Trận này sẽ không được tính, người chơi quay lại hàng chờ.', ok: 'Hủy trận', danger: true);
            if (ok) ctrl.act((e) => e.cancelIfCurrent(ci, no));
          },
          icon: const Icon(Icons.close),
          label: const Text('Hủy trận'),
          style: TextButton.styleFrom(foregroundColor: cs.error),
        ));
      } else {
        buttons.add(OutlinedButton.icon(
          onPressed: () => ctrl.act((e) {
            e.propose(ci);
            return null;
          }),
          icon: const Icon(Icons.shuffle),
          label: const Text('Tìm trận'),
        ));
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Text('${s.unit} ${ci + 1}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: chipColor, borderRadius: BorderRadius.circular(99)),
                child: Text(label, style: TextStyle(fontSize: 13, color: c.st == 'play' ? Colors.black87 : cs.onSurface)),
              ),
              const Spacer(),
              if (c.st == 'play') ...[
                const Icon(Icons.timer_outlined, size: 18),
                const SizedBox(width: 4),
                Text('Trận ${pad2(c.no)} · ${minsSince(c.startAt)}′', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ]),
            const SizedBox(height: 10),
            CourtView(
              sport: s.sportInfo,
              teamSize: s.k,
              teams: names,
              message: c.msg.isEmpty ? '${s.unit} trống' : c.msg,
              onTapName: ctrl.canEdit && c.st == 'prop' ? (tm, i) => _pick(context, c.t![tm][i]) : null,
            ),
            if (why.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(why, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ],
            if (buttons.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: buttons),
            ],
          ],
        ),
      ),
    );
  }
}
