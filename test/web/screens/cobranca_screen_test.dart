import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/web/screens/cobranca_screen.dart';

void main() {
  testWidgets('Inadimplencia e Cobranca renderiza sem excecao de layout (TabBar no Row)',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CobrancaScreen())));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Inadimplência e Cobrança'), findsOneWidget);
    expect(find.text('Vencidos'), findsOneWidget);
  });
}
