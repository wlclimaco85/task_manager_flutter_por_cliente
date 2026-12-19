import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/pecuaria_service.dart';
import 'package:task_manager_flutter/widgets/pecuaria/grade_sistema.dart';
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
  GradeSistema grade(WidgetTester tester) => tester.widget<GradeSistema>(find.byType(GradeSistema));

  testWidgets('locais e animais usam a grade do sistema, com cadastro e edicao', (tester) async {
    await _abrir(tester, PecuariaScreen.rebanho(servico: _Falso()), 'Locais');
    expect(grade(tester).caminho, 'rebanho/locais');
    expect(grade(tester).somenteLeitura, isFalse);
    expect(grade(tester).campos.map((c) => c.chave), containsAll(['codigo', 'descricao']));
    // o cadastro e o aviso de campo obrigatorio vem do popup padrao do sistema
    expect(grade(tester).campos.where((c) => c.obrigatorio).map((c) => c.chave), containsAll(['codigo', 'descricao']));
    expect(find.byKey(const Key('pecuaria-novo-rebanho/locais')), findsNothing);

    await tester.ensureVisible(find.widgetWithText(Tab, 'Animais'));
    await tester.tap(find.widgetWithText(Tab, 'Animais'));
    await tester.pumpAndSettle();
    expect(grade(tester).caminho, 'rebanho/animais');
  });

  testWidgets('movimentos: saldo, grade so de leitura e estorno escondido para NF-e', (tester) async {
    await _abrir(tester, PecuariaScreen.rebanho(servico: _Falso()), 'Movimentos');
    expect(find.text('Garrote: 12 cab.'), findsOneWidget);
    expect(find.text('Nascimento'), findsOneWidget);
    expect(grade(tester).caminho, 'rebanho/movimentos');
    expect(grade(tester).somenteLeitura, isTrue);
    final acoes = grade(tester).acoes!();
    expect(acoes.map((a) => a.label), containsAll(['Brincos / GTA', 'Estornar']));
    final doNfe = {'id': 3, 'tipo': 'COMPRA', 'origem': 'NFE'};
    final estornar = acoes.firstWhere((a) => a.label == 'Estornar');
    expect(estornar.isVisible!(doNfe), isFalse);
    expect(estornar.isVisible!({'id': 4, 'tipo': 'AJUSTE_ENTRADA'}), isTrue);
  });

  testWidgets('morte exige o motivo', (tester) async {
    final servico = _Falso();
    await _abrir(tester, PecuariaScreen.rebanho(servico: servico), 'Movimentos');
    await tester.tap(find.text('Morte'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Motivo da morte'), findsOneWidget);
    await tester.tap(find.text('SALVAR'));
    await tester.pumpAndSettle();
    expect(find.byType(FormularioPecuaria), findsOneWidget);
    expect(servico.salvos, isEmpty);
    expect(servico.acoes, isEmpty);
  });
}
