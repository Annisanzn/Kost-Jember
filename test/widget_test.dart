import 'package:flutter_test/flutter_test.dart';
import 'package:kos_jember/main.dart';

void main() {
  testWidgets('KosJember app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const KosJemberApp());
  });
}
