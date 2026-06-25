import 'package:agrisense_mobile_clean/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('startup screen displays AgriPilot brand', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AgriPilotApp());
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('AgriPilot'), findsOneWidget);
    expect(
      find.text('Pilotez votre exploitation,\nmaîtrisez votre rentabilité'),
      findsOneWidget,
    );
    expect(find.text('Commencez !'), findsOneWidget);
  });
}
