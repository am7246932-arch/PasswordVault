import 'package:flutter_test/flutter_test.dart';
import 'package:password_vault/main.dart';

void main() {
  testWidgets('Password Vault lock screen renders', (tester) async {
    await tester.pumpWidget(const PasswordVaultApp());
    await tester.pumpAndSettle();
    expect(find.text('Password Vault'), findsOneWidget);
  });
}
