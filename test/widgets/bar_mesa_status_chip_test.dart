import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/widgets/bar/bar_mesas_view.dart';
import 'package:task_manager_flutter/widgets/bar/bar_comanda_panel.dart' show barPreparoChip;

void main() {
  testWidgets('status de mesa vira chip com rotulo legivel', (t) async {
    for (final e in {'LIVRE': 'Livre', 'OCUPADA': 'Ocupada', 'CONTA_PEDIDA': 'Conta pedida'}.entries) {
      final w = barMesaStatusChip('status', e.key)!;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: w)));
      expect(find.text(e.value), findsOneWidget);
      expect(find.text(e.key), findsNothing);
    }
  });

  test('ignora outros campos e valores', () {
    expect(barMesaStatusChip('nome', 'LIVRE'), isNull);
    expect(barMesaStatusChip('status', 'ABERTA'), isNull);
    expect(barMesaStatusChip('status', 1), isNull);
  });

  testWidgets('item mostra situacao do preparo legivel', (t) async {
    for (final e in {'PENDENTE': 'Na fila', 'PREPARANDO': 'Em preparo', 'PRONTO': 'Pronto para servir', 'ENTREGUE': 'Entregue'}.entries) {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: barPreparoChip(e.key))));
      expect(find.text(e.value), findsOneWidget);
    }
  });
}
