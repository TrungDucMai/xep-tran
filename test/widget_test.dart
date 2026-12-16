// Giữ file này để lệnh `flutter create .` không tạo test mẫu (test mẫu sẽ lỗi vì app không có bộ đếm).
import 'package:flutter_test/flutter_test.dart';
import 'package:xep_tran/engine.dart';

void main() {
  test('dữ liệu mẫu có 8 người, 6 người có mặt', () {
    final s = SessionState.sample(nowMs());
    expect(s.players.length, 8);
    expect(s.players.where((p) => p.st == 'in').length, 6);
  });
}
