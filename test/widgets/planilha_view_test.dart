import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/planilha_service.dart';
import 'package:task_manager_flutter/utils/planilha_colaboracao.dart';
import 'package:task_manager_flutter/widgets/planilha_view.dart';

class _Falso extends PlanilhaService {
  PlanilhaDados? salvo;
  String? sql;

  @override
  Future<List<FontePlanilha>> fontes() async => const [FontePlanilha('produto', 'Produtos')];

  @override
  Future<Map<String, String>> campos(String tabela) async => const {'id': 'Código', 'nome': 'Nome do produto'};

  @override
  Future<ConsultaPlanilha> consultar(String consulta) async {
    sql = consulta;
    return const ConsultaPlanilha(['nome'], [
      ['=Café']
    ], false);
  }

  @override
  Future<List<PlanilhaResumo>> listar() async => const [];

  @override
  Future<PlanilhaDados> salvar(PlanilhaDados p) async {
    salvo = p;
    return PlanilhaDados(id: 1, nome: p.nome, celulas: p.celulas);
  }

  // edicao simultanea: [outros] chega na proxima sincronizacao; o que o app manda fica em [enviadas]
  final List<RecebidaPlanilha> outros = [];
  final List<PresentePlanilha> presentes = [];
  final List<OperacaoPlanilha> enviadas = [];
  int _seq = 0;

  SyncPlanilha _sync(List<RecebidaPlanilha> proprias) {
    final ops = [...proprias, ...outros];
    outros.clear();
    return SyncPlanilha(_seq += ops.length, null, ops, List.of(presentes), false);
  }

  @override
  Future<SyncPlanilha> colaboracao(String alvo, int id, int desde, String? celula) async =>
      desde < 0 ? SyncPlanilha(_seq, null, const [], List.of(presentes), false) : _sync(const []);

  @override
  Future<SyncPlanilha> enviarColaboracao(
      String alvo, int id, int desde, String? celula, List<OperacaoPlanilha> ops) async {
    enviadas.addAll(ops);
    return _sync([for (final o in ops) RecebidaPlanilha(0, null, null, o.mapa, o.chave, o.valor)]);
  }
}

void main() {
  Future<void> montar(WidgetTester t, _Falso s, {required bool master}) async {
    t.view.physicalSize = const Size(1400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PlanilhaView(servico: s, podeConsultar: master))));
    await t.pumpAndSettle();
  }

  testWidgets('edicao simultanea: envia o que mudou, recebe o dos outros e mostra quem esta aberto', (t) async {
    final s = _Falso();
    await montar(t, s, master: false);
    await t.enterText(find.byKey(const ValueKey('editor-A1')), 'Data');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1)); // comeca a sincronizar a planilha salva

    s.outros.add(const RecebidaPlanilha(1, 2, 'Maria', 'celula', 'D2', 'Fornecedor'));
    s.presentes.add(const PresentePlanilha(2, 'Maria', 'D2'));
    await t.tap(find.byKey(const ValueKey('B1')));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('editor-B1')), 'Categoria');
    await t.pump(const Duration(seconds: 1));
    await t.pump();

    expect(s.enviadas.map((o) => '${o.chave}=${o.valor}'), contains('B1=Categoria'));
    expect(find.text('Fornecedor'), findsOneWidget);
    expect(find.text('Maria (D2)'), findsOneWidget);
  });

  testWidgets('formata a faixa: linha inteira pelo numero e varias celulas com toque longo', (t) async {
    final s = _Falso();
    await montar(t, s, master: false);
    await t.enterText(find.byKey(const ValueKey('editor-A1')), 'x');
    await t.tap(find.byKey(const ValueKey('selecionar-linha-1')));
    await t.pump();
    await t.tap(find.byTooltip('Negrito'));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('A2')));
    await t.pump();
    await t.longPress(find.byKey(const ValueKey('C3')));
    await t.pump();
    await t.tap(find.byTooltip('Itálico'));
    await t.pump();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    final e = s.salvo!.estilos;
    expect(e['A1']!.negrito, isTrue);
    expect(e['D1']!.negrito, isTrue);
    expect(e['B3']!.italico, isTrue);
    expect(e['A2']!.italico, isTrue);
    expect(e['D3'], isNull);
  });

  testWidgets('mesclar, fonte maior e salvar levam o estilo da celula', (t) async {
    final s = _Falso();
    await montar(t, s, master: false);
    await t.enterText(find.byKey(const ValueKey('editor-A1')), 'Controle de orçamento');
    await t.tap(find.byKey(const Key('mesclar-celula')));
    await t.pumpAndSettle();
    await t.tap(find.text('Mesclar 3 colunas a partir daqui'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Aumentar fonte'));
    await t.pump();
    expect((t.widget<Text>(find.byKey(const Key('tamanho-celula')))).data, '14');
    // B1 e C1 ficam cobertas pela A1; D1 continua na grade
    expect(find.byKey(const ValueKey('B1')), findsNothing);
    expect(find.byKey(const ValueKey('C1')), findsNothing);
    expect(find.byKey(const ValueKey('D1')), findsOneWidget);
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(s.salvo!.estilos['A1']!.mesclar, 3);
    expect(s.salvo!.estilos['A1']!.tamanho, 14);
  });

  testWidgets('digita, calcula formula e salva', (t) async {
    final s = _Falso();
    await montar(t, s, master: false);
    await t.enterText(find.byKey(const ValueKey('editor-A1')), '40');
    await t.tap(find.byKey(const ValueKey('B1')));
    await t.pump();
    await t.enterText(find.byKey(const Key('barra-formula')), '=A1+2');
    await t.tap(find.byKey(const ValueKey('C1')));
    await t.pump();
    expect(find.text('42'), findsOneWidget);
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(s.salvo!.celulas, {'A1': '40', 'B1': '=A1+2'});
    // Nao-MASTER tambem ve: consulta sem SQL, filtrada pelo acesso as telas.
    expect(find.text('Dados do sistema'), findsOneWidget);
  });

  testWidgets('dados do sistema: monta o SELECT e usa os rotulos do dicionario', (t) async {
    final s = _Falso();
    await montar(t, s, master: true);
    await t.tap(find.text('Dados do sistema'));
    await t.pumpAndSettle();
    await t.tap(find.byType(DropdownMenu<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Produtos (produto)').last);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilterChip, 'Código'));
    await t.pump();
    await t.tap(find.text('Consultar'));
    await t.pumpAndSettle();
    expect(s.sql, 'SELECT nome\nFROM produto\nWHERE empresa_id = :empresaId');
    await t.tap(find.text('Inserir na célula'));
    await t.pumpAndSettle();
    expect(find.text('Nome do produto'), findsWidgets); // A1 selecionada: aparece na celula e na barra
    expect(find.text('=Café'), findsOneWidget);
  });

  testWidgets('cabe em tela de celular sem estouro', (t) async {
    await montar(t, _Falso(), master: true);
    t.view.physicalSize = const Size(375, 740);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('MASTER ve os dados do sistema', (t) async {
    await montar(t, _Falso(), master: true);
    expect(find.text('Dados do sistema'), findsOneWidget);
  });
}
