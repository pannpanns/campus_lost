import 'package:campus_lost/app.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_provider_test.dart';

void main() {
  testWidgets('CampusLostApp menampilkan Layar 01 (Masuk) saat belum login', (
    tester,
  ) async {
    await tester.pumpWidget(
      CampusLostApp(authRepository: FakeAuthRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang!'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Belum punya akun? Daftar'), findsOneWidget);
  });
}
