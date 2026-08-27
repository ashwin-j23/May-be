import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('placeholder integration driver', (WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    expect(find.byType(SizedBox), findsOneWidget);
  });
}
