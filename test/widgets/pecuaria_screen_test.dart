import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/pecuaria_service.dart';
import 'package:task_manager_flutter/widgets/pecuaria_screen.dart';

class _Falso extends PecuariaService {
  _Falso({this.erro}) {
    parceiroId = 7;
  }
  final String? erro;
  final salvos = <(String, int?, Map<String, dynamic>)>[];
  final acoes = <String>[];

  @override
  Future<List<Map<String, dynamic>>> listar(String caminho,
          [Map<String, dynamic> parametros = const {}]) async =>
      switch (caminho) {
        'rebanho/locais' => [
            {'id': 1, 'codigo': 'C-01', 'descricao': 'Curral 1'}
          ],
        'rebanho/movimentos' => [
            {'id': 3, 'tipo': 'COMPRA', 'quantidade': 5, 'origem': 'NFE'}
          ],
        'rebanho/saldo' => [
            {'categoriaId': 2, 'nome': 'Garrote', 'cabecas': 12}
          ],
        'confinamento/tratos' => [
            {'id': 9, 'data': '2026-12-16', 'kgPrevisto': 100}
          ],
        'confinamento/resultado' => [
            {'lote': 'L1', 'custoPorArroba': 10}
          ],
        _ => [],
      };

  @override
  Future<String?> salvar(
      String caminho, int? id, Map<String, dynamic> dados) async {
    salvos.add((caminho, id, dados));
    return erro;
  }

  @override
  Future<String?> agir(String caminho,
      {Map<String, dynamic> corpo = const {},
      Map<String, dynamic> parametros = const {},
      bool put = false}) async {
    acoes.add(caminho);
    return null;
  }
}

Future<void> _abrir(WidgetTester tester, Widget tela, String aba) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: tela)));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.widgetWithText(Tab, aba));
  await tester.tap(find.widgetWithText(Tab, aba));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista e insere um local, exigindo os campos', (tester) async {
    final servico = _Falso();
    await _abrir(tester, PecuariaScreen.rebanho(servico: servico), 'Locais');
    expect(find.text('C-01 - Curral 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pecuaria-novo-rebanho/locais')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.salvos, isEmpty);

    await tester.enterText(
        find.byKey(const Key('pecuaria-campo-codigo')), 'C-02');
    await tester.enterText(
        find.byKey(const Key('pecuaria-campo-descricao')), 'Curral 2');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.salvos.single.$1, 'rebanho/locais');
    expect(servico.salvos.single.$3['codigo'], 'C-02');
  });

  testWidgets('erro ao alterar aparece e mantem o formulario', (tester) async {
    final servico = _Falso(erro: 'codigo repetido');
    await _abrir(tester, PecuariaScreen.rebanho(servico: servico), 'Locais');
    await tester.tap(find.text('C-01 - Curral 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.salvos.single.$2, 1);
    expect(find.text('codigo repetido'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('movimento de NF-e mostra saldo e nao oferece estorno',
      (tester) async {
    await _abrir(
        tester, PecuariaScreen.rebanho(servico: _Falso()), 'Movimentos');
    expect(find.text('Garrote: 12 cab.'), findsOneWidget);
    expect(find.text('Nascimento'), findsOneWidget);
    await tester.tap(find.byTooltip('Ações'));
    await tester.pumpAndSettle();
    expect(find.text('Brincos / GTA'), findsOneWidget);
    expect(find.text('Estornar'), findsNothing);
  });

  testWidgets('trato pendente pode ser executado e painel lista o lote',
      (tester) async {
    final servico = _Falso();
    await _abrir(
        tester, PecuariaScreen.confinamento(servico: servico), 'Tratos');
    await tester.tap(find.byTooltip('Ações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Executar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(servico.acoes, ['confinamento/tratos/9/executar']);

    await tester.ensureVisible(find.widgetWithText(Tab, 'Painel'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Painel'));
    await tester.pumpAndSettle();
    expect(find.text('Custo por arroba'), findsOneWidget);
  });

  testWidgets('leite abre todas as abas sem estourar no celular',
      (tester) async {
    await _abrir(
        tester, PecuariaScreen.leite(servico: _Falso()), 'Produção');
    expect(find.textContaining('Importar CSV'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
