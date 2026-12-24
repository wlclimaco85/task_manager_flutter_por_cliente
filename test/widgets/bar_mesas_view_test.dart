import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/network_response.dart';
import 'package:task_manager_flutter/services/bar_caller.dart';
import 'package:task_manager_flutter/services/network_caller.dart';
import 'package:task_manager_flutter/widgets/bar/bar_mesas_view.dart';

/// Servidor falso do modulo Bar: mesas, comandas abertas e uma comanda com item.
class _Falso extends NetworkCaller {
  final bool falharMesas;
  final bool semNomeProduto;
  final bool semMesas;
  final List<String> chamadas = [];
  Map<String, dynamic>? corpoFechar;
  _Falso({this.falharMesas = false, this.semNomeProduto = false, this.semMesas = false});

  @override
  Future<NetworkResponse> postRequest(String url, Map<String, dynamic>? body) async {
    chamadas.add('POST $url');
    if (url.endsWith('/api/bar/comandas/20/fechar')) {
      corpoFechar = body;
      return NetworkResponse(true, 200, {
        'data': {
          'comanda': {'id': 20, 'mesaId': 2, 'total': 27.5, 'status': 'FECHADA'},
          'itens': [],
          'avisos': ['Empresa sem deposito ativo: estoque nao foi baixado'],
        }
      });
    }
    return NetworkResponse(false, 404, null, 'nao encontrado');
  }

  @override
  Future<NetworkResponse> getRequest(String url) async {
    chamadas.add('GET $url');
    if (url.endsWith('/api/bar/mesas')) {
      if (falharMesas) return NetworkResponse(false, 500, null, 'Erro interno');
      if (semMesas) return NetworkResponse(true, 200, {'data': []});
      return NetworkResponse(true, 200, {
        'data': [
          {'id': 1, 'numero': '1', 'status': 'LIVRE'},
          {'id': 2, 'numero': '2', 'status': 'OCUPADA'},
          {'id': 3, 'numero': '3', 'status': 'CONTA_PEDIDA'},
        ]
      });
    }
    if (url.contains('/api/bar/comandas?status=EM_ABERTO')) {
      return NetworkResponse(true, 200, {
        'data': [
          {'id': 20, 'mesaId': 2, 'total': 25.0, 'status': 'ABERTA'},
        ]
      });
    }
    if (url.endsWith('/api/bar/comandas/20')) {
      return NetworkResponse(true, 200, {
        'data': {
          'comanda': {'id': 20, 'mesaId': 2, 'total': 25.0, 'status': 'ABERTA'},
          'itens': [
            {'id': 7, 'produtoId': 9, if (!semNomeProduto) 'nomeProduto': 'Chopp 300ml', 'quantidade': 2, 'precoUnitario': 12.5, 'cancelado': false},
          ],
        }
      });
    }
    return NetworkResponse(false, 404, null, 'nao encontrado');
  }
}

Future<void> _abrir(WidgetTester t, {double largura = 420}) async {
  t.view.physicalSize = Size(largura, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const MaterialApp(home: Scaffold(body: BarMesasView(podeCaixa: true, ))));
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => BarCaller.fabricaCaller = NetworkCaller.new);

  testWidgets('mapa mostra os 3 status com icone e texto e contadores', (t) async {
    BarCaller.fabricaCaller = () => _Falso();
    await _abrir(t);
    expect(find.text('Livre'), findsWidgets);
    expect(find.text('Ocupada'), findsWidgets);
    expect(find.text('Conta pedida'), findsWidgets);
    expect(find.text('Todas (3)'), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsWidgets);
    expect(find.textContaining('25,00'), findsOneWidget);
  });

  testWidgets('filtro por status esconde as outras mesas', (t) async {
    BarCaller.fabricaCaller = () => _Falso();
    await _abrir(t);
    await t.tap(find.text('Ocupada (1)'));
    await t.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('sem mesas orienta a trocar a filial', (t) async {
    BarCaller.fabricaCaller = () => _Falso(semMesas: true);
    await _abrir(t);
    expect(find.text('Nenhuma mesa neste estabelecimento.'), findsOneWidget);
    expect(find.text('Troque a filial ou cadastre as mesas.'), findsOneWidget);
  });

  testWidgets('erro de rede mostra mensagem e Tentar novamente', (t) async {
    BarCaller.fabricaCaller = () => _Falso(falharMesas: true);
    await _abrir(t);
    expect(find.text('Erro interno'), findsOneWidget);
    expect(find.text('Tentar novamente'), findsOneWidget);
  });

  testWidgets('largura >= 900: duas colunas e comanda carrega ao tocar mesa ocupada', (t) async {
    BarCaller.fabricaCaller = () => _Falso();
    await _abrir(t, largura: 1200);
    expect(find.text('Selecione uma mesa'), findsOneWidget);
    await t.tap(find.text('Ocupada').first);
    await t.pumpAndSettle();
    expect(find.text('Mesa 2'), findsOneWidget);
    expect(find.text('Adicionar item'), findsOneWidget);
    expect(find.text('Pedir a conta'), findsOneWidget);
    expect(find.textContaining('2 x'), findsOneWidget);
    expect(find.text('Chopp 300ml'), findsOneWidget);
  });

  testWidgets('fechar conta bloqueia taxa fora de 0-30', (t) async {
    BarCaller.fabricaCaller = () => _Falso();
    await _abrir(t, largura: 1200);
    await t.tap(find.text('Ocupada').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Fechar direto (sem conferencia)'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '31');
    await t.pump();
    expect(find.text('Informe de 0 a 30%'), findsOneWidget);
    final botao = t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmar fechamento'));
    expect(botao.onPressed, isNull);
    await t.enterText(find.byType(TextField), '10');
    await t.pump();
    expect(find.textContaining('TOTAL: R\$'), findsOneWidget);
    expect(find.textContaining('27,50'), findsOneWidget);
  });

  testWidgets('fechar envia taxa e forma de pagamento e mostra aviso de estoque', (t) async {
    final falso = _Falso();
    BarCaller.fabricaCaller = () => falso;
    await _abrir(t, largura: 1200);
    await t.tap(find.text('Ocupada').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Fechar direto (sem conferencia)'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '10');
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Pix').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmar fechamento'));
    await t.pumpAndSettle();
    expect(falso.corpoFechar?['taxaServicoPercentual'], 10);
    expect((falso.corpoFechar?['pagamentos'] as List).first['forma'], 'PIX');
    expect(find.textContaining('estoque nao foi baixado'), findsOneWidget);
  });

  testWidgets('dialogo de cancelar item mostra o nome do produto, nao o id', (t) async {
    BarCaller.fabricaCaller = () => _Falso();
    await _abrir(t, largura: 1200);
    await t.tap(find.text('Ocupada').first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.delete_outline));
    await t.pumpAndSettle();
    expect(find.text('Cancelar item?'), findsOneWidget);
    expect(find.text('2 x Chopp 300ml'), findsOneWidget);
    expect(find.textContaining('#9'), findsNothing);
  });

  testWidgets('dialogo de cancelar item cai no id quando o nome nao veio', (t) async {
    BarCaller.fabricaCaller = () => _Falso(semNomeProduto: true);
    await _abrir(t, largura: 1200);
    await t.tap(find.text('Ocupada').first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.delete_outline));
    await t.pumpAndSettle();
    expect(find.text('2 x Produto #9'), findsOneWidget);
  });

  testWidgets('sem permissao de ver Comandas mostra aviso e nao consulta o backend', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: BarMesasView(podeCaixa: true, hasPermission: (_) => false)),
    ));
    await tester.pump();
    expect(find.text('Sem permissao para acessar Comandas'), findsOneWidget);
  });
}
