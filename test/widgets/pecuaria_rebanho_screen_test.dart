import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/pecuaria_service.dart';
import 'package:task_manager_flutter/widgets/pecuaria_rebanho_screen.dart';

class _Falso extends PecuariaService {
  _Falso({this.erroAoSalvar}) {
    parceiroId = 7;
  }
  final String? erroAoSalvar;
  final salvos = <(String, int?, Map<String, dynamic>)>[];

  @override
  Future<List<Map<String, dynamic>>> listar(String recurso) async =>
      switch (recurso) {
        'locais' => [
            {'id': 1, 'codigo': 'C-01', 'descricao': 'Curral 1'}
          ],
        'saldo' => [
            {'categoriaId': 2, 'nome': 'Garrote', 'cabecas': 12}
          ],
        _ => [],
      };

  @override
  Future<String?> salvar(String recurso, int? id, Map<String, dynamic> dados) async {
    salvos.add((recurso, id, dados));
    return erroAoSalvar;
  }
}

Future<void> _abrirLocais(WidgetTester tester, _Falso servico) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: PecuariaRebanhoScreen(servico: servico))));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Locais'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista, mostra saldo e insere um local', (tester) async {
    final servico = _Falso();
    await _abrirLocais(tester, servico);
    expect(find.text('C-01 - Curral 1'), findsOneWidget);
    expect(find.text('Garrote: 12 cab.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pecuaria-novo-locais')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.salvos, isEmpty, reason: 'campos obrigatorios vazios');

    await tester.enterText(find.byKey(const Key('pecuaria-campo-codigo')), 'C-02');
    await tester.enterText(find.byKey(const Key('pecuaria-campo-descricao')), 'Curral 2');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.salvos.single.$1, 'locais');
    expect(servico.salvos.single.$2, isNull);
    expect(servico.salvos.single.$3['codigo'], 'C-02');
  });

  testWidgets('erro ao alterar aparece e mantem o formulario aberto', (tester) async {
    final servico = _Falso(erroAoSalvar: 'codigo repetido');
    await _abrirLocais(tester, servico);
    await tester.tap(find.text('C-01 - Curral 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.salvos.single.$2, 1);
    expect(find.text('codigo repetido'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
