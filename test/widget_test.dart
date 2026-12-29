import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lionia_mobile/main.dart';
import 'package:lionia_mobile/screens/focus_screen.dart';
import 'package:lionia_mobile/screens/store_screen.dart';
import 'package:lionia_mobile/state/lionia_state.dart';

void main() {
  testWidgets('LioniaMobileApp renders AuthScreen when logged out', (tester) async {
    final state = LioniaState();
    await tester.pumpWidget(LioniaMobileApp(state: state));
    expect(find.text('LIONIA'), findsOneWidget);
  });

  testWidgets('FocusScreen adjusts minutes by 1 and shows subtle alarm toggle', (tester) async {
    final state = LioniaState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FocusScreen(state: state)),
      ),
    );
    expect(find.text('25 Minutos'), findsWidgets);
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(state.settings.focusMinutes, 26);
    await tester.tap(find.byIcon(Icons.remove).first);
    await tester.pump();
    expect(state.settings.focusMinutes, 25);
    expect(find.text('Som de alarme sutil'), findsOneWidget);
  });

  testWidgets('StoreScreen renders header and button without overflow on narrow screens', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final state = LioniaState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StoreScreen(state: state)),
      ),
    );
    expect(find.text('Loja de Recompensas'), findsOneWidget);
    expect(find.text('+ Nova Recompensa'), findsOneWidget);
  });
}
