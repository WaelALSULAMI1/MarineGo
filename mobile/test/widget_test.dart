import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/main.dart';

void main() {
  testWidgets('MarineGoApp shows the home screen', (tester) async {
    await tester.pumpWidget(const MarineGoApp());

    expect(find.text('MarineGo'), findsOneWidget);
    expect(find.text('Welcome to MarineGo'), findsOneWidget);
  });
}
