// Basic smoke test for Drive Guard.

import 'package:flutter_test/flutter_test.dart';
import 'package:drive_guard_ai/main.dart';

void main() {
  testWidgets('Drive Guard app starts successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const DriveGuardApp());
    await tester.pump();
  });
}
