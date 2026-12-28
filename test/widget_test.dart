import 'package:flutter_test/flutter_test.dart';
import 'package:lionia_mobile/main.dart';
import 'package:lionia_mobile/state/lionia_state.dart';

void main() {
  testWidgets('LioniaMobileApp renders AuthScreen when logged out', (tester) async {
    final state = LioniaState();
    await tester.pumpWidget(LioniaMobileApp(state: state));
    expect(find.text('LIONIA'), findsOneWidget);
  });
}
