import 'dart:async';

import 'package:flutter/material.dart';

import '../store.dart';
import 'common.dart';
import 'courts_tab.dart';
import 'players_tab.dart';
import 'settings_tab.dart';
import 'stats_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.ctrl});
  final AppController ctrl;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  Timer? _timer;
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => widget.ctrl.tick());
    _sub = widget.ctrl.messages.listen((m) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
    });
    // Mở app bằng link phòng (web) hoặc còn phòng cũ: hỏi tên nếu cần rồi vào phòng.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final code = widget.ctrl.pendingCode;
      widget.ctrl.pendingCode = null;
      if (code == null || !mounted) return;
      if (await ensureName(context, widget.ctrl, code: code)) {
        await widget.ctrl.joinRoom(code);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.s;
        final t = DateTime.now().millisecondsSinceEpoch;
        final started = s.startAt;
        final meta = [
          started == null ? 'Chưa bắt đầu' : 'Bắt đầu ${hm(started)} · ${(t - started) ~/ 3600000}h${((t - started) ~/ 60000 % 60).toString().padLeft(2, '0')}′',
          '${s.players.where((p) => p.st == 'in').length} có mặt',
          '${s.hist.length} trận',
        ].join(' · ');
        final sync = c.syncLabel;
        final cs = Theme.of(context).colorScheme;

        final body = switch (_tab) {
          1 => PlayersTab(ctrl: c),
          2 => StatsTab(ctrl: c),
          3 => SettingsTab(ctrl: c),
          _ => CourtsTab(ctrl: c, goPlayers: () => setState(() => _tab = 1)),
        };

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Color(s.sportInfo.court),
            foregroundColor: Colors.white,
            titleSpacing: 16,
            title: Row(children: [
              const Text('Xếp Trận', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              Flexible(
                child: ActionChip(
                  label: Text('${s.sportName} · ${s.k} đấu ${s.k}', overflow: TextOverflow.ellipsis),
                  labelStyle: const TextStyle(color: Colors.white, fontSize: 13),
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  onPressed: () => setState(() => _tab = 3),
                ),
              ),
            ]),
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(sync.isEmpty ? 26 : 44),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(meta, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  if (sync.isNotEmpty)
                    Text(sync,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.sync == 'err' ? const Color(0xFFFFC2B8) : Colors.white70, fontSize: 13)),
                ]),
              ),
            ),
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: KeyedSubtree(key: ValueKey(_tab), child: body),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            indicatorColor: cs.primaryContainer,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'Sân'),
              NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group), label: 'Người chơi'),
              NavigationDestination(icon: Icon(Icons.leaderboard_outlined), selectedIcon: Icon(Icons.leaderboard), label: 'Thống kê'),
              NavigationDestination(icon: Icon(Icons.tune), label: 'Điều kiện'),
            ],
          ),
        );
      },
    );
  }
}
