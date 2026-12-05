import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/main.dart';

void main() {
  testWidgets('the scaffold opens on the Quran app title', (tester) async {
    await tester.pumpWidget(const QuranApp());
    expect(find.text('نور القرآن'), findsOneWidget);
  });
}
