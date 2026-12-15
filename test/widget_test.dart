import 'package:campus_lost/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CampusLostApp menampilkan layar fondasi T00', (tester) async {
    await tester.pumpWidget(const CampusLostApp());

    expect(find.text('CampusLost'), findsOneWidget);
    expect(find.text('Fondasi T00 Siap Digunakan'), findsOneWidget);
    expect(find.text('Putu Evan Jagadish Satriana'), findsOneWidget);
  });
}
