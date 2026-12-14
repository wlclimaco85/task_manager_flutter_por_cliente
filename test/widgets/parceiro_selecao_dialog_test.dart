import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/parceiro_acesso_model.dart';
import 'package:task_manager_flutter/widgets/parceiro_selecao_dialog.dart';

const _grupo = [
  ParceiroAcesso(parceiroId: 1, nome: 'MATRIZ', tipoEstabelecimento: 'MATRIZ', ativo: true),
  ParceiroAcesso(parceiroId: 2, nome: 'FILIAL', tipoEstabelecimento: 'FILIAL'),
];

Future<bool?> _abrir(WidgetTester tester,
    {required Future<List<ParceiroAcesso>> Function() carregar,
    required Future<bool> Function(int) trocar}) async {
  bool? resultado;
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async => resultado = await mostrarSelecaoParceiro(
              context,
              obrigatorio: true,
              carregar: carregar,
              trocar: trocar),
          child: const Text('abrir'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return resultado;
}

void main() {
  testWidgets('com mais de um parceiro mostra o popup e troca para a filial', (tester) async {
    int? trocado;
    await _abrir(tester, carregar: () async => _grupo, trocar: (id) async {
      trocado = id;
      return true;
    });
    expect(find.text('MATRIZ'), findsOneWidget);
    expect(find.text('FILIAL'), findsOneWidget);

    await tester.tap(find.byKey(const Key('parceiro-selecao-2')));
    await tester.pumpAndSettle();

    expect(trocado, 2);
    expect(find.text('FILIAL'), findsNothing);
  });

  testWidgets('com um unico parceiro nao abre popup', (tester) async {
    await _abrir(tester,
        carregar: () async => [_grupo.first], trocar: (_) async => true);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('falha na troca mantem o popup com erro', (tester) async {
    await _abrir(tester, carregar: () async => _grupo, trocar: (_) async => false);
    await tester.tap(find.byKey(const Key('parceiro-selecao-2')));
    await tester.pumpAndSettle();
    expect(find.text('Nao foi possivel trocar o parceiro.'), findsOneWidget);
  });
}
