import 'package:flutter_test/flutter_test.dart';
import 'package:kalma/main.dart';

void main() {
  testWidgets('Kalma app loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const KalmaApp());

    expect(find.byType(KalmaApp), findsOneWidget);
  });
}
