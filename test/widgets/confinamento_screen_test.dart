import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/pecuaria_service.dart';
import 'package:task_manager_flutter/widgets/pecuaria/confinamento_modelo.dart';
import 'package:task_manager_flutter/widgets/pecuaria/confinamento_screen.dart';
import 'package:task_manager_flutter/widgets/pecuaria/grade_sistema.dart';
import 'package:task_manager_flutter/widgets/pecuaria_screen.dart';

final _hoje = DateTime.now();
String _dia(int atras) => _hoje.subtract(Duration(days: atras)).toIso8601String().substring(0, 10);

/// Um curral, uma baia e um lote de 10 cabecas com 100 dias de cocho.
Map<String, List<Reg>> _dados() => {
      'rebanho/locais': [
        {'id': 1, 'codigo': 'C-01', 'descricao': 'Terminação', 'tipo': 'CURRAL'},
        {'id': 2, 'codigo': 'B-101', 'descricao': 'Baia 101', 'tipo': 'BAIA', 'paiId': 1, 'capacidade': 10},
      ],
      'rebanho/lotes': [
        {'id': 5, 'codigo': 'LT-1', 'descricao': 'Nelore', 'localId': 2, 'entrada': _dia(100), 'pesoEntrada': 360, 'pesoAlvo': 540, 'arrobaCompra': 300, 'rcEntrada': 50},
      ],
      'rebanho/movimentos': [
        {'id': 1, 'loteId': 5, 'tipo': 'COMPRA', 'quantidade': 10, 'data': _dia(100)},
      ],
      'confinamento/pesagens': [
        {'id': 1, 'loteId': 5, 'data': _dia(0), 'pesoMedio': 510},
      ],
      'confinamento/dietas': [
        {'id': 7, 'codigo': 'DT', 'versao': 1, 'descricao': 'Terminação', 'imsAlvo': 2},
      ],
      'confinamento/dieta-itens': [
        {'id': 1, 'dietaId': 7, 'produtoId': 11, 'percentual': 50},
        {'id': 2, 'dietaId': 7, 'produtoId': 12, 'percentual': 50},
      ],
      'confinamento/ingredientes': [
        {'id': 1, 'produtoId': 11, 'ms': 25, 'precoKg': 1},
        {'id': 2, 'produtoId': 12, 'ms': 100, 'precoKg': 1},
      ],
    };

class _Falso extends PecuariaService {
  _Falso([this.extras = const {}]) {
    parceiroId = 7;
  }
  final Map<String, List<Reg>> extras;
  final salvos = <Map<String, dynamic>>[];

  @override
  Future<List<Map<String, dynamic>>> listar(String caminho,
          [Map<String, dynamic> parametros = const {}]) async =>
      [...?_dados()[caminho], ...?extras[caminho]];

  @override
  Future<String?> salvar(String caminho, int? id, Map<String, dynamic> dados) async {
    salvos.add(dados);
    return null;
  }
}

Confinamento _modelo() => Confinamento({
      for (final e in recursosConfinamento.entries) e.key: _dados()[e.value] ?? [],
    }, hoje: _hoje);

void main() {
  test('modelo calcula ganho diario, lotacao e materia seca', () {
    final c = _modelo();
    final lote = c.ativos.single;
    expect(lote.qtd, 10);
    expect(lote.gmd, closeTo(1.5, 0.001));
    expect(lote.prontoAbate, isFalse);
    expect(lote.aquisicao, closeTo(360 * 0.5 / 15 * 300 * 10, 0.01));
    expect(c.ocupacao(c.baias.single).situacao, 'No limite');
    // 50% da MS com 25% de MS pesa 4x mais que os outros 50% com 100%.
    expect(c.msDaDieta(7), closeTo(0.4, 0.0001));
    expect(c.ingredientesDe(7, 100).first.kg, closeTo(80, 0.001));
  });

  for (final largura in [390.0, 1400.0]) {
    testWidgets('as 10 telas abrem sem estourar em ${largura.round()} px', (tester) async {
      tester.view.physicalSize = Size(largura, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: ConfinamentoScreen(servico: _Falso()))));
      await tester.pumpAndSettle();
      expect(find.text('Animais confinados'), findsOneWidget);
      for (final t in telasConfinamento) {
        final chip = find.byKey(Key('confinamento-${t.$1}'));
        await tester.scrollUntilVisible(chip, 120, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: t.$2);
      }
    });
  }

  testWidgets('abas do painel quebram linha e nenhuma fica cortada em 600 px', (tester) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ConfinamentoScreen(servico: _Falso()))));
    await tester.pumpAndSettle();
    for (final t in telasConfinamento) {
      final chip = find.byKey(Key('confinamento-${t.$1}'));
      expect(chip, findsOneWidget, reason: t.$2);
      expect(tester.getRect(chip).right, lessThanOrEqualTo(600), reason: t.$2);
    }
  });

  testWidgets('copia de composicao que passa de 100% nao grava nada', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final servico = _Falso({
      'confinamento/dietas': [
        {'id': 8, 'codigo': 'AD', 'versao': 1, 'descricao': 'Adaptação'},
      ],
      'confinamento/dieta-itens': [
        {'id': 3, 'dietaId': 8, 'produtoId': 13, 'percentual': 40},
      ],
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ConfinamentoScreen(servico: servico))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confinamento-dietas')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Copiar composição de'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar composição de'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(FormularioPecuaria), matching: find.byIcon(Icons.search)));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(Dialog).last, matching: find.textContaining('AD')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('SALVAR'));
    await tester.pumpAndSettle();
    expect(find.textContaining('passa de 100%'), findsOneWidget);
    expect(servico.salvos, isEmpty);
  });

  testWidgets('leitura de todas as baias avisa quando todas ja foram lidas', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final servico = _Falso({
      'confinamento/leituras': [
        {'id': 1, 'loteId': 5, 'data': _dia(0), 'escore': 2},
      ],
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ConfinamentoScreen(servico: servico))));
    await tester.pumpAndSettle();
    final chip = find.byKey(const Key('confinamento-manejo'));
    await tester.scrollUntilVisible(chip, 120, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Registrar leitura de todas as baias'));
    await tester.tap(find.text('Registrar leitura de todas as baias'));
    await tester.pumpAndSettle();
    expect(find.text('Todas as baias já têm leitura de cocho hoje.'), findsOneWidget);
    expect(servico.salvos, isEmpty);
  });

  testWidgets('lista de mortes usa a grade do sistema, so leitura, filtrada por MORTE', (tester) async {
    tester.view.physicalSize = const Size(1400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ConfinamentoScreen(servico: _Falso({})))));
    await tester.pumpAndSettle();
    final chip = find.byKey(const Key('confinamento-sanidade'));
    await tester.scrollUntilVisible(chip, 120, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final grades = tester.widgetList<GradeSistema>(find.byType(GradeSistema, skipOffstage: false)).toList();
    final mortes = grades.singleWhere((g) => g.caminho == 'rebanho/movimentos');
    expect(mortes.filtros['tipo'], 'MORTE');
    expect(mortes.somenteLeitura, isTrue);
    expect(grades.any((g) => g.caminho == 'confinamento/sanidade'), isTrue);
  });
}
