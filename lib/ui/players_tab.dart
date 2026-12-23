import 'package:flutter/material.dart';

import '../store.dart';
import 'common.dart';

const _statuses = [('wait', 'Chưa đến'), ('in', 'Có mặt'), ('rest', 'Nghỉ'), ('out', 'Về')];

class PlayersTab extends StatefulWidget {
  const PlayersTab({super.key, required this.ctrl});
  final AppController ctrl;
  @override
  State<PlayersTab> createState() => _PlayersTabState();
}

class _PlayersTabState extends State<PlayersTab> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  String _g = 'M';

  void _add() {
    if (widget.ctrl.addPlayer(_name.text, _g) == null) {
      _name.clear();
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final s = ctrl.s;
    final e = ctrl.engine;
    final cs = Theme.of(context).colorScheme;
    final m = e.metrics();
    const order = {'in': 0, 'rest': 1, 'wait': 2, 'out': 3};
    final list = [...s.players]..sort((a, b) => (order[a.st] ?? 9).compareTo(order[b.st] ?? 9));
    final roster = ctrl.roster.where((r) => !s.players.any((p) => p.name == r.n)).toList();
    final inRoom = ctrl.membersNotPlaying;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('Người chơi buổi này', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text('${s.players.length} người · thêm hoặc đổi trạng thái bất cứ lúc nào, kể cả khi đang thi đấu',
            style: TextStyle(color: cs.onSurfaceVariant)),
        if (ctrl.canEdit) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            focusNode: _focus,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Tên người chơi', counterText: ''),
            onSubmitted: (_) => _add(),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'M', label: Text('Nam')), ButtonSegment(value: 'F', label: Text('Nữ'))],
                selected: {_g},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _g = v.first),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(onPressed: _add, icon: const Icon(Icons.person_add_alt), label: const Text('Thêm')),
          ]),
          if (ctrl.room != null) ...[
            const SectionTitle('Người trong phòng'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: s.autoAdd,
              onChanged: ctrl.setAutoAdd,
              title: const Text('Ai vào phòng thì tự thêm vào danh sách chơi'),
            ),
            if (inRoom.isEmpty)
              Text('Mọi người trong phòng đều đã có trong buổi.', style: TextStyle(color: cs.onSurfaceVariant))
            else
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final mb in inRoom) ActionChip(label: Text('+ ${mb.name}'), onPressed: () => ctrl.addMembers([mb])),
                if (inRoom.length > 1)
                  ActionChip(
                    avatar: const Icon(Icons.group_add_outlined, size: 18),
                    label: const Text('Thêm tất cả'),
                    onPressed: () => ctrl.addMembers(inRoom),
                  ),
              ]),
          ],
          if (roster.isNotEmpty) ...[
            const SectionTitle('Danh sách quen'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in roster)
                InputChip(
                  label: Text('+ ${r.n}'),
                  onPressed: () => ctrl.addPlayer(r.n, r.g),
                  onDeleted: () => ctrl.removeFromRoster(r.n),
                  deleteButtonTooltipMessage: 'Bỏ khỏi danh sách quen',
                ),
              if (roster.length > 1)
                ActionChip(
                  avatar: const Icon(Icons.group_add_outlined, size: 18),
                  label: const Text('Thêm tất cả'),
                  onPressed: () {
                    for (final r in roster) {
                      ctrl.addPlayer(r.n, r.g);
                    }
                  },
                ),
            ]),
          ],
        ],
        const SectionTitle('Trong buổi'),
        if (list.isEmpty)
          const EmptyState(icon: Icons.group_outlined, title: 'Chưa có ai trong buổi', text: 'Nhập tên ở trên hoặc chọn từ danh sách quen.'),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Opacity(
              opacity: p.st == 'out' ? 0.6 : 1.0,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        // Bấm để đổi Nam/Nữ
                        onTap: ctrl.canEdit
                            ? () {
                                final id = p.id, g = p.g == 'M' ? 'F' : 'M';
                                ctrl.act((e) {
                                  e.setGender(id, g);
                                  return null;
                                });
                              }
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: p.g == 'M' ? const Color(0xFFDBEAFA) : const Color(0xFFFBE2DC),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(p.g == 'M' ? 'Nam' : 'Nữ',
                              style: TextStyle(fontSize: 12, color: p.g == 'M' ? const Color(0xFF11497F) : const Color(0xFF8A2A17))),
                        ),
                      ),
                      const Spacer(),
                      if (ctrl.canEdit)
                        IconButton(
                          tooltip: 'Xóa ${p.name}',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final ok = await confirm(context, 'Xóa ${p.name}?', 'Người này sẽ bị xóa khỏi buổi chơi.', ok: 'Xóa', danger: true);
                            if (ok) ctrl.act((e) => e.deletePlayer(p.id));
                          },
                        ),
                    ]),
                    const SizedBox(height: 6),
                    SegmentedButton<String>(
                      segments: [for (final st in _statuses) ButtonSegment(value: st.$1, label: Text(st.$2))],
                      selected: {p.st},
                      showSelectedIcon: false,
                      style: const ButtonStyle(visualDensity: VisualDensity.compact),
                      onSelectionChanged: ctrl.canEdit ? (v) => ctrl.act((e) => e.setStatus(p.id, v.first)) : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        p.arr != null ? 'Đến ${hm(p.arr!)}' : 'Chưa đến',
                        '${p.played}${e.capOf(p) > 0 ? '/${e.capOf(p)}' : ''} trận${e.capped(p) ? ' — đã đủ' : ''}',
                        if (s.startAt != null && p.st != 'wait') 'mục tiêu ${m[p.id]!.exp.toStringAsFixed(1)}',
                        if (p.credit > 0) 'đến muộn trong hạn, tính từ đầu buổi',
                        if (e.onCourt(p.id) >= 0) 'đang ở ${s.unit} ${e.onCourt(p.id) + 1}',
                      ].join(' · '),
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Row(children: [
                      Text('Số trận tối đa', style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                      const SizedBox(width: 10),
                      DropdownButton<int>(
                        value: p.cap,
                        isDense: true,
                        items: [
                          DropdownMenuItem(value: 0, child: Text(s.maxMatches > 0 ? 'Theo chung (${s.maxMatches})' : 'Không giới hạn')),
                          for (var n = 1; n <= 30; n++) DropdownMenuItem(value: n, child: Text('$n trận')),
                        ],
                        onChanged: ctrl.canEdit
                            ? (v) => ctrl.act((e) {
                                  e.setCap(p.id, v ?? 0);
                                  return null;
                                })
                            : null,
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
