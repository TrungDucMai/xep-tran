import 'package:flutter/material.dart';

import '../engine.dart';
import '../store.dart';

Future<void> showScoreSheet(BuildContext context, AppController ctrl, int ci) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ScoreSheet(ctrl: ctrl, ci: ci),
    );

class ScoreSheet extends StatefulWidget {
  const ScoreSheet({super.key, required this.ctrl, required this.ci});
  final AppController ctrl;
  final int ci;
  @override
  State<ScoreSheet> createState() => _ScoreSheetState();
}

class _ScoreSheetState extends State<ScoreSheet> {
  final _a = TextEditingController();
  final _b = TextEditingController();

  int? _v(TextEditingController c) => int.tryParse(c.text.trim());

  void _bump(TextEditingController c, int d) {
    final v = ((_v(c) ?? 0) + d).clamp(0, 99);
    setState(() => c.text = '$v');
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    final e = widget.ctrl.engine;
    final c = s.court[widget.ci];
    final t = c.t;
    if (t == null || c.st != 'play') {
      return const Padding(padding: EdgeInsets.all(24), child: Text('Trận này đã kết thúc ở máy khác.'));
    }
    final join = s.k >= 3 ? ', ' : ' + ';
    String names(List<String> ids) => ids.map((id) => e.player(id)?.name ?? '?').join(join);
    final a = _v(_a), b = _v(_b);
    final ok = a != null && b != null && (a != b || s.draw);
    final res = a == null || b == null
        ? 'Nhập điểm hai đội'
        : a == b
            ? (s.draw ? 'Hòa $a – $b' : 'Điểm không được hòa')
            : 'Đội ${a > b ? 'Xanh' : 'Đỏ'} thắng ${a > b ? a : b} – ${a > b ? b : a}';

    Widget team(String label, Color color, List<String> ids, TextEditingController ctl) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(border: Border.all(color: color, width: 2), borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(names(ids), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                TextField(
                  controller: ctl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800),
                  decoration: const InputDecoration(hintText: '0', border: InputBorder.none, filled: true),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    IconButton.outlined(onPressed: () => _bump(ctl, -1), icon: const Icon(Icons.remove), tooltip: 'Trừ một'),
                    IconButton.outlined(onPressed: () => _bump(ctl, 1), icon: const Icon(Icons.add), tooltip: 'Cộng một'),
                    if (s.target > 0)
                      OutlinedButton(onPressed: () => setState(() => ctl.text = '${s.target}'), child: Text('${s.target}')),
                  ],
                ),
              ],
            ),
          ),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${s.unit} ${widget.ci + 1} · Trận số ${pad2(c.no)}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Row(children: [
              team('ĐỘI XANH', const Color(0xFF1F7FD4), t[0], _a),
              const SizedBox(width: 10),
              team('ĐỘI ĐỎ', const Color(0xFFD8432C), t[1], _b),
            ]),
            const SizedBox(height: 14),
            Text(res, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Row(children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
              const Spacer(),
              FilledButton.icon(
                onPressed: ok
                    ? () {
                        final ids = [...t[0], ...t[1]];
                        final no = c.no;
                        final err = widget.ctrl.act((e) => e.finish(widget.ci, a!, b!, no: no));
                        if (err == null) {
                          final full = ids.map(e.player).whereType<Player>().where(e.capped).map((p) => p.name).toList();
                          final next = s.court[widget.ci].st == 'prop'
                              ? '${s.unit} ${widget.ci + 1} đã có đề xuất mới'
                              : '${s.unit} ${widget.ci + 1} chưa đủ người cho trận mới';
                          widget.ctrl.toast('$res. $next${full.isEmpty ? '' : ' · ${full.join(', ')} đã đủ số trận tối đa'}');
                          Navigator.pop(context);
                        }
                      }
                    : null,
                icon: const Icon(Icons.check),
                label: const Text('Lưu & lập trận mới'),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
