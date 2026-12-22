import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/pecuaria_service.dart';
import 'package:task_manager_flutter/widgets/pecuaria/leite_modelo.dart';
import 'package:task_manager_flutter/widgets/pecuaria/grade_sistema.dart';
import 'package:task_manager_flutter/widgets/pecuaria/leite_screen.dart';
import 'package:task_manager_flutter/widgets/searchable_dropdown.dart';

final _hoje = DateTime.now();
final _dia = _hoje.toIso8601String().substring(0, 10);
final _mes = _dia.substring(0, 7);

Map<String, List<Map<String, dynamic>>> _dados() => {
      'rebanho/animais': [
        {'id': 1, 'brinco': '001', 'sexo': 'F', 'loteId': 3, 'status': 'ATIVO'},
      ],
      'rebanho/lotes': [
        {'id': 3, 'codigo': 'G1', 'descricao': 'Alta', 'tipo': 'LEITE'},
      ],
      'leite/producoes': [
        {'id': 1, 'data': _dia, 'litros': 100, 'modalidade': 'TANQUE'},
        {'id': 2, 'data': _dia, 'litros': 30, 'modalidade': 'INDIVIDUAL', 'animalId': 1},
      ],
      'leite/destinacoes': [
        {'id': 1, 'data': _dia, 'destino': 'VENDA', 'litros': 90},
        {'id': 2, 'data': _dia, 'destino': 'DESCARTE', 'litros': 10},
      ],
      'leite/lactacoes': [
        {'id': 1, 'animalId': 1, 'numero': 1, 'parto': _hoje.subtract(const Duration(days: 45)).toIso8601String().substring(0, 10)},
      ],
      'leite/laudos': [
        {'id': 1, 'data': _dia, 'ccs': 650, 'cbt': 50, 'gordura': 3.8, 'proteina': 3.2},
      ],
      'leite/custos': [
        {'id': 1, 'competencia': _mes, 'natureza': 'Mão de obra', 'classe': 'Desembolso', 'descricao': 'Ordenha', 'valor': 100},
        {'id': 2, 'competencia': _mes, 'natureza': 'Depreciação', 'classe': 'Depreciação', 'descricao': 'Sala', 'valor': 40},
      ],
      'leite/rateios': [
        {'id': 1, 'natureza': 'Mão de obra', 'percentualLeite': 80},
      ],
      'leite/politicas': [
        {'id': 1, 'modo': 'PRODUTIVO', 'precoLitro': 3},
      ],
      'leite/faixas': [
        {'id': 1, 'indicador': 'CCS', 'de': 600, 'ajusteLitro': -0.1},
      ],
      'leite/apuracao': [
        {'custoAlimentacao': 60, 'receita': 0, 'status': 'ABERTA'},
      ],
      'leite/grupos': [
        {'grupo': 'G9', 'litros': 300, 'vacas': 2.1476510067114094, 'custoAlimentacao': 0},
      ],
    };

class _Falso extends PecuariaService {
  _Falso([this.extras = const []]) {
    parceiroId = 7;
  }
  final List<Map<String, dynamic>> extras;
  final salvos = <(int?, Map<String, dynamic>)>[];
  final excluidos = <int>[];

  @override
  Future<List<Map<String, dynamic>>> listar(String caminho,
          [Map<String, dynamic> parametros = const {}]) async =>
      [...?_dados()[caminho], if (caminho == 'leite/destinacoes') ...extras];

  @override
  Future<String?> salvar(String caminho, int? id, Map<String, dynamic> dados) async {
    salvos.add((id, dados));
    return null;
  }

  @override
  Future<String?> excluir(String caminho, int id) async {
    excluidos.add(id);
    return null;
  }
}

void main() {
  test('modelo nao conta o leite duas vezes e separa COE de COT', () {
    final m = Leite({
      for (final e in recursosLeite.entries) e.key: _dados()[e.value] ?? [],
    }, competencia: _mes, apuracao: _dados()['leite/apuracao']!.first);
    expect(m.producaoMes, 100);
    expect(m.lactantes.single.del, 45);
    expect(m.coe, closeTo(60 + 80, 0.001));
    expect(m.cot, closeTo(60 + 80 + 40, 0.001));
    expect(m.receita, closeTo(90 * 2.9, 0.001));
    expect(m.alertas.map((a) => a.titulo), contains('CCS acima da meta'));
    expect(m.curva().single.mes, 2);
  });

  for (final largura in [390.0, 1400.0]) {
    testWidgets('as 7 telas e suas abas abrem sem estourar em ${largura.round()} px', (tester) async {
      tester.view.physicalSize = Size(largura, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeiteScreen(servico: _Falso()))));
      await tester.pumpAndSettle();
      for (final t in telasLeite) {
        final chip = find.byKey(Key('leite-${t.$1}'));
        await tester.scrollUntilVisible(chip, 120, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: t.$2);
        final abas = find.byType(Tab).evaluate().length;
        for (var i = 0; i < abas; i++) {
          final aba = find.byType(Tab).at(i);
          await tester.ensureVisible(aba);
          await tester.pumpAndSettle();
          await tester.tap(aba);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '${t.$2} aba $i');
        }
      }
    });
  }

  testWidgets('abas do painel quebram linha e nenhuma fica cortada em 600 px', (tester) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeiteScreen(servico: _Falso()))));
    await tester.pumpAndSettle();
    for (final t in telasLeite) {
      final chip = find.byKey(Key('leite-${t.$1}'));
      expect(chip, findsOneWidget, reason: t.$2);
      expect(tester.getRect(chip).right, lessThanOrEqualTo(600), reason: t.$2);
    }
  });

  testWidgets('controle individual e laudos usam a grade do sistema com o filtro certo', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeiteScreen(servico: _Falso()))));
    await tester.pumpAndSettle();
    Future<void> abrir(String chave) async {
      final chip = find.byKey(Key('leite-$chave'));
      await tester.scrollUntilVisible(chip, 120, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    GradeSistema grade() => tester.widget<GradeSistema>(find.byType(GradeSistema));

    await abrir('portal');
    expect(grade().caminho, 'leite/producoes');
    expect(grade().filtros['modalidade'], 'INDIVIDUAL');

    await abrir('laudos');
    expect(grade().caminho, 'leite/laudos');
    expect(grade().filtros['animalId'], '@nulo');
    final individuais = find.text('Análises individuais');
    await tester.ensureVisible(individuais);
    await tester.tap(individuais);
    await tester.pumpAndSettle();
    expect(grade().filtros['animalId'], '@preenchido');
  });

  testWidgets('comparacao entre grupos mostra as vacas do grupo como numero inteiro', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeiteScreen(servico: _Falso()))));
    await tester.pumpAndSettle();
    final chip = find.byKey(const Key('leite-rentabilidade'));
    await tester.scrollUntilVisible(chip, 120, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final aba = find.text('Comparação entre grupos');
    await tester.ensureVisible(aba);
    await tester.pumpAndSettle();
    await tester.tap(aba);
    await tester.pumpAndSettle();
    expect(find.text('G9'), findsOneWidget);
    expect(find.text('2.1476510067114094'), findsNothing);
    expect(find.text('2'), findsWidgets);
  });

  testWidgets('filtros abrem o popup de busca padrao do sistema, sem dropdown simples', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeiteScreen(servico: _Falso()))));
    await tester.pumpAndSettle();
    bool simples(Widget w) => RegExp(r'^DropdownButton(FormField)?<').hasMatch(w.runtimeType.toString());
    expect(find.byWidgetPredicate(simples), findsNothing);
    final competencia = find.byWidgetPredicate((w) => w is SearchableDropdownField && w.label == 'Competência');
    expect(competencia, findsOneWidget);
    await tester.tap(competencia);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), findsWidgets);
  });

  testWidgets('destinacao do dia soma os lancamentos e exige o motivo do descarte', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final servico = _Falso([
      {'id': 3, 'data': _dia, 'destino': 'VENDA', 'litros': 60},
    ]);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeiteScreen(servico: servico))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leite-destinacao')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Destinação do dia'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Destinação do dia'));
    await tester.pumpAndSettle();
    expect(find.text('150'), findsWidgets); // 90 + 60

    // descarte sem motivo: nada e gravado
    await tester.tap(find.text('SALVAR'));
    await tester.pumpAndSettle();
    expect(find.text('Informe o motivo do descarte.'), findsOneWidget);
    expect(servico.salvos, isEmpty);

    await tester.enterText(find.widgetWithText(TextFormField, 'Motivo do descarte'), 'Antibiótico');
    // negativo nao pode apagar o que ja esta gravado
    await tester.enterText(find.widgetWithText(TextFormField, 'Leite comercializado (L)'), '-3');
    await tester.tap(find.text('SALVAR'));
    await tester.pumpAndSettle();
    // o aviso anterior ainda esta na fila
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Litros não podem ser negativos.'), findsOneWidget);
    expect(servico.salvos, isEmpty);
    expect(servico.excluidos, isEmpty);
    await tester.enterText(find.widgetWithText(TextFormField, 'Leite comercializado (L)'), '200');
    await tester.tap(find.text('SALVAR'));
    await tester.pumpAndSettle();
    final venda = servico.salvos.firstWhere((s) => s.$2['destino'] == 'VENDA');
    expect(venda.$1, 1);
    expect('${venda.$2['litros']}', startsWith('200'));
    expect(servico.excluidos, [3]);
  });
}
