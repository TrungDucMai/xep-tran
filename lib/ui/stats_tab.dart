import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine.dart';
import '../store.dart';
import 'common.dart';

class StatsTab extends StatelessWidget {
  const StatsTab({super.key, required this.ctrl});
  final AppController ctrl;

  @override
  Widget build(BuildContext context) {
    final s = ctrl.s;
    final e = ctrl.engine;
    final cs = Theme.of(context).colorScheme;
    final m = e.metrics();
    final rows = e.ranked();
    final join = s.k >= 3 ? ', ' : ' + ';

    DataCell cell(String v) => DataCell(Text(v));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('Bảng xếp hạng', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text(
          '${s.hist.length} trận đã xong · xếp theo ${s.draw ? 'điểm (thắng 3, hòa 1)' : 'số trận thắng'}, rồi hiệu số. '
          '“Mục tiêu” là số trận công bằng theo thời gian có mặt.',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        if (rows.isEmpty)
          const EmptyState(icon: Icons.leaderboard_outlined, title: 'Chưa có số liệu', text: 'Thêm người chơi và bắt đầu trận để xem bảng xếp hạng.')
        else ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                horizontalMargin: 12,
                columns: [
                  const DataColumn(label: Text('#'), numeric: true),
                  const DataColumn(label: Text('Người chơi')),
                  const DataColumn(label: Text('Trận'), numeric: true),
                  const DataColumn(label: Text('Mục tiêu'), numeric: true),
                  const DataColumn(label: Text('Thắng'), numeric: true),
                  if (s.draw) const DataColumn(label: Text('Hòa'), numeric: true),
                  const DataColumn(label: Text('Thua'), numeric: true),
                  const DataColumn(label: Text('Ghi'), numeric: true),
                  const DataColumn(label: Text('Bị ghi'), numeric: true),
                  const DataColumn(label: Text('Hiệu số'), numeric: true),
                ],
                rows: [
                  for (var i = 0; i < rows.length; i++)
                    DataRow(cells: [
                      cell('${i + 1}'),
                      DataCell(Text(rows[i].name, style: const TextStyle(fontWeight: FontWeight.w700))),
                      cell('${rows[i].played}'),
                      cell(s.startAt != null ? m[rows[i].id]!.exp.toStringAsFixed(1) : '–'),
                      cell('${rows[i].w}'),
                      if (s.draw) cell('${rows[i].d}'),
                      cell('${rows[i].l}'),
                      cell('${rows[i].pf}'),
                      cell('${rows[i].pa}'),
                      cell('${rows[i].pf - rows[i].pa > 0 ? '+' : ''}${rows[i].pf - rows[i].pa}'),
                    ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () async {
                final txt = '${s.sportName} — bảng xếp hạng\n${[
                  for (var i = 0; i < rows.length; i++)
                    '${i + 1}. ${rows[i].name}: ${rows[i].played} trận, ${rows[i].w} thắng '
                        '${s.draw ? '${rows[i].d} hòa ' : ''}${rows[i].l} thua, hiệu số '
                        '${rows[i].pf - rows[i].pa >= 0 ? '+' : ''}${rows[i].pf - rows[i].pa}',
                ].join('\n')}';
                await Clipboard.setData(ClipboardData(text: txt));
                ctrl.toast('Đã sao chép bảng xếp hạng');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Sao chép bảng xếp hạng'),
            ),
          ),
        ],
        const SectionTitle('Lịch sử trận'),
        if (s.hist.isEmpty)
          const EmptyState(icon: Icons.history, title: 'Chưa có trận nào kết thúc', text: 'Kết quả hiện ở đây ngay sau khi nhập điểm.'),
        for (var i = 0; i < s.hist.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _HistoryCard(ctrl: ctrl, h: s.hist[i], first: i == 0, join: join),
          ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.ctrl, required this.h, required this.first, required this.join});
  final AppController ctrl;
  final HistoryEntry h;
  final bool first;
  final String join;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = ctrl.s;
    final wa = h.s[0] > h.s[1], wb = h.s[1] > h.s[0];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text('Trận ${pad2(h.no)} · ${s.unit} ${h.court} · ${hm(h.end)}', style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            const Spacer(),
            if (first && ctrl.canEdit)
              TextButton.icon(
                onPressed: () async {
                  final ok = await confirm(context, 'Hoàn tác trận ${pad2(h.no)}?', 'Kết quả và thống kê của trận này sẽ bị xóa.', ok: 'Hoàn tác', danger: true);
                  if (ok) ctrl.act((e) => e.undo());
                },
                icon: const Icon(Icons.undo, size: 18),
                label: const Text('Hoàn tác'),
              )
            else
              const SizedBox(height: 40),
          ]),
          Row(children: [
            Expanded(child: Text(h.n[0].join(join), style: TextStyle(fontWeight: wa ? FontWeight.w800 : FontWeight.w400))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('${h.s[0]} – ${h.s[1]}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Expanded(
              child: Text(h.n[1].join(join),
                  textAlign: TextAlign.right, style: TextStyle(fontWeight: wb ? FontWeight.w800 : FontWeight.w400)),
            ),
          ]),
        ]),
      ),
    );
  }
}
