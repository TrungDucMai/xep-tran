import 'package:flutter/material.dart';

import '../engine.dart';

/// Vẽ mặt sân theo môn: lưới (pickleball, cầu lông...), bàn (bóng bàn), sân cỏ (bóng đá).
class CourtPainter extends CustomPainter {
  CourtPainter(this.sport);
  final Sport sport;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(outer, Paint()..color = Color(sport.surround));
    final r = Rect.fromLTRB(10, 10, size.width - 10, size.height - 10);
    canvas.drawRect(r, Paint()..color = Color(sport.court));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final cx = r.center.dx;
    if (sport.style == 'net') {
      final k = (cx - r.left) * 0.32; // vùng gần lưới (kitchen / vạch giao cầu)
      canvas.drawRect(Rect.fromLTRB(cx - k, r.top, cx + k, r.bottom), Paint()..color = Colors.white.withValues(alpha: 0.07));
      canvas.drawLine(Offset(cx - k, r.top), Offset(cx - k, r.bottom), line);
      canvas.drawLine(Offset(cx + k, r.top), Offset(cx + k, r.bottom), line);
      canvas.drawLine(Offset(r.left, r.center.dy), Offset(cx - k, r.center.dy), line);
      canvas.drawLine(Offset(cx + k, r.center.dy), Offset(r.right, r.center.dy), line);
    } else if (sport.style == 'table') {
      canvas.drawLine(Offset(r.left, r.center.dy), Offset(r.right, r.center.dy), line);
    } else if (sport.style == 'field') {
      canvas.drawCircle(r.center, r.height * 0.22, line);
    }
    canvas.drawRect(r, line..strokeWidth = 3);
    final net = Paint()
      ..color = Colors.white
      ..strokeWidth = 4;
    final field = sport.style == 'field';
    canvas.drawLine(Offset(cx, field ? r.top : 4), Offset(cx, field ? r.bottom : size.height - 4), net);
  }

  @override
  bool shouldRepaint(CourtPainter oldDelegate) => oldDelegate.sport != sport;
}

class NamePill extends StatelessWidget {
  const NamePill(this.text, {super.key, this.color, this.small = false});
  final String text;
  final Color? color;
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 7 : 9, vertical: small ? 3 : 5),
        decoration: BoxDecoration(
          color: color ?? const Color(0x8C061424),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: small ? 13 : 15),
        ),
      );
}

/// Mặt sân kèm tên hai đội. teams == null thì hiện thông báo ở giữa.
class CourtView extends StatelessWidget {
  const CourtView({super.key, required this.sport, required this.teamSize, this.teams, this.message = '', this.onTapName});
  final Sport sport;
  final int teamSize;
  final List<List<String>>? teams;
  final String message;

  /// Chạm vào tên (đội 0/1, vị trí trong đội). null = không đổi được.
  final void Function(int team, int index)? onTapName;

  Widget _pill(String n, int team, int i, bool many) {
    final pill = NamePill(n, small: many);
    final tap = onTapName;
    if (tap == null) return pill;
    return Semantics(
      button: true,
      label: 'Đổi $n lấy người khác',
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => tap(team, i), child: pill),
    );
  }

  Widget _team(List<String> names, bool left) {
    final many = teamSize >= 3;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: left ? Alignment.centerLeft : Alignment.centerRight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          NamePill(left ? 'XANH' : 'ĐỎ', color: left ? const Color(0xFF1F7FD4) : const Color(0xFFD8432C), small: true),
          for (final (i, n) in names.indexed) ...[SizedBox(height: many ? 4 : 10), _pill(n, left ? 0 : 1, i, many)],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = teams;
    return AspectRatio(
      aspectRatio: teamSize >= 3 ? 1.6 : 2.1,
      child: CustomPaint(
        painter: CourtPainter(sport),
        child: t == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: NamePill(message),
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    Expanded(child: Padding(padding: const EdgeInsets.only(right: 14), child: _team(t[0], true))),
                    Expanded(child: Padding(padding: const EdgeInsets.only(left: 14), child: _team(t[1], false))),
                  ],
                ),
              ),
      ),
    );
  }
}
