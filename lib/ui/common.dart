import 'package:flutter/material.dart';

import '../engine.dart';
import '../store.dart';

String hm(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${pad2(d.hour)}:${pad2(d.minute)}';
}

String minsSince(int? ms) => ms == null ? '0' : ((nowMs() - ms) ~/ 60000).toString();

Future<bool> confirm(BuildContext context, String title, String message,
    {String ok = 'Đồng ý', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> askName(BuildContext context, {String initial = '', String? code}) => showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _NameDialog(initial: initial, code: code),
    );

/// Bắt buộc có tên trước khi tạo hoặc vào phòng.
Future<bool> ensureName(BuildContext context, AppController c, {String? code}) async {
  if (c.me.isNotEmpty) return true;
  final n = await askName(context, code: code);
  if (n == null) return false;
  c.setMe(n);
  return true;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial, this.code});
  final String initial;
  final String? code;
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);
  String? _err;

  void _submit() {
    final v = _c.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (v.length < 2) {
      setState(() => _err = 'Nhập tên ít nhất 2 ký tự');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Bạn tên gì?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.code != null ? 'Bạn sắp vào phòng ${widget.code}. ' : ''}'
            'Tên này hiện cho mọi người trong phòng, để biết ai đang online và ai vừa cập nhật.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _c,
            autofocus: true,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Tên của bạn', errorText: _err),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        FilledButton(onPressed: _submit, child: const Text('Tiếp tục')),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title, text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 56, color: cs.primary),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// Ô bấm − số + dùng cho các cài đặt dạng số.
class Stepper2 extends StatelessWidget {
  const Stepper2({super.key, required this.value, required this.onChanged, this.label, this.enabled = true, this.zeroLabel});
  final int value;
  final void Function(int delta) onChanged;
  final String? label;
  final String? zeroLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(onPressed: enabled ? () => onChanged(-1) : null, icon: const Icon(Icons.remove), tooltip: 'Giảm'),
        SizedBox(
          width: 56,
          child: Text(
            value == 0 && zeroLabel != null ? zeroLabel! : '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton.outlined(onPressed: enabled ? () => onChanged(1) : null, icon: const Icon(Icons.add), tooltip: 'Tăng'),
      ],
    );
  }
}
